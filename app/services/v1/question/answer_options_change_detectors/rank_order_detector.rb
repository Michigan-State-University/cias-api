# frozen_string_literal: true

class V1::Question::AnswerOptionsChangeDetectors::RankOrderDetector < V1::Question::AnswerOptionsChangeDetectors::MultipleDetector
  def detect_changes(old_options, new_options)
    super.reject { |change| change['variable'].blank? }
  end

  def detect_newly_named_options(old_options, new_options)
    old_by_id = old_options.index_by { |option| option['id'] }
    previous_size = old_options.count { |option| option['name'].present? }

    new_options.each_with_index.filter_map do |option, index|
      next if option['name'].blank?

      previous = old_by_id[option['id']] || old_options[index]
      next if previous.nil? || previous['name'].present?

      { 'variable' => option['name'], 'payload' => option['payload'], 'value' => '', 'previous_size' => previous_size }
    end
  end

  def detect_unnamed_options(old_options, new_options)
    unnamed(old_options, new_options) + stale_rank_options(old_options, new_options)
  end

  def detect_deleted_options(old_options, new_options)
    deleted = super.map { |option| option.merge('variable' => option['name'].to_s) }

    deleted + stale_rank_options(old_options, new_options)
  end

  private

  def unnamed(old_options, new_options)
    new_by_id = new_options.index_by { |option| option['id'] }

    old_options.each_with_index.filter_map do |option, index|
      next if option['name'].blank?

      current = new_by_id[option['id']] || new_options[index]
      next if current.nil? || current['name'].present?

      { 'variable' => option['name'], 'payload' => option['payload'] }
    end
  end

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
