# frozen_string_literal: true

class EpicOnFhir::NotFound < StandardError
  attr_reader :total

  def initialize(message = nil, total: nil)
    super(message)
    @total = total
  end
end
