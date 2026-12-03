# frozen_string_literal: true

namespace :clinic_locations do
  desc 'Adds clinic locations from CLINIC_LOCATIONS_JSON, e.g. ' \
       '[{"external_id": "1010300004", "name": "Beck Rd Family Medicine", ' \
       '"external_name": "Henry Ford Family Medicine - Beck Rd", "department": ""}]. ' \
       'DRY_RUN=1 only reports; UPDATE_EXISTING=1 also changes clinics whose details differ.'
  task add: :environment do
    entries = JSON.parse(ENV.fetch('CLINIC_LOCATIONS_JSON'))
    actor = ENV.fetch('CLINIC_LOCATIONS_ACTOR', 'clinic_locations:add')
    # Any DRY_RUN but an explicit falsey one (0, false, off) only reports.
    dry_run = ENV.key?('DRY_RUN') && ActiveModel::Type::Boolean.new.cast(ENV.fetch('DRY_RUN', nil)) != false
    # Only an explicit yes changes existing clinics; Boolean.cast would read "no" as true.
    update_existing = %w[1 true yes].include?(ENV.fetch('UPDATE_EXISTING', '').downcase)
    result = PaperTrail.request(whodunnit: actor) do
      Audited.audit_class.as_user(actor) do
        ClinicLocations::Add.call(entries, dry_run: dry_run, update_existing: update_existing)
      end
    end

    result.lines.each { |line| puts line }
    puts result.summary
    exit 1 if result.failed?
  rescue JSON::ParserError
    abort 'clinic_locations: CLINIC_LOCATIONS_JSON is not valid JSON'
  rescue KeyError => e
    abort "clinic_locations: #{e.message}"
  end
end
