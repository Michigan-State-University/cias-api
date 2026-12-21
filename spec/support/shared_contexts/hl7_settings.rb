# frozen_string_literal: true

# For every spec that builds an HL7 message: CI's .env.template leaves the HL7 values blank, which makes
# the mappers raise. These are the values Henry Ford's receiving system assigned (formerly hard-coded),
# so the pinned MSH/TXA/OBX strings prove the output is byte-identical once a site configures them.
# HL7_PROCESSING_ID differs per environment (P in production); T here.
RSpec.shared_context 'with HL7 settings configured' do
  include_context 'with environment variables', {
    'HL7_SENDING_FACILITY' => 'HFHS',
    'HL7_RECEIVING_FACILITY' => 'HFH',
    'HL7_PROCESSING_ID' => 'T',
    'HL7_DOCUMENT_TYPE' => 'DASST-D',
    'HL7_OBSERVATION_VALUE_PREFIX' => 'EpicWBS^PDF^Base64',
    'HL7_REPORT_TIMEZONE' => 'Eastern Time (US & Canada)'
  }
end

# Dummy receiver values for specs that run the send job's pre-check, which requires them.
RSpec.shared_context 'with HL7 receiver configured' do
  include_context 'with environment variables', {
    'HL7_RECEIVER_URL' => 'https://receiver.test/hl7',
    'HL7_RECEIVER_TOKEN_URL' => 'https://receiver.test/token',
    'HL7_RECEIVER_USERNAME' => 'cias-user',
    'HL7_RECEIVER_PASSWORD' => 'user-password',
    'HL7_RECEIVER_CLIENT_ID' => 'cias-client',
    'HL7_RECEIVER_CLIENT_SECRET' => 'client-secret'
  }
end
