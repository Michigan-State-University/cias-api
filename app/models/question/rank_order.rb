# frozen_string_literal: true

class Question::RankOrder < Question
  attribute :settings, :json, default: -> { assign_default_values('settings') }

  validate :item_variables_are_unique

  def self.assign_default_values(attr)
    super.merge({ 'required' => true })
  end

  def csv_header_names
    item_variable_names
  end

  def question_variables
    item_variable_names
  end

  def variable_clone_prefix(taken_variables)
    body_data&.each do |row|
      current = row.dig('variable', 'name')
      next if current.blank?

      new_variable = "clone_#{current}"
      new_variable = variable_with_clone_index(taken_variables, current) if taken_variables.include?(new_variable)
      row['variable']['name'] = new_variable
    end
  end

  def translate_body(translator, source_language_name_short, destination_language_name_short)
    body['data'].each do |row|
      row['original_text'] = row['payload']
      row['payload'] = translator.translate(row['payload'], source_language_name_short, destination_language_name_short)
    end
  end

  def extract_variables_from_params(params)
    data = params.dig(:body, :data)
    return [] if data.blank?

    data.filter_map do |row|
      variable_name = row.dig(:variable, :name)
      { 'name' => variable_name } if variable_name.present?
    end
  end

  def question_answers
    map_rows_to_answers(body['data'])
  end

  def extract_answers_from_params(params)
    map_rows_to_answers(params.dig(:body, :data))
  end

  private

  def item_variables_are_unique
    names = item_variable_names.compact_blank.map(&:downcase)
    return if names.uniq.size == names.size

    errors.add(:base, I18n.t('activerecord.errors.models.question.duplicated_item_variable'))
  end

  def item_variable_names
    Array(body['data']).map { |row| row.dig('variable', 'name') }
  end

  def map_rows_to_answers(data)
    return [] if data.blank?

    data.map do |row|
      row = row.with_indifferent_access if row.is_a?(Hash)

      {
        'id' => row['id'],
        'name' => row.dig('variable', 'name').presence,
        'payload' => row['payload'],
        'value' => nil
      }
    end
  end
end
