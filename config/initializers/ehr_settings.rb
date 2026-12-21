# frozen_string_literal: true

Rails.application.config.after_initialize do
  Ehr::Settings.report_missing_barcode_scan_settings
end
