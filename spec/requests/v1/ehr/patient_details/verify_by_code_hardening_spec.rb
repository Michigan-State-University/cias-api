# frozen_string_literal: true

require 'rails_helper'

# Drives the whole Aztec-code flow (scan -> Continue) through the controllers and
# pins the invariants it relies on:
#   - a scan never reads or writes an existing row,
#   - only the scanning user can confirm the draft,
#   - the draft stops being pending only once the appointment lookup succeeded.
RSpec.describe 'Aztec code scan and confirm', type: :request do
  include_context 'with barcode settings configured'

  let(:scanner) { create(:user, :confirmed, :guest) }
  let(:barcode) { '<PtID>      Z2550</PtID><PtDAT>54348</PtDAT><UID> ML337156</UID>' }
  let(:patient_resource) { JSON.parse(File.read('spec/fixtures/integrations/epic_on_fhir/patient_resource.json')).deep_symbolize_keys }
  let(:epic_id) { patient_resource.dig(:entry, 0, :resource, :id) }
  let(:search_bundle) { patient_resource.merge(total: 1) }
  let!(:session) do
    create(:session,
           intervention: create(:intervention,
                                hfhs_access: true,
                                intervention_locations: [create(:intervention_location,
                                                                clinic_location: create(:clinic_location, name: 'brukowa', department: 'HTD',
                                                                                                          external_id: 'externalID',
                                                                                                          external_name: 'brukowa'))]))
  end

  before do
    create(:question_henry_ford_initial_screen, question_group: create(:question_group, session: session))
    allow_any_instance_of(Date).to receive(:future?).and_return(true)
    allow_any_instance_of(Api::EpicOnFhir::PatientSearch).to receive(:call).and_return(search_bundle)
    allow_any_instance_of(Api::EpicOnFhir::Appointments).to receive(:call).and_return(
      JSON.parse(File.read('spec/fixtures/integrations/epic_on_fhir/appointments.json')).deep_symbolize_keys
    )
  end

  def scan(user, key: :ehr_patient_data, **options)
    create(:user_session, user: user, session: session) unless UserSession.exists?(user: user, session: session)
    post v1_ehr_verify_by_code_path, params: { key => { barcode: barcode }, session_id: session.id },
                                     headers: user.create_new_auth_token, **options
    expect(response).to have_http_status(:ok)
    response.parsed_body.dig('data', 'id')
  end

  def continue(user, id)
    post v1_ehr_verify_path, params: { ehr_patient_data: { id: id }, session_id: session.id }, headers: user.create_new_auth_token
  end

  it 'confirms the draft without $match, flips pending and links the scanner' do
    expect_any_instance_of(Api::EpicOnFhir::PatientVerification).not_to receive(:call)

    draft_id = scan(scanner)
    continue(scanner, draft_id)

    expect(response).to have_http_status(:ok)
    draft = HfhsPatientDetail.find(draft_id)
    expect(draft.pending).to be false
    expect(draft.visit_id).to eq('_externalID_10022118420')
    expect(draft).to have_attributes(phone_number: '734-999-2828', phone_type: 'mobile')
    expect(scanner.reload.hfhs_patient_detail).to eq(draft)
  end

  it 'does not return the MRN from /verify' do
    continue(scanner, scan(scanner))

    expect(response.parsed_body.dig('data', 'attributes')).not_to have_key('patient_id')
    expect(response.body).not_to include('89010892')
  end

  it "refuses another user's Continue on the draft, with the translated message" do
    draft_id = scan(scanner)
    intruder = create(:user, :confirmed, :guest)
    create(:user_session, user: intruder, session: session)

    continue(intruder, draft_id)

    expect(response).to have_http_status(:not_found)
    expect(response.parsed_body['message']).to eq(I18n.t('ehr.error.patient.draft_not_found'))
    expect(intruder.reload.hfhs_patient_detail).to be_nil
    expect(HfhsPatientDetail.find(draft_id).pending).to be true
  end

  it 'lets a returning patient finish, without touching their earlier record' do
    earlier_user = create(:user, :confirmed, :guest)
    earlier = create(:hfhs_patient_detail, patient_id: '89010892', first_name: 'Robert', sex: 'M', zip_code: '11111',
                                           phone_type: 'mobile', pending: false)
    earlier_user.update!(hfhs_patient_detail: earlier)
    earlier_attributes = earlier.reload.attributes

    draft_id = scan(scanner)
    expect(draft_id).not_to eq(earlier.id)

    continue(scanner, draft_id)

    expect(response).to have_http_status(:ok)
    expect(scanner.reload.hfhs_patient_detail_id).to eq(draft_id)
    expect(earlier.reload.attributes).to eq(earlier_attributes)
    expect(earlier_user.reload.hfhs_patient_detail).to eq(earlier)
  end

  it 'stores epic_id encrypted and keeps it out of audits and versions' do
    draft = HfhsPatientDetail.find(scan(scanner))
    continue(scanner, draft.id)

    expect(draft.reload.epic_id).to eq(epic_id)
    expect(draft.epic_id_ciphertext).not_to include(epic_id)
    expect(HfhsPatientDetail.column_names).not_to include('epic_id')

    audits = Audited::Audit.where(auditable_type: 'HfhsPatientDetail', auditable_id: draft.id)
    expect(audits).to be_present
    expect(audits.map { |audit| audit.audited_changes.to_json }.join).not_to include(epic_id)
    expect(audits.flat_map { |audit| audit.audited_changes.keys }).not_to include('epic_id', 'epic_id_ciphertext')

    versions = PaperTrail::Version.where(item_type: 'HfhsPatientDetail')
    expect(versions).to be_present
    expect(versions.map { |version| version.object.to_s }.join).not_to include(epic_id)
  end

  describe 'barcode filtering' do
    it 'filters the barcode from the Rails parameter log' do
      filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

      expect(filter.filter('ehr_patient_data' => { 'barcode' => barcode })).to eq('ehr_patient_data' => { 'barcode' => '[FILTERED]' })
    end

    # Posted as JSON, like cias-web: ParamsWrapper then adds a second copy of the
    # barcode under patient_detail, and both copies must be erased.
    %i[ehr_patient_data hfhs_patient_data].each do |key|
      it "keeps the barcode out of the stored user request log when sent as #{key}" do
        allow(ENV).to receive(:[]).and_call_original
        allow(ENV).to receive(:[]).with('LOG_OFF').and_return('false')

        expect { scan(scanner, key: key, as: :json) }.to have_enqueued_job(LogJobs::UserRequest).with { |scope|
          expect(scope.with_indifferent_access.dig(:params, :patient_detail)).to have_key(key)
          expect(scope.to_json).not_to include('Z2550')
          expect(scope.to_json).not_to include('ML337156')
        }
      end
    end
  end

  describe 'throttle' do
    let(:throttle) { Rack::Attack.throttles.fetch('ehr/verify/ip') }

    def discriminator(path, method: 'POST')
      throttle.block.call(Rack::Attack::Request.new(Rack::MockRequest.env_for(path, method: method, 'REMOTE_ADDR' => '1.2.3.4')))
    end

    # Rails' implicit `(.:format)` accepts any segment without a `/`, so every suffix
    # the router sends to the action has to be counted, not only `\w+` ones.
    { 'verify_by_code' => %w[/v1/ehr/verify_by_code /v1/henry_ford/verify_by_code],
      'verify' => %w[/v1/ehr/verify /v1/henry_ford/verify] }.each do |action, bases|
      bases.each do |base|
        it "covers #{base} with every format suffix the router accepts" do
          ['', '.json', '.xml', '.j-s', '.%7E', '.a+b'].each do |suffix|
            path = "#{base}#{suffix}"
            expect(Rails.application.routes.recognize_path(path, method: :post)).to include(action: action)
            expect(discriminator(path)).to eq('1.2.3.4'), "#{path} reaches the action but is not counted"
          end
        end
      end
    end

    it 'counts the trailing and repeated slashes the router drops' do
      create(:user_session, user: scanner, session: session)
      post '/v1/ehr/verify_by_code/', params: { ehr_patient_data: { barcode: barcode }, session_id: session.id },
                                      headers: scanner.create_new_auth_token
      expect(response).to have_http_status(:ok)

      ['/v1/ehr/verify_by_code/', '/v1//ehr//verify_by_code', '/v1/henry_ford//verify_by_code.json/'].each do |path|
        expect(Rails.application.routes.recognize_path(path, method: :post)).to include(action: 'verify_by_code')
        expect(discriminator(path)).to eq('1.2.3.4'), "#{path} reaches the action but is not counted"
      end
    end

    it 'leaves other paths and verbs alone' do
      %w[/v1/ehr /v1/henry_ford].each do |base|
        expect(discriminator("#{base}/verify_other")).to be_nil
        expect(discriminator("#{base}/verify_by_code_other")).to be_nil
        expect(discriminator("#{base}/verify", method: 'GET')).to be_nil
        expect(discriminator("#{base}/verify_by_code", method: 'GET')).to be_nil
      end
    end
  end

  describe 'per-account limit' do
    let(:store) { ActiveSupport::Cache::MemoryStore.new }

    # rate_limit captured the test env's NullStore at class load; count in memory instead.
    before do
      create(:user_session, user: scanner, session: session)
      allow(V1::Ehr::PatientDetailsController.cache_store).to receive(:increment) do |*args, **options|
        store.increment(*args, **options)
      end
    end

    def scan_status(headers, ip:, path: v1_ehr_verify_by_code_path)
      post path, params: { ehr_patient_data: { barcode: barcode }, session_id: session.id },
                 headers: headers, env: { 'REMOTE_ADDR' => ip }
      response.status
    end

    it 'counts the authenticated account, whatever IP, credential form or path it uses' do
      paths = [v1_ehr_verify_by_code_path, v1_henry_ford_verify_by_code_path]
      statuses = Array.new(10) { |i| scan_status(scanner.create_new_auth_token, ip: "198.51.100.#{i + 1}", path: paths[i % 2]) }
      bearer_only = scanner.create_new_auth_token.select { |key, _| key.casecmp?('authorization') }

      expect(statuses).to all(eq(200))
      expect(scan_status(bearer_only, ip: '198.51.100.9', path: v1_henry_ford_verify_by_code_path)).to eq(429)
    end

    it 'does not charge unauthenticated requests to the account whose uid they carry' do
      expect(Array.new(10) { scan_status({ 'Uid' => scanner.uid }, ip: '203.0.113.1') }).to all(eq(401))

      expect(scan_status(scanner.create_new_auth_token, ip: '198.51.100.1')).to eq(200)
    end

    it 'shares one budget of 10 between scans and manual verification' do
      statuses = Array.new(5) { |i| scan_status(scanner.create_new_auth_token, ip: "198.51.100.#{i + 1}") }
      statuses += Array.new(5) do |i|
        post [v1_ehr_verify_path, v1_henry_ford_verify_path][i % 2],
             params: { ehr_patient_data: { id: SecureRandom.uuid }, session_id: session.id },
             headers: scanner.create_new_auth_token, env: { 'REMOTE_ADDR' => "198.51.100.#{i + 10}" }
        response.status
      end

      expect(statuses).not_to include(429)
      post v1_ehr_verify_path, params: { ehr_patient_data: { id: SecureRandom.uuid }, session_id: session.id },
                               headers: scanner.create_new_auth_token
      expect(response).to have_http_status(:too_many_requests)
      expect(scan_status(scanner.create_new_auth_token, ip: '198.51.100.20')).to eq(429)
    end
  end
end
