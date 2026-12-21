# frozen_string_literal: true

class Answer::Phone < Answer
  def preferred_time_enabled?
    question&.settings&.dig('preferred_time') != false
  end

  def csv_row_value(data)
    if data['value']['time_ranges'].present?
      "{provided_number => #{data['value']['prefix']}#{data['value']['number']}, selected_time_ranges => #{data['value']['time_ranges']}, timezone => #{data['value']['timezone']}}"
    elsif data['value']['timezone'].present?
      "{provided_number => #{data['value']['prefix']}#{data['value']['number']}, timezone => #{data['value']['timezone']}}"
    else
      "{provided_number => #{data['value']['prefix']}#{data['value']['number']}}"
    end
  end
end
