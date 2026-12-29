# frozen_string_literal: true

require 'rails_helper'
require 'webmock/rspec'

describe Api::EpicOnFhir::Authentication do
  subject(:token) { described_class.call }

  signing_key = OpenSSL::PKey::RSA.new(2048)

  include_context 'with environment variables', {
    'EPIC_ON_FHIR_AUTHENTICATION_ENDPOINT' => 'https://epic.test/oauth2/token',
    'EPIC_ON_FHIR_AUTHENTICATION_ALGORITHM' => 'RS384',
    'EPIC_ON_FHIR_KID' => 'test-kid',
    'EPIC_ON_FHIR_CLIENT_ID' => 'test-client',
    'EPIC_ON_FHIR_PRIVATE_KEY' => signing_key.to_pem,
    'EPIC_ON_FHIR_PUBLIC_KEY' => ''
  }

  before { allow_any_instance_of(described_class).to receive(:call).and_call_original }

  it 'signs the token request with the settings read when it is called' do
    assertion = nil
    stub_request(:post, 'https://epic.test/oauth2/token')
      .with { |request| assertion = URI.decode_www_form(request.body).to_h['client_assertion'] }
      .to_return(status: 200, body: { access_token: 'abc', token_type: 'Bearer' }.to_json)

    expect(token).to include(access_token: 'abc')
    payload, header = JWT.decode(assertion, signing_key.public_key, true, algorithm: 'RS384')
    expect(payload).to include('iss' => 'test-client', 'sub' => 'test-client', 'aud' => 'https://epic.test/oauth2/token')
    expect(header).to include('kid' => 'test-kid', 'alg' => 'RS384')
  end

  { 'EPIC_ON_FHIR_CLIENT_ID' => '', 'EPIC_ON_FHIR_PRIVATE_KEY' => '' }.each do |setting, blank|
    context "when #{setting} is blank" do
      include_context 'with environment variables', { setting => blank }

      it 'raises naming the setting before any request' do
        expect { token }.to raise_error(Ehr::Settings::MissingSettingError, "#{setting} is not set")
        expect(a_request(:any, /.*/)).not_to have_been_made
      end
    end
  end
end
