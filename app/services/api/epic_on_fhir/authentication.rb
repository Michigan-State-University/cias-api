# frozen_string_literal: true

class Api::EpicOnFhir::Authentication
  GRANT_TYPE = 'client_credentials'
  CLIENT_ASSERTION_TYPE = 'urn:ietf:params:oauth:client-assertion-type:jwt-bearer'

  def self.call
    new.call
  end

  def call
    connection = Faraday.new endpoint, ssl: Api::EpicOnFhir::SslOptions.call

    response = connection.post do |request|
      request.headers['Content-Type'] = 'application/x-www-form-urlencoded'
      request.body = URI.encode_www_form(params)
    end

    raise EpicOnFhir::AuthenticationError, I18n.t('epic_on_fhir.error.authentication') if response.status != 200

    JSON.parse(response.body).symbolize_keys
  end

  private

  def params
    {
      grant_type: GRANT_TYPE,
      client_assertion_type: CLIENT_ASSERTION_TYPE,
      client_assertion: client_assertion
    }
  end

  def client_assertion
    JWT.encode jwt_payload, key, algorithm, jwt_header
  end

  def jwt_header
    {
      alg: algorithm,
      typ: 'JWT',
      kid: Ehr::Settings.fetch_required('EPIC_ON_FHIR_KID')
    }
  end

  def jwt_payload
    {
      iss: client_id,
      sub: client_id,
      aud: endpoint,
      jti: SecureRandom.uuid,
      exp: 5.minutes.from_now.to_i
    }
  end

  def key
    OpenSSL::PKey::RSA.new Ehr::Settings.fetch_required('EPIC_ON_FHIR_PRIVATE_KEY'), Ehr::Settings.fetch('EPIC_ON_FHIR_PUBLIC_KEY')
  end

  def endpoint
    Ehr::Settings.fetch_required('EPIC_ON_FHIR_AUTHENTICATION_ENDPOINT')
  end

  def algorithm
    Ehr::Settings.fetch_required('EPIC_ON_FHIR_AUTHENTICATION_ALGORITHM')
  end

  def client_id
    Ehr::Settings.fetch_required('EPIC_ON_FHIR_CLIENT_ID')
  end
end
