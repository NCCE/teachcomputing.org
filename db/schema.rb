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

ActiveRecord::Schema[8.1].define(version: 2026_12_09_120000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pgcrypto"

  # Custom types defined in this database.
  # Note that some types may not work with other database engines. Be careful if changing database.
  create_enum "anonymisation_reason", ["retention_cleanse", "admin_deleted"]

  create_table "achievement_transitions", force: :cascade do |t|
    t.uuid "achievement_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.json "metadata", default: {}
    t.boolean "most_recent", null: false
    t.integer "sort_key", null: false
    t.string "to_state", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["achievement_id", "most_recent"], name: "index_achievement_transitions_parent_most_recent", unique: true, where: "most_recent"
    t.index ["achievement_id", "sort_key"], name: "index_achievement_transitions_parent_sort", unique: true
  end

  create_table "achievements", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "activity_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.jsonb "evidence", default: [], null: false
    t.integer "progress", default: 0, null: false
    t.text "self_verification_info"
    t.string "submission_option"
    t.datetime "updated_at", precision: nil, null: false
    t.uuid "user_id", null: false
    t.index ["activity_id", "user_id"], name: "index_achievements_on_activity_id_and_user_id", unique: true
  end

  create_table "achiever_sync_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "state", null: false
    t.datetime "updated_at", null: false
    t.uuid "user_programme_enrolment_id", null: false
    t.index ["user_programme_enrolment_id"], name: "index_achiever_sync_records_on_user_programme_enrolment_id"
  end

  create_table "active_storage_attachments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.string "name", null: false
    t.uuid "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", precision: nil, null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "activities", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.boolean "always_on", default: false
    t.string "booking_programme_slug"
    t.string "category"
    t.boolean "coming_soon", default: false
    t.string "course_video_url"
    t.datetime "created_at", precision: nil, null: false
    t.float "credit"
    t.text "description"
    t.string "future_learn_course_uuid"
    t.string "provider"
    t.jsonb "public_copy"
    t.boolean "remote_delivered_cpd", default: false
    t.uuid "replaced_by_id"
    t.boolean "retired", default: false
    t.boolean "self_certifiable", default: false
    t.text "self_verification_info"
    t.string "slug"
    t.string "stem_activity_code"
    t.string "stem_course_template_no"
    t.string "title"
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "uploadable", default: false
    t.index ["category"], name: "index_activities_on_category"
    t.index ["future_learn_course_uuid"], name: "index_activities_on_future_learn_course_uuid", unique: true
    t.index ["replaced_by_id"], name: "index_activities_on_replaced_by_id"
    t.index ["self_certifiable"], name: "index_activities_on_self_certifiable"
    t.index ["stem_course_template_no"], name: "index_activities_on_stem_course_template_no", unique: true
  end

  create_table "aggregate_downloads", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "count"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "uri"
    t.index ["uri"], name: "index_aggregate_downloads_on_uri"
  end

  create_table "assessment_attempt_transitions", force: :cascade do |t|
    t.uuid "assessment_attempt_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.json "metadata", default: {}
    t.boolean "most_recent", null: false
    t.integer "sort_key", null: false
    t.string "to_state", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["assessment_attempt_id", "most_recent"], name: "index_assessment_attempt_transitions_parent_most_recent", unique: true, where: "most_recent"
    t.index ["assessment_attempt_id", "sort_key"], name: "index_assessment_attempt_transitions_parent_sort", unique: true
  end

  create_table "assessment_attempts", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.boolean "accepted_conditions"
    t.uuid "assessment_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.uuid "user_id", null: false
    t.index ["assessment_id"], name: "index_assessment_attempts_on_assessment_id"
    t.index ["user_id"], name: "index_assessment_attempts_on_user_id"
  end

  create_table "assessments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "activity_id"
    t.string "class_marker_test_id"
    t.datetime "created_at", precision: nil, null: false
    t.string "link"
    t.uuid "programme_id", null: false
    t.float "required_pass_percentage", default: 65.0, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["activity_id"], name: "index_assessments_on_activity_id"
    t.index ["programme_id"], name: "index_assessments_on_programme_id"
  end

  create_table "audits", force: :cascade do |t|
    t.string "action"
    t.uuid "affected_user_id"
    t.uuid "associated_id"
    t.string "associated_type"
    t.uuid "auditable_id"
    t.string "auditable_type"
    t.jsonb "audited_changes"
    t.uuid "authoriser_id"
    t.string "comment"
    t.datetime "created_at", precision: nil
    t.string "remote_address"
    t.string "request_uuid"
    t.uuid "ticket_id"
    t.uuid "user_id"
    t.string "user_type"
    t.string "username"
    t.integer "version", default: 0
    t.index ["associated_type", "associated_id"], name: "associated_index"
    t.index ["auditable_type", "auditable_id", "version"], name: "auditable_index"
    t.index ["authoriser_id"], name: "index_audits_on_authoriser_id"
    t.index ["created_at"], name: "index_audits_on_created_at"
    t.index ["user_id", "user_type"], name: "user_index"
  end

  create_table "authorisers", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "first_name"
    t.string "last_name"
    t.string "organisation"
    t.datetime "updated_at", null: false
  end

  create_table "badges", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "academic_year", null: false
    t.date "activation_date"
    t.boolean "active", default: false
    t.datetime "created_at", null: false
    t.uuid "credly_badge_template_id", null: false
    t.uuid "programme_id", null: false
    t.integer "trigger_type", default: 0
    t.datetime "updated_at", null: false
    t.index ["programme_id"], name: "index_badges_on_programme_id"
  end

  create_table "downloads", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "aggregate_download_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "user_id"
    t.index ["aggregate_download_id"], name: "index_downloads_on_aggregate_download_id"
    t.index ["user_id"], name: "index_downloads_on_user_id"
  end

  create_table "enrichment_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "body"
    t.datetime "created_at", null: false
    t.uuid "enrichment_grouping_id"
    t.boolean "i_belong"
    t.string "image_url"
    t.integer "order"
    t.boolean "published"
    t.string "title"
    t.string "title_url"
    t.datetime "updated_at", null: false
    t.index ["enrichment_grouping_id"], name: "index_enrichment_entries_on_enrichment_grouping_id"
  end

  create_table "enrichment_groupings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.boolean "coming_soon", default: false, null: false
    t.datetime "created_at", null: false
    t.uuid "programme_id"
    t.boolean "published"
    t.datetime "term_end", precision: nil
    t.datetime "term_start", precision: nil
    t.string "title"
    t.string "type"
    t.datetime "updated_at", null: false
    t.index ["programme_id"], name: "index_enrichment_groupings_on_programme_id"
  end

  create_table "feedback_comments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "area"
    t.text "comment"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "user_id", null: false
    t.index ["user_id"], name: "index_feedback_comments_on_user_id"
  end

  create_table "hub_regions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.integer "order", null: false
    t.datetime "updated_at", null: false
    t.index ["order"], name: "index_hub_regions_on_order", unique: true
  end

  create_table "hubs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "address"
    t.datetime "created_at", null: false
    t.string "email"
    t.string "facebook"
    t.uuid "hub_region_id", null: false
    t.string "instagram"
    t.float "latitude"
    t.string "linkedin"
    t.float "longitude"
    t.string "name", null: false
    t.string "phone"
    t.string "postcode"
    t.boolean "satellite", default: false
    t.string "satellite_info"
    t.uuid "subdeliverer_id", null: false
    t.string "twitter"
    t.datetime "updated_at", null: false
    t.string "website"
    t.index ["hub_region_id"], name: "index_hubs_on_hub_region_id"
    t.index ["latitude", "longitude"], name: "index_hubs_on_latitude_and_longitude"
  end

  create_table "pathway_activities", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "activity_id", null: false
    t.datetime "created_at", null: false
    t.uuid "pathway_id", null: false
    t.boolean "supplementary", default: false
    t.datetime "updated_at", null: false
    t.index ["activity_id"], name: "index_pathway_activities_on_activity_id"
    t.index ["pathway_id"], name: "index_pathway_activities_on_pathway_id"
  end

  create_table "pathways", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.boolean "legacy", default: false, null: false
    t.integer "order"
    t.string "pdf_link"
    t.uuid "programme_id", null: false
    t.int4range "range", null: false
    t.string "slug", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.jsonb "web_copy"
    t.index ["programme_id"], name: "index_pathways_on_programme_id"
    t.index ["slug"], name: "index_pathways_on_slug", unique: true
  end

  create_table "programme_activities", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.uuid "activity_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.boolean "legacy", default: false, null: false
    t.integer "order"
    t.uuid "programme_activity_grouping_id"
    t.uuid "programme_id", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["activity_id"], name: "index_programme_activities_on_activity_id"
    t.index ["programme_id"], name: "index_programme_activities_on_programme_id"
  end

  create_table "programme_activity_groupings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "cms_slug"
    t.boolean "community", default: false
    t.datetime "created_at", precision: nil, null: false
    t.jsonb "metadata"
    t.boolean "multi_stage_group", default: false, null: false
    t.jsonb "objectives"
    t.uuid "programme_id", null: false
    t.string "progress_bar_title"
    t.integer "required_for_completion"
    t.integer "sort_key"
    t.string "title"
    t.string "type"
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "web_copy"
    t.index ["cms_slug"], name: "index_programme_activity_groupings_on_cms_slug", unique: true
    t.index ["programme_id"], name: "index_programme_activity_groupings_on_programme_id"
  end

  create_table "programme_complete_counters", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "counter"
    t.datetime "created_at", precision: nil, null: false
    t.uuid "programme_id", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["programme_id"], name: "index_programme_complete_counters_on_programme_id"
  end

  create_table "programmes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.string "dashboard_name"
    t.text "description"
    t.boolean "enrollable", default: false
    t.string "slug"
    t.string "title"
    t.string "type"
    t.datetime "updated_at", precision: nil, null: false
    t.index ["slug"], name: "index_programmes_on_slug", unique: true
  end

  create_table "questionnaire_response_transitions", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.json "metadata", default: {}
    t.boolean "most_recent", null: false
    t.uuid "questionnaire_response_id", null: false
    t.integer "sort_key", null: false
    t.string "to_state", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["questionnaire_response_id", "most_recent"], name: "index_questionnaire_response_transitions_parent_most_recent", unique: true, where: "most_recent"
    t.index ["questionnaire_response_id", "sort_key"], name: "index_questionnaire_response_transitions_parent_sort", unique: true
  end

  create_table "questionnaire_responses", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.json "answers", default: {}
    t.datetime "created_at", precision: nil, null: false
    t.integer "current_question", default: 1
    t.uuid "questionnaire_id", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.uuid "user_id", null: false
    t.index ["questionnaire_id"], name: "index_questionnaire_responses_on_questionnaire_id"
    t.index ["user_id", "questionnaire_id"], name: "index_one_questionnaire_per_user", unique: true
    t.index ["user_id"], name: "index_questionnaire_responses_on_user_id"
  end

  create_table "questionnaires", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.text "description"
    t.uuid "programme_id", null: false
    t.string "slug"
    t.string "title"
    t.datetime "updated_at", precision: nil, null: false
    t.index ["programme_id"], name: "index_questionnaires_on_programme_id"
    t.index ["slug"], name: "index_questionnaires_on_slug", unique: true
  end

  create_table "resource_users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "counter", default: 0
    t.datetime "created_at", precision: nil, null: false
    t.integer "resource_year", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.uuid "user_id", null: false
    t.index ["user_id", "resource_year"], name: "resource_year_user", unique: true
    t.index ["user_id"], name: "index_resource_users_on_user_id"
  end

  create_table "searchable_pages", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "excerpt", null: false
    t.jsonb "metadata", default: {}
    t.datetime "published_at", precision: nil
    t.string "title", null: false
    t.string "type"
    t.datetime "updated_at", null: false
  end

  create_table "sent_emails", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.datetime "last_sent_at"
    t.string "mailer_type", null: false
    t.integer "send_count", default: 0, null: false
    t.string "subject", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.uuid "user_id", null: false
    t.index ["user_id", "mailer_type"], name: "index_one_mailer_type_per_user", unique: true
    t.index ["user_id"], name: "index_sent_emails_on_user_id"
  end

  create_table "user_programme_enrolment_transitions", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.json "metadata", default: {}
    t.boolean "most_recent", null: false
    t.integer "sort_key", null: false
    t.string "to_state", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.uuid "user_programme_enrolment_id", null: false
    t.index ["user_programme_enrolment_id", "most_recent"], name: "index_user_programme_enrolment_transitions_parent_most_recent", unique: true, where: "most_recent"
    t.index ["user_programme_enrolment_id", "sort_key"], name: "index_user_programme_enrolment_transitions_parent_sort", unique: true
  end

  create_table "user_programme_enrolments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.boolean "auto_enrolled", default: false
    t.jsonb "complete_certificate_metadata", default: {}
    t.uuid "completed_pathway_id"
    t.datetime "created_at", precision: nil, null: false
    t.boolean "flagged", default: false
    t.jsonb "message_flags"
    t.uuid "pathway_id"
    t.uuid "programme_id", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.uuid "user_id", null: false
    t.index ["pathway_id"], name: "index_user_programme_enrolments_on_pathway_id"
    t.index ["programme_id", "user_id"], name: "unique_programme_per_user", unique: true
    t.index ["programme_id"], name: "index_user_programme_enrolments_on_programme_id"
    t.index ["user_id"], name: "index_user_programme_enrolments_on_user_id"
  end

  create_table "user_report_entries", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.boolean "completed_certificate", default: false, null: false
    t.boolean "completed_cpd_component", default: false, null: false
    t.boolean "completed_first_community_component", default: false, null: false
    t.boolean "completed_second_community_component", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "enrolled_at", precision: nil
    t.datetime "last_active_at", precision: nil
    t.boolean "pending_certificate", default: false, null: false
    t.string "programme_slug", null: false
    t.datetime "updated_at", null: false
    t.string "user_email", null: false
    t.boolean "user_enrolled", default: false, null: false
    t.string "user_stem_user_id"
  end

  create_table "users", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "auth0_id"
    t.datetime "created_at", precision: nil, null: false
    t.string "email"
    t.string "encrypted_stem_credentials_access_token"
    t.string "encrypted_stem_credentials_access_token_iv"
    t.string "encrypted_stem_credentials_refresh_token"
    t.string "encrypted_stem_credentials_refresh_token_iv"
    t.string "first_name"
    t.boolean "forgotten", default: false
    t.text "future_learn_organisation_memberships", default: [], array: true
    t.string "last_name"
    t.datetime "last_sign_in_at", precision: nil
    t.string "school_name"
    t.uuid "stem_achiever_contact_no", null: false
    t.string "stem_achiever_organisation_no"
    t.datetime "stem_credentials_expires_at", precision: nil
    t.string "stem_user_id"
    t.string "teacher_reference_number"
    t.datetime "updated_at", precision: nil, null: false
    t.datetime "anonymised_at"
    t.enum "anonymised_reason", enum_type: "anonymisation_reason"
    t.index ["stem_achiever_contact_no"], name: "index_users_on_stem_achiever_contact_no", unique: true
    t.index ["stem_user_id"], name: "index_users_on_stem_user_id", unique: true
    t.index ["teacher_reference_number"], name: "index_users_on_teacher_reference_number", unique: true
    t.check_constraint "(anonymised_reason IS NULL) = (anonymised_at IS NULL)", name: "users_anonymised_reason_and_anonymised_at_set_together"
  end

  add_foreign_key "achievement_transitions", "achievements", on_delete: :cascade
  add_foreign_key "achiever_sync_records", "user_programme_enrolments"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "activities", "activities", column: "replaced_by_id"
  add_foreign_key "assessment_attempt_transitions", "assessment_attempts"
  add_foreign_key "badges", "programmes"
  add_foreign_key "downloads", "aggregate_downloads"
  add_foreign_key "enrichment_entries", "enrichment_groupings"
  add_foreign_key "enrichment_groupings", "programmes"
  add_foreign_key "feedback_comments", "users"
  add_foreign_key "hubs", "hub_regions"
  add_foreign_key "pathway_activities", "activities"
  add_foreign_key "pathway_activities", "pathways"
  add_foreign_key "questionnaire_response_transitions", "questionnaire_responses"
  add_foreign_key "user_programme_enrolment_transitions", "user_programme_enrolments"
  add_foreign_key "user_programme_enrolments", "pathways"
end
