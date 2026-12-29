# frozen_string_literal: true

class Api::EpicOnFhir::PatientVerification < Api::EpicOnFhir::BaseService
  def self.call(first_name, last_name, birth_date, phone_number, phone_type, postal_code, mrn = nil)
    new(first_name, last_name, birth_date, phone_number, phone_type, postal_code, mrn).call
  end

  def initialize(first_name, last_name, birth_date, phone_number, phone_type, postal_code, mrn = nil)
    super()
    @first_name = first_name
    @last_name = last_name
    @birth_date = birth_date
    @phone_number = phone_number
    @phone_type = phone_type
    @postal_code = postal_code
    @mrn = mrn
  end

  attr_reader :first_name, :last_name, :birth_date, :phone_number, :phone_type, :postal_code, :mrn

  private

  def request
    connection = Faraday.new endpoint, ssl: Api::EpicOnFhir::SslOptions.call

    connection.post do |request|
      request.headers['Authorization'] = "#{authentication[:token_type]} #{authentication[:access_token]}"
      request.headers['Content-Type'] = 'application/fhir+json'
      request.headers['Accept'] = 'application/fhir+json'
      request.body = body
    end
  end

  def body
    parameters = {
      resourceType: 'Parameters',
      parameter: [
        {
          name: 'resource',
          resource: {
            resourceType: 'Patient',
            name: [
              {
                family: last_name,
                given: [first_name]
              }
            ],
            birthDate: birth_date,
            telecom: [
              {
                system: 'phone',
                value: phone_number,
                use: phone_type
              }
            ],
            address: [
              {
                postalCode: postal_code
              }
            ]
          }
        },
        {
          name: 'onlyCertainMatches',
          valueBoolean: 'true'
        }
      ]
    }

    if mrn.present?
      parameters[:parameter][0][:resource][:identifier] = [
        {
          use: 'usual',
          system: Ehr::Settings.fetch_required('EPIC_ON_FHIR_SYSTEM'),
          value: mrn
        }
      ]
    end

    parameters.to_json
  end

  def not_found_condition?(response)
    response[:total] != 1
  end

  def endpoint
    "#{Ehr::Settings.fetch_required('EPIC_ON_FHIR_PATIENT_ENDPOINT')}$match"
  end
end
