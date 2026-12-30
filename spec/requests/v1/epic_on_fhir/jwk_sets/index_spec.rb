# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'GET /v1/jwk-set', type: :request do
  before do
    get v1_jwk_set_path
  end

  it 'expect correct main key' do
    expect(json_response.keys).to match_array('keys')
  end

  it 'has correct keys' do
    expect(json_response['keys'].first.keys).to match_array(%w[kty n e kid alg])
  end

  # The variable is passed as the private key's passphrase, which an unencrypted key ignores.
  context 'when EPIC_ON_FHIR_PUBLIC_KEY is not set' do
    include_context 'with environment variables', { 'EPIC_ON_FHIR_PUBLIC_KEY' => nil }

    it 'still publishes the key' do
      expect(response).to have_http_status(:ok)
      expect(json_response['keys'].first.keys).to match_array(%w[kty n e kid alg])
    end
  end
end
