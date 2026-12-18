# frozen_string_literal: true

class Question::ExternalLink < Question
  include ::Question::CloneableVariable

  PLACEHOLDER_PATTERN = /\.:([a-zA-Z0-9_.]+):\./
  SAFE_VALUE_PATTERN = /\A[A-Za-z0-9_-]{1,64}\z/

  attribute :settings, :json, default: -> { assign_default_values('settings') }

  def self.assign_default_values(attr)
    return super unless attr.to_s == 'settings'

    super.merge('interpolate_variables' => false)
  end

  def question_variables
    [body['variable']['name']]
  end

  def prepare_to_display(answers_var_values = nil)
    return self unless interpolate_variables? && answers_var_values.is_a?(Hash)

    payload = body&.dig('data', 0, 'payload')
    return self if payload.blank? || !PLACEHOLDER_PATTERN.match?(payload)

    interpolated_url = interpolate_query_values(payload, answers_var_values)
    return self if interpolated_url.nil?

    updated_body = body.deep_dup
    updated_body['data'][0]['payload'] = interpolated_url
    self.body = updated_body
    self
  end

  private

  def interpolate_variables?
    settings.is_a?(Hash) && settings['interpolate_variables'] == true
  end

  def interpolate_query_values(payload, answers_var_values)
    uri = URI.parse(payload)
    return unless uri.is_a?(URI::HTTP) && uri.host.present? && uri.query.present?
    return unless PLACEHOLDER_PATTERN.match?(uri.query)

    pairs = uri.query.split('&', -1).map do |pair|
      key, eq, value = pair.partition('=')
      eq.empty? ? pair : "#{key}=#{replace_placeholders(value, answers_var_values)}"
    end

    uri.query = pairs.join('&')
    uri.to_s
  rescue URI::InvalidURIError
    nil
  end

  def replace_placeholders(value, answers_var_values)
    value.gsub(PLACEHOLDER_PATTERN) do
      var = Regexp.last_match(1)
      safe_variable_value(var, answers_var_values)
    end
  end

  def safe_variable_value(var, answers_var_values)
    return '' if var.split('.').last&.casecmp?('name')

    raw_value = answers_var_values[var]
    return '' unless raw_value.is_a?(String) || raw_value.is_a?(Numeric)

    str = raw_value.to_s
    SAFE_VALUE_PATTERN.match?(str) ? str : ''
  end
end
