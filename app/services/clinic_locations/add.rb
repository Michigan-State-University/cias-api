# frozen_string_literal: true

# Never sets the Epic location ids: they differ per environment, and verification
# fills in auxiliary_epic_identifier on the first match by name.
class ClinicLocations::Add
  ATTRIBUTES = %w[external_id name external_name department].freeze
  REQUIRED = %w[external_id name external_name].freeze
  OUTCOMES = %i[created updated unchanged conflict invalid].freeze

  Result = Struct.new(:lines, :counts, :dry_run, keyword_init: true) do
    def failed?
      counts[:conflict].positive? || counts[:invalid].positive?
    end

    def summary
      "clinic_locations: #{OUTCOMES.map { |key| "#{key}=#{counts[key]}" }.join(' ')} (#{outcome})"
    end

    def outcome
      return 'nothing saved' if failed?

      dry_run ? 'dry run, nothing saved' : 'saved'
    end
  end

  def self.call(entries, dry_run: false, update_existing: false)
    new(entries, dry_run: dry_run, update_existing: update_existing).call
  end

  def initialize(entries, dry_run:, update_existing:)
    @entries = entries
    @dry_run = dry_run
    @update_existing = update_existing
    @lines = []
    @counts = OUTCOMES.index_with(0)
  end

  def call
    rows = validated_rows
    if counts[:invalid].zero?
      ClinicLocation.transaction(requires_new: true) do
        rows.each { |attributes| save(attributes) }
        raise ActiveRecord::Rollback if dry_run || counts[:conflict].positive?
      end
    end
    Result.new(lines: lines, counts: counts, dry_run: dry_run)
  end

  private

  attr_reader :entries, :dry_run, :update_existing, :lines, :counts

  def validated_rows
    return invalid('expected a non-empty JSON array of clinics') unless entries.is_a?(Array) && entries.any?

    rows = entries.each_with_index.filter_map { |entry, index| validated_row(entry, index) }
    rows.group_by { |row| row['external_id'] }.each do |external_id, duplicates|
      invalid("external_id #{external_id} appears #{duplicates.size} times") if duplicates.size > 1
    end
    rows
  end

  def validated_row(entry, index)
    return invalid("clinic #{index + 1}: expected an object") unless entry.is_a?(Hash)

    unknown = entry.keys - ATTRIBUTES
    return invalid("clinic #{index + 1}: unknown keys #{unknown.join(', ')} (allowed: #{ATTRIBUTES.join(', ')})") if unknown.any?

    row = entry.compact
    row['external_id'] = row['external_id'].to_s if row['external_id'].is_a?(Integer)
    not_text = row.keys.reject { |key| row[key].is_a?(String) }
    return invalid("clinic #{index + 1}: #{not_text.join(', ')} must be text") if not_text.any?

    row.transform_values!(&:strip)
    missing = REQUIRED.select { |key| row[key].blank? }
    return invalid("clinic #{index + 1}: missing #{missing.join(', ')}") if missing.any?

    hidden = row.keys.select { |key| row[key].match?(/[[:space:]&&[^ ]]|\p{C}/) }
    return invalid("clinic #{index + 1}: #{hidden.join(', ')} has a tab, line break, non-breaking space or other hidden character") if hidden.any?
    return invalid("clinic #{index + 1}: external_id must be digits only") unless row['external_id'].match?(/\A\d+\z/)

    row
  end

  def save(attributes)
    clinic = ClinicLocation.find_by(external_id: attributes['external_id'])
    return create(attributes) if clinic.nil?

    changes = attributes.reject { |key, value| clinic[key].to_s == value }
    return record(:unchanged, clinic, '') if changes.empty?

    described = changes.map { |key, value| "#{key} #{clinic[key].inspect} -> #{value.inspect}" }.join(', ')
    return record(:conflict, clinic, "differs (#{described}); set UPDATE_EXISTING to change it") unless update_existing

    clinic.update!(changes)
    record(:updated, clinic, "#{described}; used by #{clinic.interventions.count} intervention(s)")
  end

  def create(attributes)
    clinic = ClinicLocation.create!({ 'department' => '' }.merge(attributes))
    record(:created, clinic, '')
  end

  # The string verification compares with Epic's lowercased appointment location.
  def record(outcome, clinic, detail)
    counts[outcome] += 1
    match = "#{clinic.department} #{clinic.external_name}".downcase.lstrip
    lines << "#{outcome}: #{clinic.external_id} #{clinic.name.inspect}, matches Epic location #{match.inspect}#{" (#{detail})" if detail.present?}"
  end

  def invalid(message)
    counts[:invalid] += 1
    lines << "invalid: #{message}"
    nil
  end
end
