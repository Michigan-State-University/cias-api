# frozen_string_literal: true

class Answer::RankOrder < Answer
  before_validation :normalize_ranks
  validate :ranks_cover_every_item

  private

  def normalize_ranks
    rows = body_data
    return unless rows.is_a?(Array)
    return unless rows.any? { |row| row.is_a?(Hash) && row['value'].is_a?(Integer) }

    normalized = rows.map do |row|
      next row unless row.is_a?(Hash) && row['value'].is_a?(Integer)

      row.merge('value' => row['value'].to_s)
    end
    self.body = decrypted_body.merge('data' => normalized)
  end

  def ranks_cover_every_item
    return unless new_record? || will_save_change_to_body_ciphertext? || will_save_change_to_skipped?

    rows = body_data || []
    unless rows.is_a?(Array) && rows.all?(Hash)
      errors.add(:body, I18n.t('activerecord.errors.models.answer/rank_order.invalid_shape'))
      return
    end

    return if skipped
    return unless question.is_a?(Question::RankOrder)

    expected = question.question_variables.compact_blank.map(&:to_s)
    ranked = rows.select { |row| row['var'].present? }
    given = ranked.map { |row| row['var'].to_s }
    if given.sort != expected.sort
      errors.add(:body, I18n.t('activerecord.errors.models.answer/rank_order.incomplete'))
      return
    end

    ranks = ranked.map { |row| rank_of(row['value']) }
    return unless ranks.include?(nil) || ranks.sort != (1..expected.size).to_a

    errors.add(:body, I18n.t('activerecord.errors.models.answer/rank_order.invalid_ranks', count: expected.size))
  end

  def rank_of(value)
    return value if value.is_a?(Integer)
    return value.to_i if value.is_a?(String) && value.match?(/\A[1-9]\d*\z/)

    nil
  end
end
