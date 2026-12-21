# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_11_30_130000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "btree_gin"
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pgcrypto"
  enable_extension "uuid-ossp"

  create_table "active_storage_attachments", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name", null: false
    t.uuid "record_id", null: false
    t.string "record_type", null: false
    t.uuid "blob_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", precision: nil, null: false
    t.string "description"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "alert_phones", force: :cascade do |t|
    t.uuid "sms_plan_id", null: false
    t.bigint "phone_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "answers", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "type"
    t.uuid "question_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "user_session_id"
    t.text "body_ciphertext"
    t.boolean "skipped", default: false
    t.uuid "next_session_id"
    t.boolean "draft", default: false
    t.boolean "alternative_branch", default: false
    t.jsonb "video_stats", default: {}
    t.index ["question_id"], name: "index_answers_on_question_id"
    t.index ["type"], name: "index_answers_on_type"
    t.index ["user_session_id", "question_id"], name: "index_answers_on_user_session_id_and_question_id", unique: true, where: "((created_at > '2023-11-16 13:40:48'::timestamp without time zone) AND (NOT ((type)::text = ANY (ARRAY['Answer::Sms'::text, 'Answer::SmsInformation'::text]))))"
    t.index ["user_session_id"], name: "index_answers_on_user_session_id"
  end

  create_table "audios", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "sha256", null: false
    t.integer "usage_counter", default: 1
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "language"
    t.string "voice_type"
    t.index ["sha256", "language", "voice_type"], name: "index_audios_on_sha256_and_language_and_voice_type", unique: true
    t.index ["sha256"], name: "index_audios_on_sha256", unique: true
  end

  create_table "audits", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "auditable_id"
    t.string "auditable_type"
    t.integer "associated_id"
    t.string "associated_type"
    t.uuid "user_id"
    t.string "user_type"
    t.string "username"
    t.string "action"
    t.jsonb "audited_changes"
    t.integer "version", default: 0
    t.string "comment"
    t.string "remote_address"
    t.string "request_uuid"
    t.datetime "created_at"
    t.index ["associated_type", "associated_id"], name: "associated_index"
    t.index ["auditable_type", "auditable_id", "version"], name: "auditable_index"
    t.index ["created_at"], name: "index_audits_on_created_at"
    t.index ["request_uuid"], name: "index_audits_on_request_uuid"
    t.index ["user_id", "user_type"], name: "user_index"
  end

  create_table "bulk_import_payloads", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "researcher_id", null: false
    t.uuid "intervention_id", null: false
    t.text "payload_ciphertext", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_bulk_import_payloads_on_created_at"
    t.index ["intervention_id"], name: "index_bulk_import_payloads_on_intervention_id"
    t.index ["researcher_id"], name: "index_bulk_import_payloads_on_researcher_id"
  end

  create_table "cat_mh_google_tts_voices", force: :cascade do |t|
    t.integer "google_tts_voice_id"
    t.integer "cat_mh_language_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "cat_mh_languages", force: :cascade do |t|
    t.integer "language_id"
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "cat_mh_populations", force: :cascade do |t|
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "cat_mh_test_attributes", force: :cascade do |t|
    t.string "name"
    t.string "variable_type"
    t.string "range"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "cat_mh_test_type_languages", force: :cascade do |t|
    t.integer "cat_mh_language_id"
    t.integer "cat_mh_test_type_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "cat_mh_test_type_time_frames", force: :cascade do |t|
    t.integer "cat_mh_time_frame_id"
    t.integer "cat_mh_test_type_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "cat_mh_test_types", force: :cascade do |t|
    t.string "short_name"
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "cat_mh_population_id"
    t.index ["cat_mh_population_id"], name: "index_cat_mh_test_types_on_cat_mh_population_id"
  end

  create_table "cat_mh_time_frames", force: :cascade do |t|
    t.integer "timeframe_id"
    t.string "description"
    t.string "short_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "cat_mh_variables", force: :cascade do |t|
    t.bigint "cat_mh_test_attribute_id"
    t.bigint "cat_mh_test_type_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cat_mh_test_attribute_id"], name: "index_cat_mh_variables_on_cat_mh_test_attribute_id"
    t.index ["cat_mh_test_type_id"], name: "index_cat_mh_variables_on_cat_mh_test_type_id"
  end

  create_table "chart_statistics", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "label"
    t.uuid "organization_id", null: false
    t.uuid "health_system_id", null: false
    t.uuid "health_clinic_id", null: false
    t.uuid "chart_id", null: false
    t.uuid "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "filled_at", precision: nil
    t.uuid "user_session_id"
    t.index ["chart_id"], name: "index_chart_statistics_on_chart_id"
    t.index ["health_clinic_id"], name: "index_chart_statistics_on_health_clinic_id"
    t.index ["health_system_id"], name: "index_chart_statistics_on_health_system_id"
    t.index ["organization_id"], name: "index_chart_statistics_on_organization_id"
    t.index ["user_id"], name: "index_chart_statistics_on_user_id"
    t.index ["user_session_id"], name: "index_chart_statistics_on_user_session_id"
  end

  create_table "charts", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.string "status", default: "draft"
    t.jsonb "formula"
    t.uuid "dashboard_section_id"
    t.datetime "published_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "chart_type", default: "bar_chart"
    t.boolean "trend_line", default: false, null: false
    t.integer "position", default: 1, null: false
    t.string "interval_type", default: "monthly"
    t.datetime "date_range_start", precision: nil
    t.datetime "date_range_end", precision: nil
    t.datetime "regenerating_since"
    t.index ["dashboard_section_id"], name: "index_charts_on_dashboard_section_id"
  end

  create_table "clinic_locations", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "department", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "external_id"
    t.string "external_name"
    t.string "epic_identifier", default: ""
    t.string "auxiliary_epic_identifier", default: ""
    t.index ["external_id"], name: "index_clinic_locations_on_external_id", unique: true
  end

  create_table "collaborators", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.boolean "view", default: true, null: false
    t.boolean "edit", default: false, null: false
    t.boolean "data_access", default: false, null: false
    t.uuid "user_id", null: false
    t.uuid "intervention_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["intervention_id"], name: "index_collaborators_on_intervention_id"
    t.index ["user_id", "intervention_id"], name: "index_collaborators_on_user_id_and_intervention_id", unique: true
    t.index ["user_id"], name: "index_collaborators_on_user_id"
  end

  create_table "consumption_results", force: :cascade do |t|
    t.jsonb "body"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "day_id", null: false
    t.index ["day_id"], name: "index_consumption_results_on_day_id"
  end

  create_table "dashboard_sections", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.uuid "reporting_dashboard_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "position", default: 1, null: false
    t.index ["name", "reporting_dashboard_id"], name: "index_dashboard_sections_on_name_and_reporting_dashboard_id", unique: true
    t.index ["reporting_dashboard_id"], name: "index_dashboard_sections_on_reporting_dashboard_id"
  end

  create_table "days", force: :cascade do |t|
    t.date "exact_date", null: false
    t.uuid "user_session_id", null: false
    t.uuid "question_group_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["question_group_id"], name: "index_days_on_question_group_id"
    t.index ["user_session_id"], name: "index_days_on_user_session_id"
  end

  create_table "downloaded_reports", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "generated_report_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["generated_report_id"], name: "index_downloaded_reports_on_generated_report_id"
    t.index ["user_id", "generated_report_id"], name: "index_downloaded_reports_on_user_id_and_generated_report_id"
    t.index ["user_id"], name: "index_downloaded_reports_on_user_id"
  end

  create_table "e_intervention_admin_organizations", force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "organization_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id"], name: "index_e_intervention_admin_organizations_on_organization_id"
    t.index ["user_id"], name: "index_e_intervention_admin_organizations_on_user_id"
  end

  create_table "events", force: :cascade do |t|
    t.string "name", default: ""
    t.bigint "day_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["day_id"], name: "index_events_on_day_id"
  end

  create_table "folder_interventions", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "folder_id", null: false
    t.uuid "intervention_id", null: false
    t.uuid "user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["folder_id"], name: "index_folder_interventions_on_folder_id"
    t.index ["intervention_id"], name: "index_folder_interventions_on_intervention_id"
    t.index ["user_id"], name: "index_folder_interventions_on_user_id"
    t.index ["intervention_id", "user_id"], name: "index_folder_interventions_one_personal_per_user", unique: true, where: "(user_id IS NOT NULL)"
    t.index ["intervention_id"], name: "index_folder_interventions_one_per_organization", unique: true, where: "(user_id IS NULL)"
  end

  create_table "folders", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name", null: false
    t.uuid "user_id"
    t.uuid "organization_id"
    t.uuid "parent_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "organization_id, COALESCE(parent_id, '00000000-0000-0000-0000-000000000000'::uuid), lower((name)::text)", name: "index_folders_on_organization_id_and_parent_and_lower_name", unique: true, where: "(organization_id IS NOT NULL)"
    t.index "user_id, COALESCE(parent_id, '00000000-0000-0000-0000-000000000000'::uuid), lower((name)::text)", name: "index_folders_on_user_id_and_parent_and_lower_name", unique: true, where: "(user_id IS NOT NULL)"
    t.index ["parent_id"], name: "index_folders_on_parent_id"
    t.check_constraint "num_nonnulls(user_id, organization_id) = 1", name: "folders_exactly_one_owner"
    t.check_constraint "parent_id IS NULL OR parent_id <> id", name: "folders_parent_is_not_self"
  end

  create_table "generated_reports", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name"
    t.uuid "report_template_id"
    t.uuid "user_session_id"
    t.string "report_for", default: "third_party", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "participant_id"
    t.index ["participant_id"], name: "index_generated_reports_on_participant_id"
    t.index ["report_for"], name: "index_generated_reports_on_report_for"
    t.index ["report_template_id"], name: "index_generated_reports_on_report_template_id"
    t.index ["user_session_id"], name: "index_generated_reports_on_user_session_id"
  end

  create_table "generated_reports_third_party_users", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "generated_report_id"
    t.uuid "third_party_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["generated_report_id"], name: "index_reports_third_party_users_on_reports_id"
    t.index ["third_party_id"], name: "index_third_party_users_reports_on_reports_id"
  end

  create_table "good_jobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.text "queue_name"
    t.integer "priority"
    t.jsonb "serialized_params"
    t.datetime "scheduled_at", precision: nil
    t.datetime "performed_at", precision: nil
    t.datetime "finished_at", precision: nil
    t.text "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "active_job_id"
    t.text "concurrency_key"
    t.text "cron_key"
    t.uuid "retried_good_job_id"
    t.datetime "cron_at", precision: nil
    t.index ["active_job_id", "created_at"], name: "index_good_jobs_on_active_job_id_and_created_at"
    t.index ["concurrency_key"], name: "index_good_jobs_on_concurrency_key_when_unfinished", where: "(finished_at IS NULL)"
    t.index ["cron_key", "created_at"], name: "index_good_jobs_on_cron_key_and_created_at"
    t.index ["cron_key", "cron_at"], name: "index_good_jobs_on_cron_key_and_cron_at", unique: true
    t.index ["queue_name", "scheduled_at"], name: "index_good_jobs_on_queue_name_and_scheduled_at", where: "(finished_at IS NULL)"
    t.index ["scheduled_at"], name: "index_good_jobs_on_scheduled_at", where: "(finished_at IS NULL)"
  end

  create_table "google_languages", force: :cascade do |t|
    t.string "language_code"
    t.string "language_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "google_tts_language_id"
    t.index ["google_tts_language_id"], name: "index_google_languages_on_google_tts_language_id"
  end

  create_table "google_tts_languages", force: :cascade do |t|
    t.string "language_name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "google_tts_voices", force: :cascade do |t|
    t.integer "google_tts_language_id"
    t.string "voice_label"
    t.string "voice_type"
    t.string "language_code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["google_tts_language_id"], name: "index_google_tts_voices_on_google_tts_language_id"
  end

  create_table "health_clinic_invitations", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "health_clinic_id"
    t.string "invitation_token"
    t.datetime "accepted_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["health_clinic_id"], name: "index_health_clinic_invitations_on_health_clinic_id"
    t.index ["invitation_token"], name: "index_health_clinic_invitations_on_invitation_token"
    t.index ["user_id"], name: "index_health_clinic_invitations_on_user_id"
  end

  create_table "health_clinics", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name", null: false
    t.uuid "health_system_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at", precision: nil
    t.index ["deleted_at"], name: "index_health_clinics_on_deleted_at"
    t.index ["health_system_id"], name: "index_health_clinics_on_health_system_id"
    t.index ["name", "health_system_id"], name: "index_health_clinics_on_name_and_health_system_id", unique: true
  end

  create_table "health_system_invitations", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "health_system_id"
    t.string "invitation_token"
    t.datetime "accepted_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["health_system_id"], name: "index_health_system_invitations_on_health_system_id"
    t.index ["invitation_token"], name: "index_health_system_invitations_on_invitation_token"
    t.index ["user_id"], name: "index_health_system_invitations_on_user_id"
  end

  create_table "health_systems", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name", null: false
    t.uuid "organization_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "deleted_at", precision: nil
    t.index ["deleted_at"], name: "index_health_systems_on_deleted_at"
    t.index ["name", "organization_id"], name: "index_health_systems_on_name_and_organization_id", unique: true
    t.index ["organization_id"], name: "index_health_systems_on_organization_id"
  end

  create_table "hfhs_patient_details", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "patient_id_ciphertext"
    t.string "first_name_ciphertext"
    t.string "last_name_ciphertext"
    t.string "dob_ciphertext"
    t.string "sex_ciphertext"
    t.string "visit_id_ciphertext", default: ""
    t.string "zip_code_ciphertext", default: ""
    t.string "patient_id_bidx"
    t.string "first_name_bidx"
    t.string "last_name_bidx"
    t.string "dob_bidx"
    t.string "sex_bidx"
    t.string "zip_code_bidx"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "phone_number_ciphertext"
    t.string "phone_number_bidx"
    t.string "phone_type_ciphertext"
    t.string "phone_type_bidx"
    t.string "provided_first_name_ciphertext"
    t.string "provided_last_name_ciphertext"
    t.string "provided_dob_ciphertext"
    t.string "provided_sex_ciphertext"
    t.string "provided_zip_ciphertext"
    t.string "provided_phone_type_ciphertext"
    t.string "provided_phone_number_ciphertext"
    t.string "provided_first_name_bidx"
    t.string "provided_last_name_bidx"
    t.string "provided_dob_bidx"
    t.string "provided_sex_bidx"
    t.string "provided_zip_bidx"
    t.string "provided_phone_type_bidx"
    t.string "provided_phone_number_bidx"
    t.boolean "pending", default: false, null: false
    t.text "epic_id_ciphertext"
    t.uuid "drafted_by_id"
    t.index ["drafted_by_id"], name: "index_hfhs_patient_details_on_drafted_by_id"
    t.index ["first_name_bidx", "last_name_bidx", "dob_bidx", "sex_bidx", "zip_code_bidx"], name: "index_basic_hfhs_patient_details"
    t.index ["patient_id_bidx"], name: "index_hfhs_patient_details_on_patient_id_bidx"
  end

  create_table "imported_files", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "intervention_accesses", force: :cascade do |t|
    t.uuid "intervention_id", null: false
    t.string "email", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["intervention_id"], name: "index_intervention_accesses_on_intervention_id"
  end

  create_table "intervention_locations", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "intervention_id"
    t.uuid "clinic_location_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["clinic_location_id"], name: "index_intervention_locations_on_clinic_location_id"
    t.index ["intervention_id"], name: "index_intervention_locations_on_intervention_id"
  end

  create_table "intervention_navigators", force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "intervention_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["intervention_id"], name: "index_intervention_navigators_on_intervention_id"
    t.index ["user_id"], name: "index_intervention_navigators_on_user_id"
  end

  create_table "interventions", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name"
    t.uuid "user_id", null: false
    t.datetime "published_at", precision: nil
    t.string "status", default: "draft"
    t.string "shared_to", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "organization_id"
    t.bigint "google_language_id", null: false
    t.boolean "from_deleted_organization", default: false, null: false
    t.string "type", default: "Intervention", null: false
    t.string "additional_text", default: ""
    t.jsonb "original_text"
    t.string "cat_mh_application_id"
    t.string "cat_mh_organization_id"
    t.integer "cat_mh_pool"
    t.integer "created_cat_mh_session_count", default: 0
    t.boolean "is_access_revoked", default: true
    t.string "license_type", default: "limited"
    t.boolean "is_hidden", default: false
    t.integer "sessions_count"
    t.boolean "quick_exit", default: false
    t.boolean "live_chat_enabled", default: false, null: false
    t.boolean "hfhs_access", default: false
    t.integer "current_narrator", default: 0
    t.uuid "current_editor_id"
    t.integer "conversations_count"
    t.string "sensitive_data_state", default: "collected", null: false
    t.datetime "clear_sensitive_data_scheduled_at", precision: nil
    t.integer "navigators_count", default: 0
    t.datetime "paused_at", precision: nil
    t.string "note"
    t.index ["current_editor_id"], name: "index_interventions_on_current_editor_id"
    t.index ["google_language_id"], name: "index_interventions_on_google_language_id"
    t.index ["name", "user_id"], name: "index_interventions_on_name_and_user_id", using: :gin
    t.index ["name"], name: "index_interventions_on_name"
    t.index ["organization_id"], name: "index_interventions_on_organization_id"
    t.index ["shared_to"], name: "index_interventions_on_shared_to"
    t.index ["status"], name: "index_interventions_on_status"
    t.index ["user_id"], name: "index_interventions_on_user_id"
  end

  create_table "invitations", force: :cascade do |t|
    t.uuid "invitable_id"
    t.string "invitable_type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "email_ciphertext"
    t.string "email_bidx"
    t.uuid "health_clinic_id"
    t.index ["email_bidx"], name: "index_invitations_on_email_bidx"
    t.index ["health_clinic_id"], name: "index_invitations_on_health_clinic_id"
  end

  create_table "links", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "url"
    t.string "slug"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["url", "slug"], name: "index_links_on_url_and_slug", unique: true
  end

  create_table "live_chat_conversations", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "intervention_id", null: false
    t.string "current_screen_title"
    t.string "participant_location_history", default: [], null: false, array: true
    t.datetime "archived_at", precision: nil
  end

  create_table "live_chat_interlocutors", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "conversation_id", null: false
    t.uuid "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "live_chat_links", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.text "url", null: false
    t.string "display_name", default: "", null: false
    t.uuid "navigator_setup_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "link_for", default: 0
  end

  create_table "live_chat_messages", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.text "content_ciphertext", default: "", null: false
    t.uuid "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "live_chat_interlocutor_id", null: false
    t.boolean "is_read", default: false, null: false
  end

  create_table "live_chat_navigator_setups", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "no_navigator_available_message", default: "Welcome to our in-session support!", null: false
    t.string "contact_email", default: "", null: false
    t.uuid "intervention_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "contact_message", default: "You can contact us directly by using details below"
  end

  create_table "live_chat_summoning_users", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "intervention_id", null: false
    t.datetime "unlock_next_call_out_time", precision: nil
    t.boolean "participant_handled", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["intervention_id"], name: "index_live_chat_summoning_users_on_intervention_id"
    t.index ["user_id"], name: "index_live_chat_summoning_users_on_user_id"
  end

  create_table "messages", force: :cascade do |t|
    t.text "body", null: false
    t.string "status", default: "new", null: false
    t.datetime "schedule_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "phone_ciphertext"
    t.string "attachment_url"
    t.uuid "question_id"
    t.index ["question_id"], name: "index_messages_on_question_id"
  end

  create_table "navigator_invitations", force: :cascade do |t|
    t.text "email_ciphertext"
    t.string "email_bidx"
    t.uuid "intervention_id"
    t.datetime "accepted_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_bidx"], name: "index_navigator_invitations_on_email_bidx"
    t.index ["intervention_id"], name: "index_navigator_invitations_on_intervention_id"
  end

  create_table "notifications", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "notifiable_type", null: false
    t.uuid "notifiable_id", null: false
    t.boolean "is_read", default: false
    t.jsonb "data"
    t.uuid "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "event", default: 0, null: false
    t.index ["notifiable_type", "notifiable_id"], name: "index_notifications_on_notifiable"
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "organization_invitations", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "organization_id"
    t.string "invitation_token"
    t.datetime "accepted_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["invitation_token"], name: "index_organization_invitations_on_invitation_token"
    t.index ["organization_id"], name: "index_organization_invitations_on_organization_id"
    t.index ["user_id"], name: "index_organization_invitations_on_user_id"
  end

  create_table "organizations", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_organizations_on_name", unique: true
  end

  create_table "participant_uploads", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_session_id", null: false
    t.uuid "question_id", null: false
    t.text "original_filename_ciphertext", null: false
    t.text "description_ciphertext"
    t.string "content_type_detected", null: false
    t.bigint "byte_size", null: false
    t.string "scan_status", default: "pending", null: false
    t.integer "scan_attempts", default: 0, null: false
    t.string "moderation_status", default: "pending", null: false
    t.text "moderation_labels_ciphertext"
    t.string "moderation_model_version"
    t.string "moderation_skip_reason"
    t.datetime "moderated_at"
    t.datetime "deleted_at"
    t.string "deletion_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["question_id"], name: "index_participant_uploads_on_question_id"
    t.index ["scan_status"], name: "index_participant_uploads_on_scan_status"
    t.index ["user_session_id", "question_id"], name: "index_participant_uploads_on_user_session_id_and_question_id"
  end

  create_table "phones", force: :cascade do |t|
    t.uuid "user_id"
    t.string "iso", null: false
    t.string "prefix", null: false
    t.string "confirmation_code"
    t.boolean "confirmed", default: false, null: false
    t.datetime "confirmed_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "number_ciphertext"
    t.uuid "navigator_setup_id"
    t.string "communication_way"
    t.string "number_bidx"
    t.boolean "sms_eligible", default: false, null: false
    t.index ["number_bidx"], name: "index_phones_on_number_bidx"
    t.index ["user_id"], name: "index_phones_on_user_id"
  end

  create_table "predefined_participants_sms_campaigns", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "intervention_id", null: false
    t.uuid "author_id"
    t.uuid "parent_campaign_id"
    t.string "kind", null: false
    t.string "status", default: "scheduled", null: false
    t.text "body", null: false
    t.datetime "scheduled_at", null: false
    t.integer "days_after"
    t.datetime "sent_at"
    t.integer "recipients_count"
    t.integer "accepted_count", default: 0, null: false
    t.integer "failed_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_pp_sms_campaigns_on_author_id"
    t.index ["intervention_id", "created_at"], name: "index_pp_sms_campaigns_on_intervention_id_and_created_at"
    t.index ["intervention_id", "kind"], name: "index_pp_sms_campaigns_one_in_flight_per_kind", unique: true, where: "(((status)::text = ANY (ARRAY[('scheduled'::character varying)::text, ('sending'::character varying)::text])) AND ((kind)::text <> 'scheduled_reminder'::text))"
    t.index ["parent_campaign_id"], name: "index_pp_sms_campaigns_on_parent_campaign_id", unique: true, where: "(parent_campaign_id IS NOT NULL)"
    t.index ["status", "scheduled_at"], name: "index_pp_sms_campaigns_on_status_and_scheduled_at"
  end

  create_table "predefined_participants_sms_deliveries", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "campaign_id", null: false
    t.uuid "predefined_user_parameter_id", null: false
    t.bigint "message_id"
    t.text "body", null: false
    t.string "status", default: "pending", null: false
    t.string "error_code"
    t.datetime "sent_at"
    t.integer "resend_count", default: 0, null: false
    t.datetime "last_resent_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["campaign_id", "predefined_user_parameter_id"], name: "index_pp_sms_deliveries_on_campaign_id_and_participant_id", unique: true
    t.index ["message_id"], name: "index_pp_sms_deliveries_on_message_id"
    t.index ["predefined_user_parameter_id"], name: "index_pp_sms_deliveries_on_predefined_user_parameter_id"
  end

  create_table "predefined_user_parameters", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "slug", null: false
    t.uuid "user_id", null: false
    t.uuid "intervention_id", null: false
    t.uuid "health_clinic_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "auto_invitation", default: false, null: false
    t.datetime "sms_invitation_sent_at", precision: nil
    t.string "external_id"
    t.boolean "sms_notification", default: false
    t.boolean "email_notification", default: false
    t.datetime "email_invitation_sent_at", precision: nil
    t.datetime "first_opened_at"
    t.datetime "last_reminder_sent_at"
    t.datetime "last_resent_at"
    t.index ["health_clinic_id"], name: "index_predefined_user_parameters_on_health_clinic_id"
    t.index ["intervention_id"], name: "index_predefined_user_parameters_on_intervention_id"
    t.index ["slug"], name: "index_predefined_user_parameters_on_slug", unique: true
    t.index ["user_id"], name: "index_predefined_user_parameters_on_user_id"
  end

  create_table "question_groups", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "session_id", null: false
    t.string "title", null: false
    t.bigint "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "type"
    t.integer "questions_count", default: 0
    t.jsonb "sms_schedule"
    t.jsonb "formulas"
    t.index ["session_id", "title"], name: "index_question_groups_on_session_id_and_title", using: :gin
    t.index ["session_id"], name: "index_question_groups_on_session_id"
    t.index ["title"], name: "index_question_groups_on_title"
    t.index ["type"], name: "index_question_groups_on_type"
  end

  create_table "questions", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "type", null: false
    t.uuid "question_group_id", null: false
    t.jsonb "settings"
    t.integer "position", default: 0, null: false
    t.string "title", default: "", null: false
    t.string "subtitle"
    t.jsonb "narrator"
    t.string "video_url"
    t.jsonb "formulas"
    t.jsonb "body"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "original_text"
    t.jsonb "accepted_answers"
    t.jsonb "sms_reminders", default: {}
    t.index ["question_group_id"], name: "index_questions_on_question_group_id"
    t.index ["title"], name: "index_questions_on_title"
    t.index ["type", "question_group_id", "title"], name: "index_questions_on_type_and_question_group_id_and_title", using: :gin
    t.index ["type", "title"], name: "index_questions_on_type_and_title", using: :gin
    t.index ["type"], name: "index_questions_on_type"
  end

  create_table "report_template_section_variants", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "report_template_section_id", null: false
    t.boolean "preview", default: false, null: false
    t.string "formula_match"
    t.string "title"
    t.text "content"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "original_text"
    t.integer "position", default: 0, null: false
    t.index ["report_template_section_id", "preview"], name: "index_variants_on_preview_and_section_id"
    t.index ["report_template_section_id"], name: "index_variants_on_section_id"
  end

  create_table "report_template_sections", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "formula"
    t.uuid "report_template_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "position", default: 0, null: false
    t.index ["report_template_id"], name: "index_report_template_sections_on_report_template_id"
  end

  create_table "report_templates", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name", null: false
    t.string "report_for", default: "third_party", null: false
    t.uuid "session_id"
    t.text "summary"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "original_text"
    t.boolean "has_cover_letter", default: false, null: false
    t.string "cover_letter_logo_type", default: "report_logo", null: false
    t.string "cover_letter_description"
    t.string "cover_letter_sender"
    t.boolean "is_duplicated_from_other_session", default: false, null: false
    t.boolean "duplicated_from_other_session_warning_dismissed", default: false, null: false
    t.index ["report_for"], name: "index_report_templates_on_report_for"
    t.index ["session_id", "name"], name: "index_report_templates_on_session_id_and_name", unique: true
    t.index ["session_id"], name: "index_report_templates_on_session_id"
  end

  create_table "reporting_dashboards", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "organization_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id"], name: "index_reporting_dashboards_on_organization_id"
  end

  create_table "sessions", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "intervention_id", null: false
    t.jsonb "settings"
    t.integer "position", default: 0, null: false
    t.string "name", null: false
    t.string "schedule", default: "after_fill"
    t.integer "schedule_payload"
    t.date "schedule_at"
    t.jsonb "formulas"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "report_templates_count", default: 0
    t.integer "sms_plans_count", default: 0, null: false
    t.integer "last_report_template_number", default: 0
    t.string "variable"
    t.string "days_after_date_variable_name"
    t.bigint "google_tts_voice_id"
    t.string "type", default: "Session::Classic", null: false
    t.jsonb "original_text"
    t.bigint "cat_mh_language_id"
    t.bigint "cat_mh_time_frame_id"
    t.bigint "cat_mh_population_id"
    t.integer "estimated_time"
    t.integer "current_narrator", default: 0
    t.boolean "multiple_fill", default: false, null: false
    t.boolean "autofinish_enabled", default: false, null: false
    t.integer "autofinish_delay", default: 1440, null: false
    t.boolean "autoclose_enabled", default: false
    t.datetime "autoclose_at", precision: nil
    t.text "welcome_message"
    t.text "default_response"
    t.bigint "google_language_id"
    t.text "completion_message"
    t.boolean "formula_update_in_progress", default: false, null: false
    t.integer "generated_report_count", default: 0, null: false
    t.index ["cat_mh_language_id"], name: "index_sessions_on_cat_mh_language_id"
    t.index ["cat_mh_population_id"], name: "index_sessions_on_cat_mh_population_id"
    t.index ["cat_mh_time_frame_id"], name: "index_sessions_on_cat_mh_time_frame_id"
    t.index ["google_language_id"], name: "index_sessions_on_google_language_id"
    t.index ["google_tts_voice_id"], name: "index_sessions_on_google_tts_voice_id"
    t.index ["intervention_id", "name"], name: "index_sessions_on_intervention_id_and_name", using: :gin
    t.index ["intervention_id"], name: "index_sessions_on_intervention_id"
    t.index ["name"], name: "index_sessions_on_name"
    t.index ["schedule"], name: "index_sessions_on_schedule"
    t.index ["schedule_at"], name: "index_sessions_on_schedule_at"
  end

  create_table "short_links", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "linkable_type", null: false
    t.uuid "linkable_id", null: false
    t.uuid "health_clinic_id"
    t.string "name", null: false
    t.index ["health_clinic_id"], name: "index_short_links_on_health_clinic_id"
    t.index ["linkable_type", "linkable_id"], name: "index_short_links_on_linkable"
    t.index ["name"], name: "index_short_links_on_name", unique: true
  end

  create_table "sms_campaign_events", force: :cascade do |t|
    t.jsonb "event_data", default: {}, null: false
    t.string "event_type", null: false
    t.uuid "user_session_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_session_id"], name: "index_sms_campaign_events_on_user_session_id"
  end

  create_table "sms_codes", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "session_id", null: false
    t.uuid "health_clinic_id"
    t.boolean "active", default: true
    t.string "sms_code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["health_clinic_id"], name: "index_sms_codes_on_health_clinic_id"
    t.index ["session_id"], name: "index_sms_codes_on_session_id"
    t.index ["sms_code"], name: "unique_active_sms_codes", unique: true, where: "(active IS TRUE)"
  end

  create_table "sms_inbound_receipts", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "message_sid", null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["created_at"], name: "index_sms_inbound_receipts_on_created_at"
    t.index ["message_sid"], name: "index_sms_inbound_receipts_on_message_sid", unique: true
  end

  create_table "sms_links", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "url", null: false
    t.string "link_type", default: "website", null: false
    t.uuid "session_id"
    t.uuid "sms_plan_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "variable", null: false
    t.uuid "variant_id"
    t.uuid "campaign_id"
    t.index ["campaign_id", "variable"], name: "index_sms_links_on_campaign_id_and_variable", unique: true, where: "(campaign_id IS NOT NULL)"
    t.index ["session_id"], name: "index_sms_links_on_session_id"
    t.index ["sms_plan_id", "variable"], name: "index_sms_links_on_sms_plan_id_and_variable", unique: true, where: "(variant_id IS NULL)"
    t.index ["sms_plan_id"], name: "index_sms_links_on_sms_plan_id"
    t.index ["variant_id", "variable"], name: "index_sms_links_on_variant_id_and_variable", unique: true, where: "(variant_id IS NOT NULL)"
    t.index ["variant_id"], name: "index_sms_links_on_variant_id"
    t.check_constraint "num_nonnulls(campaign_id, sms_plan_id) = 1", name: "sms_links_belong_to_plan_or_campaign"
  end

  create_table "sms_links_users", force: :cascade do |t|
    t.string "slug", null: false
    t.uuid "user_id", null: false
    t.uuid "sms_link_id", null: false
    t.string "entered_timestamps", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_sms_links_users_on_slug", unique: true
    t.index ["sms_link_id", "user_id"], name: "index_sms_links_users_on_sms_link_id_and_user_id", unique: true
    t.index ["sms_link_id"], name: "index_sms_links_users_on_sms_link_id"
    t.index ["user_id"], name: "index_sms_links_users_on_user_id"
  end

  create_table "sms_opt_outs", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.datetime "opted_out_at", null: false
    t.index ["user_id"], name: "index_sms_opt_outs_on_user_id", unique: true
  end

  create_table "sms_plan_variants", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "sms_plan_id"
    t.string "formula_match"
    t.text "content"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "original_text"
    t.integer "position", default: 0, null: false
    t.index ["sms_plan_id"], name: "index_sms_plan_variants_on_sms_plan_id"
  end

  create_table "sms_plans", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "session_id"
    t.string "name", null: false
    t.string "schedule", null: false
    t.integer "schedule_payload", default: 0
    t.string "frequency", default: "once", null: false
    t.datetime "end_at", precision: nil
    t.string "formula"
    t.text "no_formula_text"
    t.boolean "is_used_formula", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "original_text"
    t.string "type", default: "SmsPlan::Normal", null: false
    t.boolean "include_first_name"
    t.boolean "include_last_name"
    t.boolean "include_phone_number"
    t.boolean "include_email"
    t.string "schedule_variable"
    t.string "sms_send_time_type", default: "preferred_by_participant", null: false
    t.jsonb "sms_send_time_details", default: {}
    t.index ["session_id"], name: "index_sms_plans_on_session_id"
  end

  create_table "stars", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "intervention_id", null: false
    t.index ["intervention_id"], name: "index_stars_on_intervention_id"
    t.index ["user_id", "intervention_id"], name: "index_stars_on_user_id_and_intervention_id", unique: true
    t.index ["user_id"], name: "index_stars_on_user_id"
  end

  create_table "tag_interventions", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "tag_id", null: false
    t.uuid "intervention_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["intervention_id"], name: "index_tag_interventions_on_intervention_id"
    t.index ["tag_id", "intervention_id"], name: "index_tag_interventions_on_tag_id_and_intervention_id", unique: true
    t.index ["tag_id"], name: "index_tag_interventions_on_tag_id"
  end

  create_table "tags", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "team_invitations", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "team_id"
    t.string "invitation_token"
    t.datetime "accepted_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["accepted_at"], name: "index_team_invitations_on_accepted_at"
    t.index ["invitation_token"], name: "index_team_invitations_on_invitation_token", unique: true
    t.index ["user_id", "team_id"], name: "unique_not_accepted_team_invitation", unique: true, where: "(accepted_at IS NULL)"
  end

  create_table "teams", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "team_admin_id"
    t.index ["name"], name: "index_teams_on_name", unique: true
    t.index ["team_admin_id"], name: "index_teams_on_team_admin_id"
  end

  create_table "tests", force: :cascade do |t|
    t.uuid "session_id"
    t.bigint "cat_mh_test_type_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cat_mh_test_type_id"], name: "index_tests_on_cat_mh_test_type_id"
    t.index ["session_id"], name: "index_tests_on_session_id"
  end

  create_table "time_ranges", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.integer "from", null: false
    t.integer "to", null: false
    t.integer "position", default: 0, null: false
    t.string "label", null: false
    t.boolean "default", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "user_health_clinics", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "health_clinic_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["health_clinic_id"], name: "index_user_health_clinics_on_health_clinic_id"
    t.index ["user_id"], name: "index_user_health_clinics_on_user_id"
  end

  create_table "user_interventions", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.uuid "intervention_id"
    t.uuid "health_clinic_id"
    t.integer "completed_sessions", default: 0, null: false
    t.string "status", default: "ready_to_start"
    t.datetime "finished_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["health_clinic_id"], name: "index_user_interventions_on_health_clinic_id"
    t.index ["intervention_id", "user_id"], name: "index_user_interventions_on_intervention_id_and_user_id", unique: true, where: "(created_at > '2023-10-25 05:30:04'::timestamp without time zone)"
    t.index ["intervention_id"], name: "index_user_interventions_on_intervention_id"
    t.index ["user_id"], name: "index_user_interventions_on_user_id"
  end

  create_table "user_log_requests", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.string "controller"
    t.string "action"
    t.jsonb "query_string"
    t.jsonb "params"
    t.string "user_agent"
    t.inet "remote_ip"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "user_sessions", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id", null: false
    t.uuid "session_id", null: false
    t.datetime "finished_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "last_answer_at", precision: nil
    t.string "timeout_job_id"
    t.uuid "name_audio_id"
    t.uuid "health_clinic_id"
    t.string "type", default: "UserSession::Classic", null: false
    t.integer "cat_interview_id"
    t.string "identifier"
    t.string "signature"
    t.string "jsession_id"
    t.string "awselb"
    t.uuid "user_intervention_id", null: false
    t.datetime "scheduled_at", precision: nil
    t.boolean "quick_exit", default: false
    t.integer "number_of_attempts", default: 1
    t.boolean "started", default: false, null: false
    t.boolean "multiple_fill", default: false, null: false
    t.uuid "current_question_id"
    t.integer "number_of_repetitions", default: 0, null: false
    t.datetime "max_repetitions_reached_at"
    t.string "sms_phone_prefix"
    t.text "sms_phone_number_ciphertext"
    t.string "sms_phone_number_bidx"
    t.uuid "fulfilled_by_id"
    t.string "finish_reason"
    t.index ["current_question_id"], name: "index_user_sessions_on_current_question_id"
    t.index ["fulfilled_by_id"], name: "index_user_sessions_on_fulfilled_by_id"
    t.index ["health_clinic_id"], name: "index_user_sessions_on_health_clinic_id"
    t.index ["name_audio_id"], name: "index_user_sessions_on_name_audio_id"
    t.index ["session_id"], name: "index_user_sessions_on_session_id"
    t.index ["sms_phone_number_bidx"], name: "index_user_sessions_on_sms_phone_number_bidx"
    t.index ["user_id", "session_id", "health_clinic_id"], name: "index_user_session_on_u_id_and_s_id_and_hc_id", unique: true
    t.index ["user_id", "session_id"], name: "index_user_sessions_on_user_id_and_session_id", unique: true, where: "((created_at > '2023-10-25 05:30:04'::timestamp without time zone) AND (multiple_fill IS FALSE))"
    t.index ["user_id"], name: "index_user_sessions_on_user_id"
    t.index ["user_intervention_id"], name: "index_user_sessions_on_user_intervention_id"
  end

  create_table "user_verification_codes", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.uuid "user_id"
    t.string "code", null: false
    t.boolean "confirmed", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_user_verification_codes_on_user_id"
  end

  create_table "users", id: :uuid, default: -> { "uuid_generate_v4()" }, force: :cascade do |t|
    t.string "provider", default: "email", null: false
    t.string "time_zone"
    t.string "roles", default: [], array: true
    t.jsonb "tokens"
    t.boolean "active", default: true, null: false
    t.string "confirmation_token"
    t.datetime "confirmed_at", precision: nil
    t.datetime "confirmation_sent_at", precision: nil
    t.string "unconfirmed_email"
    t.string "invitation_token"
    t.datetime "invitation_created_at", precision: nil
    t.datetime "invitation_sent_at", precision: nil
    t.datetime "invitation_accepted_at", precision: nil
    t.integer "invitation_limit"
    t.string "invited_by_type"
    t.bigint "invited_by_id"
    t.integer "invitations_count", default: 0
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at", precision: nil
    t.boolean "allow_password_change", default: false, null: false
    t.datetime "remember_created_at", precision: nil
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at", precision: nil
    t.datetime "last_sign_in_at", precision: nil
    t.inet "current_sign_in_ip"
    t.inet "last_sign_in_ip"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "sms_notification", default: true, null: false
    t.uuid "team_id"
    t.uuid "preview_session_id"
    t.boolean "email_notification", default: true, null: false
    t.boolean "feedback_completed", default: false, null: false
    t.string "description", default: ""
    t.uuid "organizable_id"
    t.text "email_ciphertext"
    t.text "first_name_ciphertext"
    t.text "last_name_ciphertext"
    t.text "uid_ciphertext"
    t.string "email_bidx"
    t.string "uid_bidx"
    t.string "organizable_type"
    t.boolean "terms", default: false, null: false
    t.datetime "terms_confirmed_at", precision: nil
    t.boolean "quick_exit_enabled", default: false, null: false
    t.boolean "online", default: false, null: false
    t.uuid "hfhs_patient_detail_id"
    t.string "language_code", default: "en"
    t.boolean "email_autogenerated", default: false
    t.boolean "pending_sms_answer", default: false
    t.boolean "test_run", default: false, null: false
    t.datetime "purge_scheduled_at"
    t.uuid "test_run_intervention_id"
    t.uuid "test_run_marked_by_id"
    t.index ["confirmation_token"], name: "index_users_on_confirmation_token", unique: true
    t.index ["email_bidx"], name: "index_users_on_email_bidx", unique: true
    t.index ["hfhs_patient_detail_id"], name: "index_users_on_hfhs_patient_detail_id"
    t.index ["invitation_token"], name: "index_users_on_invitation_token", unique: true
    t.index ["invitations_count"], name: "index_users_on_invitations_count"
    t.index ["invited_by_type", "invited_by_id"], name: "index_users_on_invited_by_type_and_invited_by_id"
    t.index ["organizable_id", "organizable_type"], name: "index_users_on_organizable_id_and_organizable_type"
    t.index ["organizable_id"], name: "index_users_on_organizable_id"
    t.index ["preview_session_id"], name: "index_users_on_preview_session_id"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["roles"], name: "index_users_on_roles", using: :gin
    t.index ["team_id"], name: "index_users_on_team_id"
    t.index ["test_run"], name: "index_users_on_test_run", where: "(test_run = true)"
    t.index ["uid_bidx"], name: "index_users_on_uid_bidx", unique: true
  end

  create_table "versions", force: :cascade do |t|
    t.string "item_type", null: false
    t.bigint "item_id", null: false
    t.string "event", null: false
    t.string "whodunnit"
    t.text "object"
    t.datetime "created_at", precision: nil
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "alert_phones", "phones"
  add_foreign_key "alert_phones", "sms_plans"
  add_foreign_key "answers", "questions"
  add_foreign_key "answers", "user_sessions"
  add_foreign_key "bulk_import_payloads", "interventions", on_delete: :cascade
  add_foreign_key "bulk_import_payloads", "users", column: "researcher_id", on_delete: :cascade
  add_foreign_key "cat_mh_google_tts_voices", "cat_mh_languages"
  add_foreign_key "cat_mh_google_tts_voices", "google_tts_voices"
  add_foreign_key "cat_mh_test_type_languages", "cat_mh_languages"
  add_foreign_key "cat_mh_test_type_languages", "cat_mh_test_types"
  add_foreign_key "cat_mh_test_type_time_frames", "cat_mh_test_types"
  add_foreign_key "cat_mh_test_type_time_frames", "cat_mh_time_frames"
  add_foreign_key "chart_statistics", "user_sessions"
  add_foreign_key "collaborators", "interventions"
  add_foreign_key "collaborators", "users"
  add_foreign_key "consumption_results", "days"
  add_foreign_key "days", "question_groups"
  add_foreign_key "days", "user_sessions"
  add_foreign_key "downloaded_reports", "generated_reports"
  add_foreign_key "downloaded_reports", "users"
  add_foreign_key "events", "days"
  add_foreign_key "folder_interventions", "folders", on_delete: :cascade
  add_foreign_key "folder_interventions", "interventions", on_delete: :cascade
  add_foreign_key "folder_interventions", "users", on_delete: :cascade
  add_foreign_key "folders", "folders", column: "parent_id", on_delete: :cascade
  add_foreign_key "folders", "organizations", on_delete: :cascade
  add_foreign_key "folders", "users", on_delete: :cascade
  add_foreign_key "google_languages", "google_tts_languages"
  add_foreign_key "hfhs_patient_details", "users", column: "drafted_by_id", on_delete: :nullify
  add_foreign_key "intervention_accesses", "interventions"
  add_foreign_key "interventions", "google_languages"
  add_foreign_key "interventions", "organizations"
  add_foreign_key "interventions", "users"
  add_foreign_key "interventions", "users", column: "current_editor_id"
  add_foreign_key "invitations", "health_clinics"
  add_foreign_key "live_chat_conversations", "interventions"
  add_foreign_key "live_chat_interlocutors", "live_chat_conversations", column: "conversation_id"
  add_foreign_key "live_chat_interlocutors", "users"
  add_foreign_key "live_chat_links", "live_chat_navigator_setups", column: "navigator_setup_id"
  add_foreign_key "live_chat_messages", "live_chat_conversations", column: "conversation_id"
  add_foreign_key "live_chat_messages", "live_chat_interlocutors"
  add_foreign_key "live_chat_navigator_setups", "interventions"
  add_foreign_key "live_chat_summoning_users", "interventions"
  add_foreign_key "live_chat_summoning_users", "users"
  add_foreign_key "messages", "questions"
  add_foreign_key "participant_uploads", "questions"
  add_foreign_key "participant_uploads", "user_sessions"
  add_foreign_key "phones", "live_chat_navigator_setups", column: "navigator_setup_id"
  add_foreign_key "predefined_participants_sms_campaigns", "interventions"
  add_foreign_key "predefined_participants_sms_campaigns", "predefined_participants_sms_campaigns", column: "parent_campaign_id"
  add_foreign_key "predefined_participants_sms_campaigns", "users", column: "author_id", on_delete: :nullify
  add_foreign_key "predefined_participants_sms_deliveries", "messages", on_delete: :nullify
  add_foreign_key "predefined_participants_sms_deliveries", "predefined_participants_sms_campaigns", column: "campaign_id"
  add_foreign_key "predefined_participants_sms_deliveries", "predefined_user_parameters"
  add_foreign_key "predefined_user_parameters", "health_clinics"
  add_foreign_key "predefined_user_parameters", "interventions"
  add_foreign_key "predefined_user_parameters", "users"
  add_foreign_key "question_groups", "sessions"
  add_foreign_key "questions", "question_groups"
  add_foreign_key "sessions", "cat_mh_languages"
  add_foreign_key "sessions", "cat_mh_populations"
  add_foreign_key "sessions", "cat_mh_time_frames"
  add_foreign_key "sessions", "google_languages"
  add_foreign_key "sessions", "google_tts_voices"
  add_foreign_key "sessions", "interventions"
  add_foreign_key "sms_campaign_events", "user_sessions"
  add_foreign_key "sms_codes", "health_clinics"
  add_foreign_key "sms_codes", "sessions"
  add_foreign_key "sms_links", "predefined_participants_sms_campaigns", column: "campaign_id"
  add_foreign_key "sms_links", "sessions"
  add_foreign_key "sms_links", "sms_plan_variants", column: "variant_id"
  add_foreign_key "sms_links", "sms_plans"
  add_foreign_key "sms_links_users", "sms_links"
  add_foreign_key "sms_links_users", "users"
  add_foreign_key "sms_opt_outs", "users", on_delete: :cascade
  add_foreign_key "stars", "interventions"
  add_foreign_key "stars", "users"
  add_foreign_key "tag_interventions", "interventions"
  add_foreign_key "tag_interventions", "tags"
  add_foreign_key "user_log_requests", "users"
  add_foreign_key "user_sessions", "audios", column: "name_audio_id"
  add_foreign_key "user_sessions", "health_clinics"
  add_foreign_key "user_sessions", "sessions"
  add_foreign_key "user_sessions", "user_interventions"
  add_foreign_key "user_sessions", "users"
  add_foreign_key "user_sessions", "users", column: "fulfilled_by_id"
  add_foreign_key "users", "hfhs_patient_details"
end
