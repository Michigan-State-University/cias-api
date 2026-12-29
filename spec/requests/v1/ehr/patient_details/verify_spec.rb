# frozen_string_literal: true

require 'rails_helper'

# /v1/ehr/verify is the site-neutral path of the same action; /v1/henry_ford/verify stays for one release.
RSpec.describe 'POST /v1/henry_ford/verify and POST /v1/ehr/verify', type: :request do
  %w[/v1/henry_ford/verify /v1/ehr/verify].each do |path|
    context "via #{path}" do
      let(:user) { create(:user, :confirmed, :participant) }
      let!(:hfhs_data) { create(:hfhs_patient_detail) }
      let(:hfhs_access) { true }
      let(:with_initial_question) { true }
      let(:with_user_session) { true }
      let(:user_session_finished_at) { nil }
      let(:answered_ehr_session) { nil }
      let!(:session) do
        create(:session,
               intervention: create(:intervention,
                                    hfhs_access: hfhs_access,
                                    intervention_locations: [create(:intervention_location,
                                                                    clinic_location: create(:clinic_location, name: 'brukowa', department: 'HTD',
                                                                                                              external_name: 'brukowa'))]))
      end

      let(:headers) { user.create_new_auth_token }
      let(:params) do
        {
          ehr_patient_data: {
            first_name: hfhs_data.first_name,
            last_name: hfhs_data.last_name,
            dob: hfhs_data.dob,
            sex: hfhs_data.sex,
            zip_code: hfhs_data.zip_code,
            phone_number: hfhs_data.phone_number,
            phone_type: hfhs_data.phone_type
          },
          session_id: session.id
        }
      end
      let(:request) { post path, params: params, headers: headers }

      before do
        allow_any_instance_of(Date).to receive(:future?).and_return(true)

        allow_any_instance_of(Api::EpicOnFhir::PatientVerification).to receive(:call).and_return(
          JSON.parse(File.read('spec/fixtures/integrations/epic_on_fhir/patient_resource.json')).deep_symbolize_keys
        )
        allow_any_instance_of(Api::EpicOnFhir::Appointments).to receive(:call).and_return(
          JSON.parse(File.read('spec/fixtures/integrations/epic_on_fhir/appointments.json')).deep_symbolize_keys
        )

        create(:question_henry_ford_initial_screen, question_group: create(:question_group, session: session)) if with_initial_question
        create(:user_session, user: user, session: session, finished_at: user_session_finished_at) if with_user_session
        if answered_ehr_session
          create(:question_henry_ford_initial_screen, question_group: create(:question_group, session: answered_ehr_session))
          create(:user_session, user: user, session: answered_ehr_session)
        end
        allow(V1::Ehr::VerifyService).to receive(:call).and_call_original

        request
      end

      context 'when auth' do
        context 'is invalid' do
          let(:request) { post path, params: params }

          it_behaves_like 'unauthorized user'
        end

        context 'is valid' do
          it_behaves_like 'authorized user'
        end
      end

      context 'when user is registered participant' do
        it 'returns correct status' do
          expect(response).to have_http_status(:ok)
        end

        it 'correctly assigned data to user' do
          expect(user.reload.hfhs_patient_detail.provided_last_name).to eq(hfhs_data.last_name)
          expect(user.reload.hfhs_patient_detail.provided_first_name).to eq(hfhs_data.first_name)
          expect(user.reload.hfhs_patient_detail.provided_zip).to eq(hfhs_data.zip_code)
          expect(user.reload.hfhs_patient_detail.provided_phone_number).to eq(hfhs_data.phone_number)
          expect(user.reload.hfhs_patient_detail.provided_sex).to eq(hfhs_data.sex)
        end
      end

      context 'when the patient data comes under the old hfhs_patient_data key' do
        let(:params) { { hfhs_patient_data: super()[:ehr_patient_data], session_id: session.id } }

        it 'verifies the patient' do
          expect(response).to have_http_status(:ok)
          expect(user.reload.hfhs_patient_detail.provided_first_name).to eq(hfhs_data.first_name)
        end
      end

      context 'when the patient identifier type is not set' do
        include_context 'with environment variables', { 'EPIC_ON_FHIR_SYSTEM_IDENTIFIER' => '' }

        it 'answers 503 without naming the setting' do
          expect(response).to have_http_status(:service_unavailable)
          expect(response.parsed_body['message']).to eq(I18n.t('ehr.error.settings_unavailable'))
          expect(response.body).not_to include('EPIC_ON_FHIR_SYSTEM_IDENTIFIER')
        end
      end

      context 'when both keys are sent' do
        let(:params) do
          ehr_patient_data = super()[:ehr_patient_data]
          { hfhs_patient_data: ehr_patient_data.merge(first_name: 'Stale'), ehr_patient_data: ehr_patient_data, session_id: session.id }
        end

        it 'uses the new key' do
          expect(response).to have_http_status(:ok)
          expect(user.reload.hfhs_patient_detail.provided_first_name).to eq(hfhs_data.first_name)
        end
      end

      context 'when neither key is sent' do
        let(:params) { { session_id: session.id } }

        it 'names the new key in the 400' do
          expect(response).to have_http_status(:bad_request)
          expect(response.parsed_body['message']).to include('ehr_patient_data')
        end
      end

      # sentry-rails copies these instrumented params into breadcrumbs and span data of every traced request
      context 'when Rails instruments the request' do
        let(:instrumented_params) { [] }
        let(:params) { super().deep_merge(ehr_patient_data: { mrn: '12345678' }) }
        let(:request) do
          ActiveSupport::Notifications.subscribed(->(event) { instrumented_params << event.payload[:params] }, 'process_action.action_controller') do
            post path, params: params, headers: headers
          end
        end

        it 'masks every patient field' do
          expect(instrumented_params.last['ehr_patient_data']).to eq(
            %w[first_name last_name dob sex zip_code phone_number phone_type mrn].index_with { '[FILTERED]' }
          )
        end
      end

      context 'when the user may not read user sessions' do
        let(:user) { create(:user, :confirmed, :third_party) }

        it { expect(response).to have_http_status(:forbidden) }

        it 'stores no patient details' do
          expect(user.reload.hfhs_patient_detail).to be_nil
        end
      end

      describe 'session scope' do
        shared_examples 'a refused verification' do
          it 'returns forbidden with the translated message and stores no patient details' do
            expect(response).to have_http_status(:forbidden)
            expect(response.parsed_body['message']).to eq(I18n.t('ehr.error.session.verify_not_allowed'))
            expect(user.reload.hfhs_patient_detail).to be_nil
            expect(V1::Ehr::VerifyService).not_to have_received(:call)
          end
        end

        context 'when session_id is missing' do
          let(:params) { super().except(:session_id) }

          it 'returns bad request' do
            expect(response).to have_http_status(:bad_request)
            expect(user.reload.hfhs_patient_detail).to be_nil
          end
        end

        context 'when the session does not exist' do
          let(:params) { super().merge(session_id: SecureRandom.uuid) }

          it_behaves_like 'a refused verification'
        end

        context 'when the intervention has no HFHS access' do
          let(:hfhs_access) { false }

          it_behaves_like 'a refused verification'
        end

        context 'when the session has no Henry Ford initial question' do
          let(:with_initial_question) { false }

          it_behaves_like 'a refused verification'
        end

        context 'when the user is not answering the session' do
          let(:with_user_session) { false }

          it_behaves_like 'a refused verification'
        end

        context "when the user's session is finished" do
          let(:user_session_finished_at) { 1.hour.ago }

          it_behaves_like 'a refused verification'
        end

        context 'when the API has moved the user on to an EHR session of the same intervention' do
          let(:with_initial_question) { false }
          let(:user_session_finished_at) { 1.hour.ago }
          let(:answered_ehr_session) { create(:session, intervention: session.intervention) }

          it 'verifies the patient' do
            expect(response).to have_http_status(:ok)
            expect(user.reload.hfhs_patient_detail).to be_present
          end
        end

        context 'when the user is answering an EHR session of another intervention' do
          let(:with_user_session) { false }
          let(:answered_ehr_session) { create(:session, intervention: create(:intervention, hfhs_access: true)) }

          it_behaves_like 'a refused verification'
        end

        context 'when a researcher previews the session' do
          let(:user) { create(:user, :confirmed, :preview_session, preview_session_id: session.id) }

          it 'verifies the patient without linking the record to the preview user' do
            expect(response).to have_http_status(:ok)
            expect(user.reload.hfhs_patient_detail).to be_nil
          end
        end

        context 'when a guest is not answering the session' do
          let(:user) { create(:user, :confirmed, :guest) }
          let(:with_user_session) { false }

          it_behaves_like 'a refused verification'
        end
      end

      context 'when user is quest' do
        let(:user) { create(:user, :confirmed, :guest) }

        it 'returns correct status' do
          expect(response).to have_http_status(:ok)
        end

        it 'patient data doesn\'t assign' do
          expect(user.reload.hfhs_patient_detail.provided_last_name).to eq(hfhs_data.last_name)
          expect(user.reload.hfhs_patient_detail.provided_first_name).to eq(hfhs_data.first_name)
          expect(user.reload.hfhs_patient_detail.provided_zip).to eq(hfhs_data.zip_code)
          expect(user.reload.hfhs_patient_detail.provided_phone_number).to eq(hfhs_data.phone_number)
          expect(user.reload.hfhs_patient_detail.provided_sex).to eq(hfhs_data.sex)
        end
      end
    end
  end
end
