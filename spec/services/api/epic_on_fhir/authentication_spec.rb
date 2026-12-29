# frozen_string_literal: true

require 'rails_helper'
require 'webmock/rspec'

describe Api::EpicOnFhir::Authentication do
  subject(:token) { described_class.call }

  include_context 'with environment variables', {
    'EPIC_ON_FHIR_AUTHENTICATION_ENDPOINT' => 'https://epic.test/oauth2/token',
    'EPIC_ON_FHIR_AUTHENTICATION_ALGORITHM' => 'RS384',
    'EPIC_ON_FHIR_KID' => 'test-kid',
    'EPIC_ON_FHIR_CLIENT_ID' => 'test-client'
  }

  let(:rsa_key) { OpenSSL::PKey::RSA.new(2048) }

  before do
    allow_any_instance_of(described_class).to receive(:call).and_call_original
    allow_any_instance_of(described_class).to receive(:key).and_return(rsa_key)
  end

  it 'signs the token request with the settings read when it is called' do
    assertion = nil
    stub_request(:post, 'https://epic.test/oauth2/token')
      .with { |request| assertion = URI.decode_www_form(request.body).to_h['client_assertion'] }
      .to_return(status: 200, body: { access_token: 'abc', token_type: 'Bearer' }.to_json)

    expect(token).to include(access_token: 'abc')
    payload, header = JWT.decode(assertion, rsa_key.public_key, true, algorithm: 'RS384')
    expect(payload).to include('iss' => 'test-client', 'sub' => 'test-client', 'aud' => 'https://epic.test/oauth2/token')
    expect(header).to include('kid' => 'test-kid', 'alg' => 'RS384')
  end

  context 'when the client ID is blank' do
    include_context 'with environment variables', { 'EPIC_ON_FHIR_CLIENT_ID' => '' }

    it 'raises naming the setting before any request' do
      expect { token }.to raise_error(Ehr::Settings::MissingSettingError, 'EPIC_ON_FHIR_CLIENT_ID is not set')
      expect(a_request(:any, /.*/)).not_to have_been_made
    end
  end
end
