# frozen_string_literal: true

class V1::Question::AnswerOptionsChangeDetectors::RankOrderDetector < V1::Question::AnswerOptionsChangeDetectors::MultipleDetector
  def detect_deleted_options(old_options, new_options)
    deleted = super.map { |option| option.merge('variable' => option['name'].to_s) }

    deleted + stale_rank_options(old_options, new_options)
  end

  private

  def stale_rank_options(old_options, new_options)
    kept = new_options.select { |option| option['name'].present? }
    return [] if kept.size >= old_options.count { |option| option['name'].present? }

    ((kept.size + 1)..old_options.size).flat_map do |rank|
      kept.map do |option|
        { 'variable' => option['name'].to_s, 'payload' => option['payload'], 'value' => rank.to_s }
      end
    end
  end

  def find_matching_option(old_opt, new_options, use_value_matching = true)
    old_id = old_opt['id']

    if old_id.present?
      match_by_id = new_options.find { |opt| opt['id'] == old_id }
      return match_by_id if match_by_id
    end

    super
  end
end
