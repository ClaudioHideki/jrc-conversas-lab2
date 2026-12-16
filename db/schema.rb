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

ActiveRecord::Schema[7.1].define(version: 2026_12_16_121000) do
  # These extensions should be enabled to support this database
  enable_extension "pg_stat_statements"
  enable_extension "pg_trgm"
  enable_extension "pgcrypto"
  enable_extension "plpgsql"
  enable_extension "vector"

  create_table "access_tokens", force: :cascade do |t|
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "token"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["owner_type", "owner_id"], name: "index_access_tokens_on_owner_type_and_owner_id"
    t.index ["token"], name: "index_access_tokens_on_token", unique: true
  end

  create_table "account_saml_settings", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "sso_url"
    t.text "certificate"
    t.string "sp_entity_id"
    t.string "idp_entity_id"
    t.json "role_mappings", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_account_saml_settings_on_account_id"
  end

  create_table "account_users", force: :cascade do |t|
    t.bigint "account_id"
    t.bigint "user_id"
    t.integer "role", default: 0
    t.bigint "inviter_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.datetime "active_at", precision: nil
    t.integer "availability", default: 0, null: false
    t.boolean "auto_offline", default: true, null: false
    t.bigint "custom_role_id"
    t.bigint "agent_capacity_policy_id"
    t.boolean "crm_enabled", default: false, null: false
    t.boolean "jrc_projects_enabled", default: false, null: false
    t.boolean "auto_assignment_enabled", default: true, null: false
    t.datetime "jrc_relationship_withdrawn_at"
    t.bigint "jrc_relationship_eligibility_version", default: 0, null: false
    t.jsonb "jrc_projects_permissions", default: {}, null: false
    t.index ["account_id", "id"], name: "jrc_sd_ref_account_users", unique: true
    t.index ["account_id", "user_id"], name: "uniq_user_id_per_account_id", unique: true
    t.index ["account_id"], name: "index_account_users_on_account_id"
    t.index ["agent_capacity_policy_id"], name: "index_account_users_on_agent_capacity_policy_id"
    t.index ["custom_role_id"], name: "index_account_users_on_custom_role_id"
    t.index ["id", "account_id"], name: "cc_access_member_account_key", unique: true
    t.index ["user_id"], name: "index_account_users_on_user_id"
    t.check_constraint "jrc_relationship_eligibility_version >= 0", name: "account_users_relationship_eligibility_nonnegative"
    t.check_constraint "jsonb_typeof(jrc_projects_permissions) = 'object'::text", name: "jrc_project_permissions_object"
  end

  create_table "accounts", id: :serial, force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "locale", default: 0
    t.string "domain", limit: 100
    t.string "support_email", limit: 100
    t.bigint "feature_flags", default: 0, null: false
    t.integer "auto_resolve_duration"
    t.jsonb "limits", default: {}
    t.jsonb "custom_attributes", default: {}
    t.integer "status", default: 0
    t.jsonb "internal_attributes", default: {}, null: false
    t.jsonb "settings", default: {}
    t.bigint "feature_flags_ext_1", default: 0, null: false
    t.index ["status"], name: "index_accounts_on_status"
  end

  create_table "action_mailbox_inbound_emails", force: :cascade do |t|
    t.integer "status", default: 0, null: false
    t.string "message_id", null: false
    t.string "message_checksum", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["message_id", "message_checksum"], name: "index_action_mailbox_inbound_emails_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", precision: nil, null: false
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "agent_bot_inboxes", force: :cascade do |t|
    t.integer "inbox_id"
    t.integer "agent_bot_id"
    t.integer "status", default: 0
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "account_id"
  end

  create_table "agent_bots", force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.string "outgoing_url"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "account_id"
    t.integer "bot_type", default: 0
    t.jsonb "bot_config", default: {}
    t.string "secret"
    t.index ["account_id"], name: "index_agent_bots_on_account_id"
  end

  create_table "agent_capacity_policies", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", limit: 255, null: false
    t.text "description"
    t.jsonb "exclusion_rules", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_agent_capacity_policies_on_account_id"
  end

  create_table "agent_sessions", force: :cascade do |t|
    t.integer "session_type", null: false
    t.string "subject_type", null: false
    t.bigint "subject_id", null: false
    t.string "result_type"
    t.bigint "result_id"
    t.bigint "account_id", null: false
    t.bigint "assistant_id", null: false
    t.bigint "user_id"
    t.string "llm_model"
    t.float "credits_consumed"
    t.jsonb "faq_ids", default: []
    t.jsonb "document_ids", default: []
    t.jsonb "scenario_ids", default: []
    t.jsonb "run_context", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "result_type", "result_id"], name: "idx_on_account_id_result_type_result_id_ca66c00cd7"
    t.index ["account_id", "session_type", "created_at"], name: "idx_on_account_id_session_type_created_at_c20a14bd4e"
    t.index ["account_id", "subject_type", "subject_id"], name: "idx_on_account_id_subject_type_subject_id_6d60963b3d"
    t.index ["account_id"], name: "index_agent_sessions_on_account_id"
    t.index ["assistant_id"], name: "index_agent_sessions_on_assistant_id"
    t.index ["user_id"], name: "index_agent_sessions_on_user_id"
  end

  create_table "applied_slas", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "sla_policy_id", null: false
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "sla_status", default: 0
    t.index ["account_id", "sla_policy_id", "conversation_id"], name: "index_applied_slas_on_account_sla_policy_conversation", unique: true
    t.index ["account_id"], name: "index_applied_slas_on_account_id"
    t.index ["conversation_id"], name: "index_applied_slas_on_conversation_id"
    t.index ["sla_policy_id"], name: "index_applied_slas_on_sla_policy_id"
  end

  create_table "article_embeddings", force: :cascade do |t|
    t.bigint "article_id", null: false
    t.text "term", null: false
    t.vector "embedding", limit: 1536
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["embedding"], name: "index_article_embeddings_on_embedding", using: :ivfflat
  end

  create_table "articles", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "portal_id", null: false
    t.integer "category_id"
    t.integer "folder_id"
    t.string "title"
    t.text "description"
    t.text "content"
    t.integer "status"
    t.integer "views"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "author_id"
    t.bigint "associated_article_id"
    t.jsonb "meta", default: {}
    t.string "slug", null: false
    t.integer "position"
    t.string "locale", default: "en", null: false
    t.string "draft_title"
    t.text "draft_content"
    t.index ["account_id", "id"], name: "jrc_sd_article_account_ref", unique: true
    t.index ["account_id"], name: "index_articles_on_account_id"
    t.index ["associated_article_id"], name: "index_articles_on_associated_article_id"
    t.index ["author_id"], name: "index_articles_on_author_id"
    t.index ["portal_id"], name: "index_articles_on_portal_id"
    t.index ["slug"], name: "index_articles_on_slug", unique: true
    t.index ["status"], name: "index_articles_on_status"
    t.index ["views"], name: "index_articles_on_views"
  end

  create_table "assignment_policies", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", limit: 255, null: false
    t.text "description"
    t.integer "assignment_order", default: 0, null: false
    t.integer "conversation_priority", default: 0, null: false
    t.integer "fair_distribution_limit", default: 100, null: false
    t.integer "fair_distribution_window", default: 3600, null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "exclude_older_than_hours", default: 168
    t.index ["account_id", "name"], name: "index_assignment_policies_on_account_id_and_name", unique: true
    t.index ["account_id"], name: "index_assignment_policies_on_account_id"
    t.index ["enabled"], name: "index_assignment_policies_on_enabled"
  end

  create_table "attachments", id: :serial, force: :cascade do |t|
    t.integer "file_type", default: 0
    t.string "external_url"
    t.float "coordinates_lat", default: 0.0
    t.float "coordinates_long", default: 0.0
    t.integer "message_id", null: false
    t.integer "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "fallback_title"
    t.string "extension"
    t.jsonb "meta", default: {}
    t.index ["account_id"], name: "index_attachments_on_account_id"
    t.index ["message_id"], name: "index_attachments_on_message_id"
  end

  create_table "audits", force: :cascade do |t|
    t.bigint "auditable_id"
    t.string "auditable_type"
    t.bigint "associated_id"
    t.string "associated_type"
    t.bigint "user_id"
    t.string "user_type"
    t.string "username"
    t.string "action"
    t.jsonb "audited_changes"
    t.integer "version", default: 0
    t.string "comment"
    t.string "remote_address"
    t.string "request_uuid"
    t.datetime "created_at", precision: nil
    t.index ["associated_type", "associated_id"], name: "associated_index"
    t.index ["auditable_type", "auditable_id", "version"], name: "auditable_index"
    t.index ["created_at"], name: "index_audits_on_created_at"
    t.index ["request_uuid"], name: "index_audits_on_request_uuid"
    t.index ["user_id", "user_type"], name: "user_index"
  end

  create_table "automation_rules", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.text "description"
    t.string "event_name", null: false
    t.jsonb "conditions", default: "{}", null: false
    t.jsonb "actions", default: "{}", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "active", default: true, null: false
    t.index ["account_id"], name: "index_automation_rules_on_account_id"
  end

  create_table "calls", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "message_id"
    t.bigint "accepted_by_agent_id"
    t.string "provider_call_id", null: false
    t.integer "provider", default: 0, null: false
    t.integer "direction", null: false
    t.string "status", default: "ringing", null: false
    t.datetime "started_at"
    t.integer "duration_seconds"
    t.string "end_reason"
    t.jsonb "meta", default: {}
    t.text "transcript"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "contact_id"], name: "index_calls_on_account_id_and_contact_id"
    t.index ["account_id", "conversation_id"], name: "index_calls_on_account_id_and_conversation_id"
    t.index ["account_id", "created_at"], name: "index_calls_on_account_id_and_created_at"
    t.index ["message_id"], name: "index_calls_on_message_id"
    t.index ["provider", "provider_call_id"], name: "index_calls_on_provider_and_provider_call_id", unique: true
  end

  create_table "campaigns", force: :cascade do |t|
    t.integer "display_id", null: false
    t.string "title", null: false
    t.text "description"
    t.text "message", null: false
    t.integer "sender_id"
    t.boolean "enabled", default: true
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.jsonb "trigger_rules", default: {}
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "campaign_type", default: 0, null: false
    t.integer "campaign_status", default: 0, null: false
    t.jsonb "audience", default: []
    t.datetime "scheduled_at", precision: nil
    t.boolean "trigger_only_during_business_hours", default: false
    t.jsonb "template_params"
    t.index ["account_id"], name: "index_campaigns_on_account_id"
    t.index ["campaign_status"], name: "index_campaigns_on_campaign_status"
    t.index ["campaign_type"], name: "index_campaigns_on_campaign_type"
    t.index ["inbox_id"], name: "index_campaigns_on_inbox_id"
    t.index ["scheduled_at"], name: "index_campaigns_on_scheduled_at"
  end

  create_table "canned_responses", id: :serial, force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "short_code"
    t.text "content"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "captain_assistant_responses", force: :cascade do |t|
    t.string "question", null: false
    t.text "answer", null: false
    t.vector "embedding", limit: 1536
    t.bigint "assistant_id", null: false
    t.bigint "documentable_id"
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "status", default: 1, null: false
    t.string "documentable_type"
    t.boolean "edited", default: false, null: false
    t.index ["account_id"], name: "index_captain_assistant_responses_on_account_id"
    t.index ["assistant_id"], name: "index_captain_assistant_responses_on_assistant_id"
    t.index ["documentable_id", "documentable_type"], name: "idx_cap_asst_resp_on_documentable"
    t.index ["embedding"], name: "vector_idx_knowledge_entries_embedding", using: :ivfflat
    t.index ["status"], name: "index_captain_assistant_responses_on_status"
  end

  create_table "captain_assistants", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "account_id", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "config", default: {}, null: false
    t.jsonb "response_guidelines", default: []
    t.jsonb "guardrails", default: []
    t.index ["account_id"], name: "index_captain_assistants_on_account_id"
  end

  create_table "captain_custom_tools", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "slug", null: false
    t.string "title", null: false
    t.text "description"
    t.string "http_method", default: "GET", null: false
    t.text "endpoint_url", null: false
    t.text "request_template"
    t.text "response_template"
    t.string "auth_type", default: "none"
    t.jsonb "auth_config", default: {}
    t.jsonb "param_schema", default: []
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "slug"], name: "index_captain_custom_tools_on_account_id_and_slug", unique: true
    t.index ["account_id"], name: "index_captain_custom_tools_on_account_id"
  end

  create_table "captain_documents", force: :cascade do |t|
    t.string "name"
    t.text "external_link", null: false
    t.text "content"
    t.bigint "assistant_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "status", default: 0, null: false
    t.jsonb "metadata", default: {}
    t.integer "sync_status"
    t.datetime "last_synced_at"
    t.datetime "last_sync_attempted_at"
    t.index "assistant_id, md5(external_link)", name: "idx_captain_documents_on_assistant_id_and_external_link_md5", unique: true
    t.index ["account_id", "assistant_id", "sync_status", "last_synced_at"], name: "idx_captain_documents_on_account_assistant_sync_stats"
    t.index ["account_id", "sync_status"], name: "index_captain_documents_on_account_id_and_sync_status"
    t.index ["account_id"], name: "index_captain_documents_on_account_id"
    t.index ["assistant_id"], name: "index_captain_documents_on_assistant_id"
    t.index ["status"], name: "index_captain_documents_on_status"
  end

  create_table "captain_faq_observations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "faq_suggestion_id"
    t.string "generated_question", null: false
    t.text "generated_answer", null: false
    t.string "language", default: "en", null: false
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_captain_faq_observations_on_account_id"
    t.index ["conversation_id", "faq_suggestion_id"], name: "idx_captain_faq_observations_on_conversation_and_suggestion", unique: true, where: "(faq_suggestion_id IS NOT NULL)"
    t.index ["conversation_id"], name: "index_captain_faq_observations_on_conversation_id"
    t.index ["faq_suggestion_id"], name: "index_captain_faq_observations_on_faq_suggestion_id"
  end

  create_table "captain_faq_suggestions", force: :cascade do |t|
    t.string "question", null: false
    t.text "answer", null: false
    t.vector "embedding", limit: 1536
    t.bigint "assistant_id", null: false
    t.bigint "account_id", null: false
    t.string "language", default: "en", null: false
    t.integer "source_count", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "assistant_id", "status", "language"], name: "idx_cap_faq_suggestions_on_account_assistant_status_language"
    t.index ["account_id"], name: "index_captain_faq_suggestions_on_account_id"
    t.index ["assistant_id"], name: "index_captain_faq_suggestions_on_assistant_id"
    t.index ["embedding"], name: "vector_idx_captain_faq_suggestions_embedding", opclass: :vector_cosine_ops, using: :ivfflat
  end

  create_table "captain_inboxes", force: :cascade do |t|
    t.bigint "captain_assistant_id", null: false
    t.bigint "inbox_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["captain_assistant_id", "inbox_id"], name: "index_captain_inboxes_on_captain_assistant_id_and_inbox_id", unique: true
    t.index ["captain_assistant_id"], name: "index_captain_inboxes_on_captain_assistant_id"
    t.index ["inbox_id"], name: "index_captain_inboxes_on_inbox_id"
  end

  create_table "captain_message_reports", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "message_id", null: false
    t.bigint "user_id", null: false
    t.string "report_reason", null: false
    t.text "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_captain_message_reports_on_account_id"
    t.index ["conversation_id"], name: "index_captain_message_reports_on_conversation_id"
    t.index ["message_id"], name: "index_captain_message_reports_on_message_id"
    t.index ["user_id"], name: "index_captain_message_reports_on_user_id"
  end

  create_table "captain_scenarios", force: :cascade do |t|
    t.string "title"
    t.text "description"
    t.text "instruction"
    t.jsonb "tools", default: []
    t.boolean "enabled", default: true, null: false
    t.bigint "assistant_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_captain_scenarios_on_account_id"
    t.index ["assistant_id", "enabled"], name: "index_captain_scenarios_on_assistant_id_and_enabled"
    t.index ["assistant_id"], name: "index_captain_scenarios_on_assistant_id"
    t.index ["enabled"], name: "index_captain_scenarios_on_enabled"
  end

  create_table "categories", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "portal_id", null: false
    t.string "name"
    t.text "description"
    t.integer "position"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "locale", default: "en"
    t.string "slug", null: false
    t.bigint "parent_category_id"
    t.bigint "associated_category_id"
    t.string "icon", default: ""
    t.string "icon_color", default: ""
    t.index ["associated_category_id"], name: "index_categories_on_associated_category_id"
    t.index ["locale", "account_id"], name: "index_categories_on_locale_and_account_id"
    t.index ["locale"], name: "index_categories_on_locale"
    t.index ["parent_category_id"], name: "index_categories_on_parent_category_id"
    t.index ["slug", "locale", "portal_id"], name: "index_categories_on_slug_and_locale_and_portal_id", unique: true
  end

  create_table "channel_api", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "webhook_url"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "identifier"
    t.string "hmac_token"
    t.boolean "hmac_mandatory", default: false
    t.jsonb "additional_attributes", default: {}
    t.string "secret"
    t.index ["hmac_token"], name: "index_channel_api_on_hmac_token", unique: true
    t.index ["identifier"], name: "index_channel_api_on_identifier", unique: true
  end

  create_table "channel_email", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "email", null: false
    t.string "forward_to_email", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "imap_enabled", default: false
    t.string "imap_address", default: ""
    t.integer "imap_port", default: 0
    t.string "imap_login", default: ""
    t.string "imap_password", default: ""
    t.boolean "imap_enable_ssl", default: true
    t.boolean "smtp_enabled", default: false
    t.string "smtp_address", default: ""
    t.integer "smtp_port", default: 0
    t.string "smtp_login", default: ""
    t.string "smtp_password", default: ""
    t.string "smtp_domain", default: ""
    t.boolean "smtp_enable_starttls_auto", default: true
    t.string "smtp_authentication", default: "login"
    t.string "smtp_openssl_verify_mode", default: "none"
    t.boolean "smtp_enable_ssl_tls", default: false
    t.jsonb "provider_config", default: {}
    t.string "provider"
    t.boolean "verified_for_sending", default: false, null: false
    t.string "imap_authentication", default: "plain"
    t.index ["email"], name: "index_channel_email_on_email", unique: true
    t.index ["forward_to_email"], name: "index_channel_email_on_forward_to_email", unique: true
  end

  create_table "channel_facebook_pages", id: :serial, force: :cascade do |t|
    t.string "page_id", null: false
    t.string "user_access_token", null: false
    t.string "page_access_token", null: false
    t.integer "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "instagram_id"
    t.index ["page_id", "account_id"], name: "index_channel_facebook_pages_on_page_id_and_account_id", unique: true
    t.index ["page_id"], name: "index_channel_facebook_pages_on_page_id"
  end

  create_table "channel_instagram", force: :cascade do |t|
    t.string "access_token", null: false
    t.datetime "expires_at", null: false
    t.integer "account_id", null: false
    t.string "instagram_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["instagram_id"], name: "index_channel_instagram_on_instagram_id", unique: true
  end

  create_table "channel_line", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "line_channel_id", null: false
    t.string "line_channel_secret", null: false
    t.string "line_channel_token", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["line_channel_id"], name: "index_channel_line_on_line_channel_id", unique: true
  end

  create_table "channel_sms", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "phone_number", null: false
    t.string "provider", default: "default"
    t.jsonb "provider_config", default: {}
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["phone_number"], name: "index_channel_sms_on_phone_number", unique: true
  end

  create_table "channel_telegram", force: :cascade do |t|
    t.string "bot_name"
    t.integer "account_id", null: false
    t.string "bot_token", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["bot_token"], name: "index_channel_telegram_on_bot_token", unique: true
  end

  create_table "channel_tiktok", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "business_id", null: false
    t.string "access_token", null: false
    t.datetime "expires_at", null: false
    t.string "refresh_token", null: false
    t.datetime "refresh_token_expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["business_id"], name: "index_channel_tiktok_on_business_id", unique: true
  end

  create_table "channel_twilio_sms", force: :cascade do |t|
    t.string "phone_number"
    t.string "auth_token", null: false
    t.string "account_sid", null: false
    t.integer "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "medium", default: 0
    t.string "messaging_service_sid"
    t.string "api_key_sid"
    t.jsonb "content_templates", default: {}
    t.datetime "content_templates_last_updated"
    t.boolean "voice_enabled", default: false, null: false
    t.string "twiml_app_sid"
    t.string "api_key_secret"
    t.jsonb "provider_config", default: {}
    t.index ["account_sid", "phone_number"], name: "index_channel_twilio_sms_on_account_sid_and_phone_number", unique: true
    t.index ["messaging_service_sid"], name: "index_channel_twilio_sms_on_messaging_service_sid", unique: true
    t.index ["phone_number"], name: "index_channel_twilio_sms_on_phone_number", unique: true
  end

  create_table "channel_twitter_profiles", force: :cascade do |t|
    t.string "profile_id", null: false
    t.string "twitter_access_token", null: false
    t.string "twitter_access_token_secret", null: false
    t.integer "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "tweets_enabled", default: true
    t.index ["account_id", "profile_id"], name: "index_channel_twitter_profiles_on_account_id_and_profile_id", unique: true
  end

  create_table "channel_web_widgets", id: :serial, force: :cascade do |t|
    t.string "website_url"
    t.integer "account_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "website_token"
    t.string "widget_color", default: "#1f93ff"
    t.string "welcome_title"
    t.string "welcome_tagline"
    t.integer "feature_flags", default: 7, null: false
    t.integer "reply_time", default: 0
    t.string "hmac_token"
    t.boolean "pre_chat_form_enabled", default: false
    t.jsonb "pre_chat_form_options", default: {}
    t.boolean "hmac_mandatory", default: false
    t.boolean "continuity_via_email", default: true, null: false
    t.text "allowed_domains", default: ""
    t.index ["hmac_token"], name: "index_channel_web_widgets_on_hmac_token", unique: true
    t.index ["website_token"], name: "index_channel_web_widgets_on_website_token", unique: true
  end

  create_table "channel_whatsapp", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "phone_number", null: false
    t.string "provider", default: "default"
    t.jsonb "provider_config", default: {}
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "message_templates", default: {}
    t.datetime "message_templates_last_updated", precision: nil
    t.jsonb "phone_number_health", default: {}, null: false
    t.datetime "phone_number_health_checked_at"
    t.string "phone_number_health_error", limit: 500
    t.index ["phone_number"], name: "index_channel_whatsapp_on_phone_number", unique: true
    t.index ["phone_number_health_checked_at"], name: "index_channel_whatsapp_on_phone_number_health_checked_at"
  end

  create_table "companies", force: :cascade do |t|
    t.string "name", null: false
    t.string "domain"
    t.text "description"
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "contacts_count", default: 0, null: false
    t.jsonb "additional_attributes", default: {}
    t.jsonb "custom_attributes", default: {}
    t.datetime "last_activity_at", precision: nil
    t.string "person_kind", default: "organization", null: false
    t.string "relationship_type", default: "other", null: false
    t.string "trade_name"
    t.string "tax_id"
    t.string "state_registration"
    t.string "municipal_registration"
    t.string "segment"
    t.string "size"
    t.string "website"
    t.string "email"
    t.string "phone_number"
    t.string "source"
    t.string "economic_group"
    t.bigint "parent_company_id"
    t.integer "owner_id"
    t.boolean "active", default: true, null: false
    t.string "customer_code"
    t.jsonb "relationship_tags", default: [], null: false
    t.jsonb "tags", default: [], null: false
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.index "account_id, NULLIF(upper(regexp_replace((tax_id)::text, '[^A-Za-z0-9]'::text, ''::text, 'g'::text)), ''::text)", name: "jrc_master_company_tax_unique", unique: true
    t.index ["account_id", "customer_code"], name: "idx_companies_account_customer_code", unique: true
    t.index ["account_id", "domain"], name: "index_companies_on_account_and_domain", unique: true, where: "(domain IS NOT NULL)"
    t.index ["account_id", "id"], name: "jrc_master_companies_account_id", unique: true
    t.index ["account_id", "parent_company_id"], name: "jrc_master_company_parent"
    t.index ["account_id", "relationship_type", "segment"], name: "jrc_master_company_filters"
    t.index ["account_id"], name: "index_companies_on_account_id"
    t.index ["created_by_id"], name: "index_companies_on_created_by_id"
    t.index ["name", "account_id"], name: "index_companies_on_name_and_account_id"
    t.index ["updated_by_id"], name: "index_companies_on_updated_by_id"
    t.check_constraint "parent_company_id IS NULL OR parent_company_id <> id", name: "jrc_master_not_own_parent"
    t.check_constraint "person_kind::text = ANY (ARRAY['organization'::character varying::text, 'individual'::character varying::text])", name: "jrc_master_person_kind"
    t.check_constraint "relationship_type::text = ANY (ARRAY['prospect'::character varying::text, 'lead'::character varying::text, 'customer'::character varying::text, 'former_customer'::character varying::text, 'partner'::character varying::text, 'supplier'::character varying::text, 'internal'::character varying::text, 'other'::character varying::text])", name: "jrc_master_relationship_type"
  end

  create_table "company_addresses", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "company_id", null: false
    t.string "address_type", default: "business", null: false
    t.string "postal_code"
    t.string "street"
    t.string "number"
    t.string "complement"
    t.string "district"
    t.string "city"
    t.string "state"
    t.string "country", default: "BR", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "company_id"], name: "index_company_addresses_on_account_id_and_company_id"
    t.check_constraint "address_type::text = ANY (ARRAY['tax'::character varying::text, 'billing'::character varying::text, 'business'::character varying::text, 'installation'::character varying::text, 'branch'::character varying::text, 'other'::character varying::text])", name: "jrc_master_address_type"
  end

  create_table "contact_inboxes", force: :cascade do |t|
    t.bigint "contact_id"
    t.bigint "inbox_id"
    t.text "source_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "hmac_verified", default: false
    t.string "pubsub_token"
    t.index ["contact_id", "inbox_id", "id"], name: "jrc_sd_portal_identity_ref", unique: true
    t.index ["contact_id"], name: "index_contact_inboxes_on_contact_id"
    t.index ["inbox_id", "source_id"], name: "index_contact_inboxes_on_inbox_id_and_source_id", unique: true
    t.index ["inbox_id"], name: "index_contact_inboxes_on_inbox_id"
    t.index ["pubsub_token"], name: "index_contact_inboxes_on_pubsub_token", unique: true
    t.index ["source_id"], name: "index_contact_inboxes_on_source_id"
  end

  create_table "contact_points", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contact_id", null: false
    t.string "kind", null: false
    t.string "value", null: false
    t.string "normalized_value", null: false
    t.string "label"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "normalized_value"], name: "index_contact_points_on_account_id_and_normalized_value"
    t.index ["contact_id", "kind", "normalized_value"], name: "jrc_master_contact_point_unique", unique: true
    t.check_constraint "kind::text = ANY (ARRAY['mobile'::character varying::text, 'phone'::character varying::text, 'whatsapp'::character varying::text, 'whatsapp_business'::character varying::text, 'extension'::character varying::text, 'email'::character varying::text, 'corporate_email'::character varying::text, 'alternate_email'::character varying::text])", name: "jrc_master_contact_point_kind"
  end

  create_table "contacts", id: :serial, force: :cascade do |t|
    t.string "name", default: ""
    t.string "email"
    t.string "phone_number"
    t.integer "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "additional_attributes", default: {}
    t.string "identifier"
    t.jsonb "custom_attributes", default: {}
    t.datetime "last_activity_at", precision: nil
    t.integer "contact_type", default: 0
    t.string "middle_name", default: ""
    t.string "last_name", default: ""
    t.string "location", default: ""
    t.string "country_code", default: ""
    t.boolean "blocked", default: false, null: false
    t.bigint "company_id"
    t.string "job_title"
    t.string "department"
    t.string "registration_status", default: "provisional", null: false
    t.string "company_role", limit: 40
    t.boolean "company_primary", default: false, null: false
    t.string "company_contact_status", limit: 20, default: "active", null: false
    t.index "account_id, lower(TRIM(BOTH FROM email))", name: "jrc_master_contact_normalized_email"
    t.index "account_id, regexp_replace((phone_number)::text, '[^0-9]'::text, ''::text, 'g'::text)", name: "jrc_master_contact_normalized_phone"
    t.index "lower((email)::text), account_id", name: "index_contacts_on_lower_email_account_id"
    t.index ["account_id", "company_id"], name: "contacts_one_primary_per_company", unique: true, where: "company_primary"
    t.index ["account_id", "contact_type"], name: "index_contacts_on_account_id_and_contact_type"
    t.index ["account_id", "email", "phone_number", "identifier"], name: "index_contacts_on_nonempty_fields", where: "(((email)::text <> ''::text) OR ((phone_number)::text <> ''::text) OR ((identifier)::text <> ''::text))"
    t.index ["account_id", "id"], name: "jrc_contact_signing_tenant_ref", unique: true
    t.index ["account_id", "id"], name: "jrc_sd_ref_contacts", unique: true
    t.index ["account_id", "last_activity_at"], name: "index_contacts_on_account_id_and_last_activity_at", order: { last_activity_at: "DESC NULLS LAST" }
    t.index ["account_id"], name: "index_contacts_on_account_id"
    t.index ["account_id"], name: "index_resolved_contact_account_id", where: "(((email)::text <> ''::text) OR ((phone_number)::text <> ''::text) OR ((identifier)::text <> ''::text))"
    t.index ["blocked"], name: "index_contacts_on_blocked"
    t.index ["company_id"], name: "index_contacts_on_company_id"
    t.index ["email", "account_id"], name: "uniq_email_per_account_contact", unique: true
    t.index ["identifier", "account_id"], name: "uniq_identifier_per_account_contact", unique: true
    t.index ["name", "email", "phone_number", "identifier"], name: "index_contacts_on_name_email_phone_number_identifier", opclass: :gin_trgm_ops, using: :gin
    t.index ["phone_number", "account_id"], name: "index_contacts_on_phone_number_and_account_id"
    t.check_constraint "NOT company_primary OR company_id IS NOT NULL AND company_contact_status::text = 'active'::text", name: "contacts_company_primary_requires_active_link"
    t.check_constraint "registration_status::text = ANY (ARRAY['provisional'::character varying::text, 'registered'::character varying::text])", name: "jrc_master_registration_status"
  end

  create_table "conversation_participants", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.bigint "conversation_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_conversation_participants_on_account_id"
    t.index ["conversation_id"], name: "index_conversation_participants_on_conversation_id"
    t.index ["user_id", "conversation_id"], name: "index_conversation_participants_on_user_id_and_conversation_id", unique: true
    t.index ["user_id"], name: "index_conversation_participants_on_user_id"
  end

  create_table "conversations", id: :serial, force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "inbox_id", null: false
    t.integer "status", default: 0, null: false
    t.integer "assignee_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "contact_id"
    t.integer "display_id", null: false
    t.datetime "contact_last_seen_at", precision: nil
    t.datetime "agent_last_seen_at", precision: nil
    t.jsonb "additional_attributes", default: {}
    t.bigint "contact_inbox_id"
    t.uuid "uuid", default: -> { "gen_random_uuid()" }, null: false
    t.string "identifier"
    t.datetime "last_activity_at", precision: nil, default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.bigint "team_id"
    t.bigint "campaign_id"
    t.datetime "snoozed_until", precision: nil
    t.jsonb "custom_attributes", default: {}
    t.datetime "assignee_last_seen_at", precision: nil
    t.datetime "first_reply_created_at", precision: nil
    t.integer "priority"
    t.bigint "sla_policy_id"
    t.datetime "waiting_since"
    t.text "cached_label_list"
    t.bigint "assignee_agent_bot_id"
    t.bigint "jrc_effect_control_revision", default: 0, null: false
    t.datetime "auto_assignment_requested_at"
    t.index ["account_id", "display_id"], name: "index_conversations_on_account_id_and_display_id", unique: true
    t.index ["account_id", "id"], name: "index_conversations_on_id_and_account_id"
    t.index ["account_id", "id"], name: "jrc_sd_ref_conversations", unique: true
    t.index ["account_id", "inbox_id", "status", "assignee_id"], name: "conv_acid_inbid_stat_asgnid_idx"
    t.index ["account_id"], name: "index_conversations_on_account_id"
    t.index ["assignee_id", "account_id"], name: "index_conversations_on_assignee_id_and_account_id"
    t.index ["campaign_id"], name: "index_conversations_on_campaign_id"
    t.index ["contact_id"], name: "index_conversations_on_contact_id"
    t.index ["contact_inbox_id"], name: "index_conversations_on_contact_inbox_id"
    t.index ["first_reply_created_at"], name: "index_conversations_on_first_reply_created_at"
    t.index ["identifier", "account_id"], name: "index_conversations_on_identifier_and_account_id"
    t.index ["inbox_id", "id"], name: "index_conversations_on_pending_auto_assignment", where: "((auto_assignment_requested_at IS NOT NULL) AND (assignee_id IS NULL) AND (status = 0))"
    t.index ["inbox_id"], name: "index_conversations_on_inbox_id"
    t.index ["priority"], name: "index_conversations_on_priority"
    t.index ["status", "account_id"], name: "index_conversations_on_status_and_account_id"
    t.index ["status", "priority"], name: "index_conversations_on_status_and_priority"
    t.index ["team_id"], name: "index_conversations_on_team_id"
    t.index ["uuid"], name: "index_conversations_on_uuid", unique: true
    t.index ["waiting_since"], name: "index_conversations_on_waiting_since"
  end

  create_table "copilot_messages", force: :cascade do |t|
    t.bigint "copilot_thread_id", null: false
    t.bigint "account_id", null: false
    t.jsonb "message", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "message_type", default: 0
    t.index ["account_id"], name: "index_copilot_messages_on_account_id"
    t.index ["copilot_thread_id"], name: "index_copilot_messages_on_copilot_thread_id"
  end

  create_table "copilot_threads", force: :cascade do |t|
    t.string "title", null: false
    t.bigint "user_id", null: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "assistant_id"
    t.index ["account_id"], name: "index_copilot_threads_on_account_id"
    t.index ["assistant_id"], name: "index_copilot_threads_on_assistant_id"
    t.index ["user_id"], name: "index_copilot_threads_on_user_id"
  end

  create_table "csat_survey_responses", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "message_id", null: false
    t.integer "rating", null: false
    t.text "feedback_message"
    t.bigint "contact_id", null: false
    t.bigint "assigned_agent_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "csat_review_notes"
    t.datetime "review_notes_updated_at"
    t.bigint "review_notes_updated_by_id"
    t.index ["account_id"], name: "index_csat_survey_responses_on_account_id"
    t.index ["assigned_agent_id"], name: "index_csat_survey_responses_on_assigned_agent_id"
    t.index ["contact_id"], name: "index_csat_survey_responses_on_contact_id"
    t.index ["conversation_id"], name: "index_csat_survey_responses_on_conversation_id"
    t.index ["message_id"], name: "index_csat_survey_responses_on_message_id", unique: true
    t.index ["review_notes_updated_by_id"], name: "index_csat_survey_responses_on_review_notes_updated_by_id"
  end

  create_table "custom_attribute_definitions", force: :cascade do |t|
    t.string "attribute_display_name"
    t.string "attribute_key"
    t.integer "attribute_display_type", default: 0
    t.integer "default_value"
    t.integer "attribute_model", default: 0
    t.bigint "account_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "attribute_description"
    t.jsonb "attribute_values", default: []
    t.string "regex_pattern"
    t.string "regex_cue"
    t.index ["account_id"], name: "index_custom_attribute_definitions_on_account_id"
    t.index ["attribute_key", "attribute_model", "account_id"], name: "attribute_key_model_index", unique: true
  end

  create_table "custom_filters", force: :cascade do |t|
    t.string "name", null: false
    t.integer "filter_type", default: 0, null: false
    t.jsonb "query", default: "{}", null: false
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_custom_filters_on_account_id"
    t.index ["user_id"], name: "index_custom_filters_on_user_id"
  end

  create_table "custom_roles", force: :cascade do |t|
    t.string "name"
    t.string "description"
    t.bigint "account_id", null: false
    t.text "permissions", default: [], array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_sd_r3_custom_roles_account_ref", unique: true
    t.index ["account_id"], name: "index_custom_roles_on_account_id"
  end

  create_table "dashboard_apps", force: :cascade do |t|
    t.string "title", null: false
    t.jsonb "content", default: []
    t.bigint "account_id", null: false
    t.bigint "user_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_dashboard_apps_on_account_id"
    t.index ["user_id"], name: "index_dashboard_apps_on_user_id"
  end

  create_table "data_import_errors", force: :cascade do |t|
    t.bigint "data_import_id", null: false
    t.bigint "data_import_item_id"
    t.string "source_object_type"
    t.string "source_object_id"
    t.string "error_code", null: false
    t.text "message"
    t.jsonb "details", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["data_import_id"], name: "index_data_import_errors_on_data_import_id"
    t.index ["data_import_item_id"], name: "index_data_import_errors_on_data_import_item_id"
    t.index ["source_object_type", "source_object_id"], name: "idx_data_import_errors_on_source"
  end

  create_table "data_import_items", force: :cascade do |t|
    t.bigint "data_import_id", null: false
    t.string "source_provider", null: false
    t.string "source_object_type", null: false
    t.string "source_object_id", null: false
    t.integer "status", default: 0, null: false
    t.string "chatwoot_record_type"
    t.bigint "chatwoot_record_id"
    t.integer "attempt_count", default: 0, null: false
    t.string "last_error_code"
    t.text "last_error_message"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["chatwoot_record_type", "chatwoot_record_id"], name: "idx_data_import_items_on_record"
    t.index ["data_import_id", "source_object_type", "source_object_id"], name: "idx_data_import_items_on_import_and_source", unique: true
    t.index ["data_import_id"], name: "index_data_import_items_on_data_import_id"
    t.index ["source_provider", "source_object_type", "source_object_id"], name: "idx_data_import_items_on_source"
  end

  create_table "data_import_mappings", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "data_import_id", null: false
    t.string "source_provider", null: false
    t.string "source_object_type", null: false
    t.string "source_object_id", null: false
    t.string "chatwoot_record_type", null: false
    t.bigint "chatwoot_record_id", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "source_provider", "source_object_type", "source_object_id"], name: "idx_data_import_mappings_on_account_and_source", unique: true
    t.index ["chatwoot_record_type", "chatwoot_record_id"], name: "idx_data_import_mappings_on_record"
    t.index ["data_import_id"], name: "index_data_import_mappings_on_data_import_id"
  end

  create_table "data_imports", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "data_type", null: false
    t.integer "status", default: 0, null: false
    t.text "processing_errors"
    t.integer "total_records"
    t.integer "processed_records"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "name"
    t.string "source_type"
    t.string "source_provider"
    t.jsonb "import_types", default: [], null: false
    t.integer "initiated_by_id"
    t.text "access_token"
    t.jsonb "source_metadata", default: {}, null: false
    t.jsonb "stats", default: {}, null: false
    t.jsonb "cursor", default: {}, null: false
    t.datetime "started_at"
    t.datetime "completed_at"
    t.datetime "abandoned_at"
    t.datetime "last_error_at"
    t.index ["account_id"], name: "index_data_imports_on_account_id"
    t.index ["initiated_by_id"], name: "index_data_imports_on_initiated_by_id"
    t.index ["source_provider"], name: "index_data_imports_on_source_provider"
  end

  create_table "email_templates", force: :cascade do |t|
    t.string "name", null: false
    t.text "body", null: false
    t.integer "account_id"
    t.integer "template_type", default: 1
    t.integer "locale", default: 0, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "inbox_id"
    t.index ["account_id", "name", "template_type", "locale"], name: "index_email_templates_on_account_scope", unique: true, where: "((account_id IS NOT NULL) AND (inbox_id IS NULL))"
    t.index ["inbox_id", "name", "template_type", "locale"], name: "index_email_templates_on_inbox_scope", unique: true, where: "(inbox_id IS NOT NULL)"
    t.index ["inbox_id"], name: "index_email_templates_on_inbox_id"
    t.index ["name", "template_type", "locale"], name: "index_email_templates_on_installation_scope", unique: true, where: "((account_id IS NULL) AND (inbox_id IS NULL))"
  end

  create_table "folders", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "category_id", null: false
    t.string "name"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "inbox_assignment_policies", force: :cascade do |t|
    t.bigint "inbox_id", null: false
    t.bigint "assignment_policy_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["assignment_policy_id"], name: "index_inbox_assignment_policies_on_assignment_policy_id"
    t.index ["inbox_id"], name: "index_inbox_assignment_policies_on_inbox_id", unique: true
  end

  create_table "inbox_capacity_limits", force: :cascade do |t|
    t.bigint "agent_capacity_policy_id", null: false
    t.bigint "inbox_id", null: false
    t.integer "conversation_limit", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["agent_capacity_policy_id", "inbox_id"], name: "idx_on_agent_capacity_policy_id_inbox_id_71c7ec4caf", unique: true
    t.index ["agent_capacity_policy_id"], name: "index_inbox_capacity_limits_on_agent_capacity_policy_id"
    t.index ["inbox_id"], name: "index_inbox_capacity_limits_on_inbox_id"
  end

  create_table "inbox_members", id: :serial, force: :cascade do |t|
    t.integer "user_id", null: false
    t.integer "inbox_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["inbox_id", "user_id"], name: "index_inbox_members_on_inbox_id_and_user_id", unique: true
    t.index ["inbox_id"], name: "index_inbox_members_on_inbox_id"
  end

  create_table "inboxes", id: :serial, force: :cascade do |t|
    t.integer "channel_id", null: false
    t.integer "account_id", null: false
    t.string "name", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "channel_type"
    t.boolean "enable_auto_assignment", default: true
    t.boolean "greeting_enabled", default: false
    t.string "greeting_message"
    t.string "email_address"
    t.boolean "working_hours_enabled", default: false
    t.string "out_of_office_message"
    t.string "timezone", default: "UTC"
    t.boolean "enable_email_collect", default: true
    t.boolean "csat_survey_enabled", default: false
    t.boolean "allow_messages_after_resolved", default: true
    t.jsonb "auto_assignment_config", default: {}
    t.boolean "lock_to_single_conversation", default: false, null: false
    t.bigint "portal_id"
    t.integer "sender_name_type", default: 0, null: false
    t.string "business_name"
    t.jsonb "csat_config", default: {}, null: false
    t.index ["account_id", "id"], name: "jrc_broker_inbox_tenant_unique", unique: true
    t.index ["account_id"], name: "index_inboxes_on_account_id"
    t.index ["channel_id", "channel_type"], name: "index_inboxes_on_channel_id_and_channel_type"
    t.index ["portal_id"], name: "index_inboxes_on_portal_id"
  end

  create_table "installation_configs", force: :cascade do |t|
    t.string "name", null: false
    t.jsonb "serialized_value", default: {}, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "locked", default: true, null: false
    t.index ["name", "created_at"], name: "index_installation_configs_on_name_and_created_at", unique: true
    t.index ["name"], name: "index_installation_configs_on_name", unique: true
  end

  create_table "integrations_hooks", force: :cascade do |t|
    t.integer "status", default: 1
    t.integer "inbox_id"
    t.integer "account_id"
    t.string "app_id"
    t.integer "hook_type", default: 0
    t.string "reference_id"
    t.string "access_token"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "settings", default: {}
  end

  create_table "jrc_ai_providers", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id"
    t.string "provider_type", null: false
    t.string "name", null: false
    t.text "api_key"
    t.string "base_url"
    t.string "default_model"
    t.string "fast_model"
    t.string "advanced_model"
    t.bigint "monthly_token_limit"
    t.bigint "monthly_budget_cents"
    t.boolean "active", default: true, null: false
    t.boolean "default_provider", default: false, null: false
    t.string "status", default: "not_validated", null: false
    t.datetime "last_validated_at"
    t.text "last_error"
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "name"], name: "index_jrc_ai_providers_on_account_id_and_name", unique: true
    t.index ["account_id"], name: "idx_jrc_ai_one_default_provider_per_account", unique: true, where: "(default_provider = true)"
    t.index ["account_id"], name: "index_jrc_ai_providers_on_account_id"
    t.index ["created_by_id"], name: "index_jrc_ai_providers_on_created_by_id"
  end

  create_table "jrc_ai_usage_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "provider_id"
    t.bigint "user_id"
    t.string "agent_key", default: "copilot", null: false
    t.string "feature", default: "assistant", null: false
    t.string "model"
    t.bigint "input_tokens", default: 0, null: false
    t.bigint "output_tokens", default: 0, null: false
    t.bigint "total_tokens", default: 0, null: false
    t.bigint "estimated_cost_cents", default: 0, null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "agent_key", "created_at"], name: "idx_jrc_ai_usage_by_agent"
    t.index ["account_id", "created_at"], name: "index_jrc_ai_usage_events_on_account_id_and_created_at"
    t.index ["account_id"], name: "index_jrc_ai_usage_events_on_account_id"
    t.index ["provider_id"], name: "index_jrc_ai_usage_events_on_provider_id"
    t.index ["user_id"], name: "index_jrc_ai_usage_events_on_user_id"
  end

  create_table "jrc_approvals_audit_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "request_id"
    t.bigint "policy_id"
    t.bigint "policy_version_id"
    t.bigint "decision_id"
    t.bigint "actor_id", null: false
    t.string "event_type", null: false
    t.string "correlation_key", null: false
    t.jsonb "data", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "correlation_key"], name: "jrc_ap_audit_once", unique: true
    t.index ["account_id", "id"], name: "jrc_ap_audit_events_ref", unique: true
  end

  create_table "jrc_approvals_decisions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "request_id", null: false
    t.bigint "actor_id", null: false
    t.bigint "principal_id", null: false
    t.bigint "delegation_id"
    t.string "step_code", null: false
    t.string "decision", null: false
    t.string "idempotency_key", null: false
    t.string "payload_digest", null: false
    t.text "reason", null: false
    t.integer "cycle", null: false
    t.integer "expected_version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "actor_id", "idempotency_key"], name: "jrc_ap_decision_once", unique: true
    t.index ["account_id", "id"], name: "jrc_ap_decisions_ref", unique: true
    t.index ["request_id", "cycle", "step_code", "actor_id"], name: "jrc_ap_actor_vote", unique: true
    t.index ["request_id", "cycle", "step_code", "principal_id"], name: "jrc_ap_principal_vote", unique: true
    t.check_constraint "(decision::text = ANY (ARRAY['approved'::character varying::text, 'rejected'::character varying::text, 'returned'::character varying::text, 'escalated'::character varying::text])) AND cycle > 0", name: "jrc_ap_decision_state"
    t.check_constraint "length(TRIM(BOTH FROM reason)) > 0", name: "jrc_ap_decision_reason"
  end

  create_table "jrc_approvals_delegations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "policy_version_id", null: false
    t.bigint "grantor_id", null: false
    t.bigint "principal_id", null: false
    t.bigint "delegate_id", null: false
    t.string "step_code", null: false
    t.jsonb "actions", null: false
    t.text "reason", null: false
    t.datetime "starts_at", null: false
    t.datetime "ends_at", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_ap_delegations_ref", unique: true
    t.check_constraint "ends_at > starts_at AND principal_id <> delegate_id", name: "jrc_ap_delegation_window"
  end

  create_table "jrc_approvals_notification_outboxes", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "source_event_id", null: false
    t.datetime "completed_at"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "source_event_id"], name: "jrc_ap_notice_source_once", unique: true
    t.index ["id"], name: "jrc_ap_notice_pending", where: "(completed_at IS NULL)"
  end

  create_table "jrc_approvals_policies", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "issuer_company_id"
    t.bigint "business_unit_id"
    t.bigint "current_version_id"
    t.bigint "author_id", null: false
    t.string "code", null: false
    t.string "name", null: false
    t.string "module_key", null: false
    t.string "event_key", null: false
    t.string "state", default: "draft", null: false
    t.boolean "enabled", default: false, null: false
    t.jsonb "draft_definition", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "code"], name: "jrc_ap_policy_code", unique: true
    t.index ["account_id", "id"], name: "jrc_ap_policies_ref", unique: true
    t.check_constraint "business_unit_id IS NULL OR issuer_company_id IS NOT NULL", name: "jrc_ap_policies_scope"
    t.check_constraint "state::text = ANY (ARRAY['draft'::character varying::text, 'validated'::character varying::text, 'published'::character varying::text, 'retired'::character varying::text])", name: "jrc_ap_policy_state"
  end

  create_table "jrc_approvals_policy_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "policy_id", null: false
    t.bigint "publisher_id", null: false
    t.integer "version", null: false
    t.jsonb "definition", null: false
    t.jsonb "publication", null: false
    t.string "digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_ap_policy_versions_ref", unique: true
    t.index ["account_id", "policy_id", "id"], name: "jrc_ap_version_parent", unique: true
    t.index ["account_id", "policy_id", "version"], name: "jrc_ap_version_unique", unique: true
    t.check_constraint "version > 0", name: "jrc_ap_version_positive"
  end

  create_table "jrc_approvals_requests", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "policy_version_id", null: false
    t.bigint "requester_id", null: false
    t.bigint "resource_id", null: false
    t.bigint "issuer_company_id"
    t.bigint "business_unit_id"
    t.string "resource_type", null: false
    t.string "module_key", null: false
    t.string "event_key", null: false
    t.string "request_key", null: false
    t.string "input_digest", null: false
    t.string "fingerprint", null: false
    t.jsonb "snapshot", null: false
    t.jsonb "stage_plan", null: false
    t.string "state", default: "pending", null: false
    t.datetime "expires_at", null: false
    t.integer "lock_version", default: 0, null: false
    t.integer "cycle", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_ap_requests_ref", unique: true
    t.index ["account_id", "requester_id", "request_key", "policy_version_id"], name: "jrc_ap_request_once", unique: true
    t.index ["account_id", "state", "expires_at"], name: "jrc_ap_pending"
    t.check_constraint "(state::text = ANY (ARRAY['pending'::character varying::text, 'approved'::character varying::text, 'rejected'::character varying::text, 'returned'::character varying::text, 'escalated'::character varying::text, 'expired'::character varying::text, 'canceled'::character varying::text, 'stale'::character varying::text])) AND cycle > 0", name: "jrc_ap_request_state"
    t.check_constraint "business_unit_id IS NULL OR issuer_company_id IS NOT NULL", name: "jrc_ap_requests_scope"
  end

  create_table "jrc_backoffice_authority_proposals", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contract_version_id", null: false
    t.bigint "signer_roster_id", null: false
    t.bigint "contract_id", null: false
    t.bigint "backoffice_request_id", null: false
    t.bigint "created_by_id", null: false
    t.integer "revision", null: false
    t.string "idempotency_key", null: false
    t.string "input_digest", null: false
    t.string "source_digest", null: false
    t.string "change_reason", limit: 2000, null: false
    t.text "source_snapshot", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "contract_id", "backoffice_request_id", "signer_roster_id", "contract_version_id", "id"], name: "bo_authority_exact_origin", unique: true
    t.index ["account_id", "id"], name: "bo_authority_proposal_tenant", unique: true
    t.index ["account_id"], name: "index_jrc_backoffice_authority_proposals_on_account_id"
    t.index ["backoffice_request_id", "idempotency_key"], name: "bo_authority_proposal_intent", unique: true
    t.index ["backoffice_request_id"], name: "idx_on_backoffice_request_id_be19ccba86"
    t.index ["contract_id"], name: "index_jrc_backoffice_authority_proposals_on_contract_id"
    t.index ["contract_version_id", "revision"], name: "bo_authority_proposal_revision", unique: true
    t.index ["contract_version_id"], name: "idx_on_contract_version_id_58a11aa370"
    t.index ["created_by_id"], name: "index_jrc_backoffice_authority_proposals_on_created_by_id"
    t.index ["signer_roster_id"], name: "index_jrc_backoffice_authority_proposals_on_signer_roster_id"
    t.check_constraint "revision > 0", name: "bo_authority_proposal_positive"
  end

  create_table "jrc_backoffice_completion_dossiers", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "backoffice_request_id", null: false
    t.bigint "archive_blob_id", null: false
    t.bigint "sealed_by_id", null: false
    t.integer "number", null: false
    t.text "source_snapshot", null: false
    t.string "source_digest", limit: 64, null: false
    t.string "manifest_digest", limit: 64, null: false
    t.string "archive_sha256", limit: 64, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_backoffice_completion_dossiers_on_account_id"
    t.index ["archive_blob_id"], name: "index_jrc_backoffice_completion_dossiers_on_archive_blob_id"
    t.index ["backoffice_request_id", "manifest_digest"], name: "bo_dossier_manifest", unique: true
    t.index ["backoffice_request_id", "number"], name: "bo_dossier_number", unique: true
    t.index ["backoffice_request_id"], name: "idx_on_backoffice_request_id_30f7ebbcf0"
    t.index ["sealed_by_id"], name: "index_jrc_backoffice_completion_dossiers_on_sealed_by_id"
  end

  create_table "jrc_backoffice_contract_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "backoffice_request_id", null: false
    t.bigint "contract_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "pdf_blob_id", null: false
    t.integer "number", null: false
    t.integer "source_format_version", default: 1, null: false
    t.string "idempotency_key", null: false
    t.string "source_digest", null: false
    t.string "pdf_sha256", null: false
    t.text "source_snapshot", null: false
    t.text "change_reason", null: false
    t.jsonb "change_paths", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "signer_roster_id"
    t.index ["account_id", "contract_id", "backoffice_request_id", "signer_roster_id", "id"], name: "bo_contract_version_signing_origin", unique: true
    t.index ["account_id", "id"], name: "bo_contract_version_tenant", unique: true
    t.index ["account_id"], name: "index_jrc_backoffice_contract_versions_on_account_id"
    t.index ["backoffice_request_id"], name: "idx_on_backoffice_request_id_c299d77c81"
    t.index ["contract_id", "idempotency_key"], name: "bo_contract_version_intent", unique: true
    t.index ["contract_id", "number"], name: "bo_contract_version_number", unique: true
    t.index ["contract_id"], name: "index_jrc_backoffice_contract_versions_on_contract_id"
    t.index ["created_by_id"], name: "index_jrc_backoffice_contract_versions_on_created_by_id"
    t.index ["pdf_blob_id"], name: "index_jrc_backoffice_contract_versions_on_pdf_blob_id"
    t.index ["signer_roster_id"], name: "index_jrc_backoffice_contract_versions_on_signer_roster_id"
    t.check_constraint "number > 0 AND source_format_version > 0", name: "bo_contract_version_positive"
  end

  create_table "jrc_backoffice_document_analyses", force: :cascade do |t|
    t.bigint "document_version_id", null: false
    t.string "analyzer_version", null: false
    t.string "state", null: false
    t.jsonb "evidence", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["document_version_id"], name: "idx_backoffice_analysis_version", unique: true
  end

  create_table "jrc_backoffice_document_decisions", force: :cascade do |t|
    t.bigint "document_version_id", null: false
    t.bigint "actor_id", null: false
    t.string "status", null: false
    t.text "reason", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "expires_on"
    t.string "validity_timezone"
    t.index ["actor_id"], name: "index_jrc_backoffice_document_decisions_on_actor_id"
    t.index ["document_version_id", "id"], name: "idx_backoffice_decision_history"
    t.check_constraint "expires_on IS NULL AND validity_timezone IS NULL OR expires_on IS NOT NULL AND expires_on >= '0001-01-01'::date AND expires_on <= '9999-12-31'::date AND validity_timezone IS NOT NULL AND char_length(validity_timezone::text) >= 1 AND char_length(validity_timezone::text) <= 100", name: "bo_document_validity_pair"
  end

  create_table "jrc_backoffice_document_scans", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "document_version_id", null: false
    t.bigint "source_blob_id", null: false
    t.integer "attempt", null: false
    t.string "state", null: false
    t.string "expected_sha256", null: false
    t.string "scanner_adapter", null: false
    t.string "observed_sha256"
    t.string "failure_code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_backoffice_document_scans_on_account_id"
    t.index ["document_version_id", "attempt"], name: "bo_document_scan_attempt", unique: true
    t.index ["document_version_id"], name: "index_jrc_backoffice_document_scans_on_document_version_id"
    t.index ["source_blob_id"], name: "index_jrc_backoffice_document_scans_on_source_blob_id"
    t.check_constraint "attempt > 0 AND (state::text = ANY (ARRAY['clean'::character varying::text, 'infected'::character varying::text, 'unavailable'::character varying::text, 'checksum_mismatch'::character varying::text]))", name: "bo_document_scan_state"
    t.check_constraint "state::text <> 'clean'::text OR observed_sha256 IS NOT NULL AND observed_sha256::text = expected_sha256::text", name: "bo_document_scan_clean"
  end

  create_table "jrc_backoffice_document_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "backoffice_request_id", null: false
    t.bigint "uploaded_by_id", null: false
    t.string "document_key", null: false
    t.integer "version", null: false
    t.string "idempotency_key", null: false
    t.string "sha256", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "bo_document_version_tenant", unique: true
    t.index ["account_id"], name: "index_jrc_backoffice_document_versions_on_account_id"
    t.index ["backoffice_request_id", "document_key", "version"], name: "idx_backoffice_document_version", unique: true
    t.index ["backoffice_request_id", "idempotency_key"], name: "idx_backoffice_document_intent", unique: true
    t.index ["uploaded_by_id"], name: "index_jrc_backoffice_document_versions_on_uploaded_by_id"
    t.check_constraint "version > 0", name: "backoffice_document_positive_version"
  end

  create_table "jrc_backoffice_requirement_plans", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "backoffice_request_id", null: false
    t.bigint "created_by_id", null: false
    t.integer "version", null: false
    t.jsonb "entries", default: [], null: false
    t.jsonb "source_facts", default: {}, null: false
    t.string "digest", limit: 64, null: false
    t.text "reason", null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["account_id"], name: "index_jrc_backoffice_requirement_plans_on_account_id"
    t.index ["backoffice_request_id", "version"], name: "bo_req_plan_revision", unique: true
    t.index ["created_by_id"], name: "index_jrc_backoffice_requirement_plans_on_created_by_id"
    t.check_constraint "version > 0 AND jsonb_typeof(entries) = 'array'::text AND jsonb_array_length(entries) <= 100 AND jsonb_typeof(source_facts) = 'object'::text", name: "bo_req_plan_shape"
  end

  create_table "jrc_backoffice_requirement_responses", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "requirement_plan_id", null: false
    t.bigint "actor_id", null: false
    t.string "requirement_key", null: false
    t.integer "revision", null: false
    t.jsonb "payload", null: false
    t.text "reason", null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["account_id"], name: "index_jrc_backoffice_requirement_responses_on_account_id"
    t.index ["actor_id"], name: "index_jrc_backoffice_requirement_responses_on_actor_id"
    t.index ["requirement_plan_id", "requirement_key", "revision"], name: "bo_req_response_revision", unique: true
    t.check_constraint "revision > 0 AND jsonb_typeof(payload) = 'object'::text", name: "bo_req_response_shape"
  end

  create_table "jrc_backoffice_requirement_rules", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "business_unit_id"
    t.bigint "product_id"
    t.string "rule_key", null: false
    t.integer "version", null: false
    t.string "state", default: "active", null: false
    t.string "operation"
    t.string "customer_kind"
    t.jsonb "definition", null: false
    t.text "reason", null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["account_id", "rule_key", "version"], name: "bo_req_rule_revision", unique: true
    t.index ["account_id"], name: "index_jrc_backoffice_requirement_rules_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_backoffice_requirement_rules_on_business_unit_id"
    t.index ["created_by_id"], name: "index_jrc_backoffice_requirement_rules_on_created_by_id"
    t.index ["product_id"], name: "index_jrc_backoffice_requirement_rules_on_product_id"
    t.check_constraint "jsonb_typeof(definition) = 'object'::text", name: "bo_req_rule_object"
    t.check_constraint "version > 0 AND (state::text = ANY (ARRAY['active'::character varying::text, 'archived'::character varying::text]))", name: "bo_req_rule_state"
  end

  create_table "jrc_backoffice_signature_acceptances", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contract_id", null: false
    t.bigint "bundle_id", null: false
    t.bigint "signed_blob_id", null: false
    t.bigint "accepted_by_id", null: false
    t.text "source_snapshot", null: false
    t.string "source_digest", limit: 64, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["accepted_by_id"], name: "index_jrc_backoffice_signature_acceptances_on_accepted_by_id"
    t.index ["account_id"], name: "index_jrc_backoffice_signature_acceptances_on_account_id"
    t.index ["bundle_id"], name: "index_jrc_backoffice_signature_acceptances_on_bundle_id", unique: true
    t.index ["contract_id"], name: "index_jrc_backoffice_signature_acceptances_on_contract_id", unique: true
    t.index ["signed_blob_id"], name: "index_jrc_backoffice_signature_acceptances_on_signed_blob_id"
  end

  create_table "jrc_backoffice_signature_artifact_bundles", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "delivery_id", null: false
    t.bigint "contract_version_id", null: false
    t.bigint "signed_document_id", null: false
    t.bigint "certificate_document_id", null: false
    t.bigint "captured_by_id", null: false
    t.text "source_snapshot", null: false
    t.string "source_digest", limit: 64, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_backoffice_signature_artifact_bundles_on_account_id"
    t.index ["captured_by_id"], name: "idx_on_captured_by_id_37641ccf53"
    t.index ["certificate_document_id"], name: "idx_on_certificate_document_id_f6fa72fade"
    t.index ["contract_version_id"], name: "idx_on_contract_version_id_d7ba43b27b", unique: true
    t.index ["delivery_id"], name: "index_jrc_backoffice_signature_artifact_bundles_on_delivery_id", unique: true
    t.index ["signed_document_id"], name: "idx_on_signed_document_id_5a3b09f706"
  end

  create_table "jrc_backoffice_signature_connections", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "integration_id", null: false
    t.bigint "created_by_id", null: false
    t.string "public_id", null: false
    t.string "provider", null: false
    t.string "environment", null: false
    t.string "integration_key", null: false
    t.string "impersonated_user_id", null: false
    t.string "external_account_id", null: false
    t.string "credentials_purpose", null: false
    t.text "encrypted_credentials", null: false
    t.integer "revision", null: false
    t.boolean "enabled", default: false, null: false
    t.datetime "authorization_checked_at"
    t.datetime "connect_checked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "bo_signature_connection_tenant_ref", unique: true
    t.index ["account_id"], name: "index_jrc_backoffice_signature_connections_on_account_id"
    t.index ["created_by_id"], name: "index_jrc_backoffice_signature_connections_on_created_by_id"
    t.index ["integration_id", "revision"], name: "bo_signature_connection_revision", unique: true
    t.index ["integration_id"], name: "index_jrc_backoffice_signature_connections_on_integration_id"
    t.index ["public_id"], name: "bo_signature_connection_public", unique: true
  end

  create_table "jrc_backoffice_signature_deliveries", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contract_id", null: false
    t.bigint "backoffice_request_id", null: false
    t.bigint "contract_version_id", null: false
    t.bigint "signer_roster_id", null: false
    t.bigint "authority_proposal_id", null: false
    t.bigint "connection_id", null: false
    t.bigint "created_by_id", null: false
    t.string "idempotency_key", null: false
    t.string "input_digest", null: false
    t.string "source_digest", null: false
    t.string "transaction_id", null: false
    t.text "source_snapshot", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "connection_id", "id"], name: "bo_delivery_tenant_connection", unique: true
    t.index ["account_id", "created_by_id", "idempotency_key"], name: "bo_delivery_intent", unique: true
    t.index ["account_id"], name: "index_jrc_backoffice_signature_deliveries_on_account_id"
    t.index ["authority_proposal_id"], name: "idx_on_authority_proposal_id_e6fd1ab6c4"
    t.index ["backoffice_request_id"], name: "idx_on_backoffice_request_id_455f0280d3"
    t.index ["connection_id"], name: "index_jrc_backoffice_signature_deliveries_on_connection_id"
    t.index ["contract_id"], name: "index_jrc_backoffice_signature_deliveries_on_contract_id"
    t.index ["contract_version_id"], name: "bo_delivery_one_envelope_per_version", unique: true
    t.index ["contract_version_id"], name: "idx_on_contract_version_id_606f57aeb3"
    t.index ["created_by_id"], name: "index_jrc_backoffice_signature_deliveries_on_created_by_id"
    t.index ["signer_roster_id"], name: "index_jrc_backoffice_signature_deliveries_on_signer_roster_id"
    t.index ["transaction_id"], name: "bo_delivery_transaction", unique: true
  end

  create_table "jrc_backoffice_signature_delivery_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "delivery_id", null: false
    t.bigint "connection_id", null: false
    t.string "kind", null: false
    t.string "event_key", null: false
    t.string "external_id"
    t.text "source_snapshot", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_backoffice_signature_delivery_events_on_account_id"
    t.index ["connection_id", "external_id"], name: "bo_delivery_external_origin", unique: true, where: "(external_id IS NOT NULL)"
    t.index ["delivery_id", "event_key"], name: "bo_delivery_event_intent", unique: true
    t.index ["delivery_id"], name: "bo_delivery_dispatch_once", unique: true, where: "((kind)::text = 'dispatch_started'::text)"
    t.index ["delivery_id"], name: "bo_delivery_one_external_binding", unique: true, where: "(external_id IS NOT NULL)"
    t.index ["delivery_id"], name: "index_jrc_backoffice_signature_delivery_events_on_delivery_id"
    t.check_constraint "(kind::text = 'send_confirmed'::text) = (external_id IS NOT NULL)", name: "bo_delivery_confirmed_requires_envelope"
    t.check_constraint "kind::text = ANY (ARRAY['prepared'::character varying::text, 'dispatch_started'::character varying::text, 'send_confirmed'::character varying::text, 'send_uncertain'::character varying::text, 'send_rejected'::character varying::text, 'sender_blocked'::character varying::text, 'canceled_before_send'::character varying::text, 'completion_reported'::character varying::text, 'envelope_canceled'::character varying::text, 'envelope_declined'::character varying::text, 'reconciliation_started'::character varying::text, 'reconciliation_finished'::character varying::text])", name: "bo_delivery_event_kind"
  end

  create_table "jrc_backoffice_signature_integrations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id", null: false
    t.string "public_id", null: false
    t.string "environment", default: "demo", null: false
    t.string "integration_key", null: false
    t.string "impersonated_user_id", null: false
    t.string "external_account_id", null: false
    t.text "encrypted_credentials", null: false
    t.integer "revision", default: 1, null: false
    t.boolean "enabled", default: false, null: false
    t.datetime "authorization_checked_at"
    t.datetime "connect_checked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "provider", default: "docusign", null: false
    t.index ["account_id", "id"], name: "bo_signature_tenant_ref", unique: true
    t.index ["account_id"], name: "bo_signature_account", unique: true
    t.index ["created_by_id"], name: "index_jrc_backoffice_signature_integrations_on_created_by_id"
    t.index ["public_id"], name: "bo_signature_public_ref", unique: true
    t.check_constraint "environment::text = ANY (ARRAY['demo'::character varying::text, 'production'::character varying::text])", name: "bo_signature_environment"
    t.check_constraint "revision > 0", name: "bo_signature_revision"
  end

  create_table "jrc_backoffice_signature_notifications", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "integration_id", null: false
    t.integer "integration_revision", null: false
    t.string "body_sha256", null: false
    t.string "event_type", null: false
    t.string "envelope_id", null: false
    t.text "encrypted_payload", null: false
    t.string "state", default: "received", null: false
    t.datetime "provider_generated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "connection_id"
    t.index ["account_id", "envelope_id"], name: "bo_signature_notification_envelope"
    t.index ["account_id"], name: "index_jrc_backoffice_signature_notifications_on_account_id"
    t.index ["connection_id"], name: "index_jrc_backoffice_signature_notifications_on_connection_id"
    t.index ["integration_id", "integration_revision", "body_sha256"], name: "bo_signature_notification_dedup", unique: true
    t.index ["integration_id"], name: "index_jrc_backoffice_signature_notifications_on_integration_id"
    t.check_constraint "state::text = ANY (ARRAY['received'::character varying::text, 'processed'::character varying::text, 'ignored'::character varying::text, 'failed'::character varying::text])", name: "bo_signature_notification_state"
  end

  create_table "jrc_backoffice_signer_rosters", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contract_id", null: false
    t.bigint "backoffice_request_id", null: false
    t.bigint "created_by_id", null: false
    t.integer "revision", null: false
    t.string "customer_mode", null: false
    t.string "issuer_mode", null: false
    t.string "idempotency_key", null: false
    t.string "source_digest", null: false
    t.string "input_digest", null: false
    t.string "change_reason", limit: 2000, null: false
    t.text "source_snapshot", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "contract_id", "backoffice_request_id", "id"], name: "bo_signer_roster_origin", unique: true
    t.index ["account_id"], name: "index_jrc_backoffice_signer_rosters_on_account_id"
    t.index ["backoffice_request_id", "contract_id", "revision"], name: "bo_signer_roster_revision", unique: true
    t.index ["backoffice_request_id", "idempotency_key"], name: "bo_signer_roster_intent", unique: true
    t.index ["backoffice_request_id"], name: "index_jrc_backoffice_signer_rosters_on_backoffice_request_id"
    t.index ["contract_id"], name: "index_jrc_backoffice_signer_rosters_on_contract_id"
    t.index ["created_by_id"], name: "index_jrc_backoffice_signer_rosters_on_created_by_id"
    t.check_constraint "revision > 0 AND (customer_mode::text = ANY (ARRAY['single'::character varying::text, 'joint'::character varying::text])) AND (issuer_mode::text = ANY (ARRAY['single'::character varying::text, 'joint'::character varying::text]))", name: "bo_signer_roster_modes"
  end

  create_table "jrc_broker_connection_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "user_id"
    t.string "event_type", null: false
    t.string "event_key"
    t.string "status_before"
    t.string "status_after"
    t.string "correlation_id"
    t.datetime "occurred_at", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["account_id", "inbox_id", "event_key"], name: "jrc_connection_events_dedupe", unique: true
    t.index ["account_id", "inbox_id", "id"], name: "jrc_connection_events_history"
    t.index ["account_id"], name: "index_jrc_broker_connection_events_on_account_id"
    t.index ["inbox_id"], name: "index_jrc_broker_connection_events_on_inbox_id"
    t.index ["user_id"], name: "index_jrc_broker_connection_events_on_user_id"
  end

  create_table "jrc_broker_history_media", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "user_id"
    t.bigint "access_token_id"
    t.string "access_token_sha256", limit: 64, null: false
    t.bigint "message_id"
    t.bigint "receipt_id"
    t.bigint "blob_id", null: false
    t.uuid "organization_id", null: false
    t.uuid "integration_id", null: false
    t.uuid "instance_id", null: false
    t.uuid "history_account_identity", null: false
    t.uuid "reference_id", null: false
    t.integer "destination_revision", null: false
    t.jsonb "descriptor", null: false
    t.string "descriptor_hash", limit: 64, null: false
    t.string "state", default: "RESERVED", null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "next_attempt_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.string "last_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["access_token_id"], name: "index_jrc_broker_history_media_on_access_token_id"
    t.index ["account_id", "inbox_id", "integration_id", "history_account_identity", "reference_id"], name: "jrc_history_media_source_identity", unique: true
    t.index ["account_id"], name: "index_jrc_broker_history_media_on_account_id"
    t.index ["blob_id"], name: "index_jrc_broker_history_media_on_blob_id"
    t.index ["inbox_id"], name: "index_jrc_broker_history_media_on_inbox_id"
    t.index ["message_id"], name: "index_jrc_broker_history_media_on_message_id"
    t.index ["message_id"], name: "jrc_history_media_message", unique: true, where: "(message_id IS NOT NULL)"
    t.index ["next_attempt_at"], name: "jrc_history_media_pending", where: "((state)::text = 'ATTACH_PENDING'::text)"
    t.index ["receipt_id"], name: "index_jrc_broker_history_media_on_receipt_id"
    t.index ["user_id"], name: "index_jrc_broker_history_media_on_user_id"
    t.check_constraint "(state::text = ANY (ARRAY['RESERVED'::character varying::text, 'STORED'::character varying::text])) AND message_id IS NULL AND receipt_id IS NULL OR (state::text = ANY (ARRAY['ATTACH_PENDING'::character varying::text, 'READY'::character varying::text])) AND message_id IS NOT NULL AND receipt_id IS NOT NULL", name: "jrc_history_media_attachment"
    t.check_constraint "access_token_sha256::text ~ '^[a-f0-9]{64}$'::text", name: "jrc_history_media_token_fence"
    t.check_constraint "descriptor_hash::text ~ '^[a-f0-9]{64}$'::text AND destination_revision > 0 AND attempts >= 0", name: "jrc_history_media_descriptor"
    t.check_constraint "state::text = ANY (ARRAY['RESERVED'::character varying::text, 'STORED'::character varying::text, 'ATTACH_PENDING'::character varying::text, 'READY'::character varying::text])", name: "jrc_history_media_state"
  end

  create_table "jrc_broker_history_receipts", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "message_id"
    t.uuid "receipt_id", null: false
    t.uuid "organization_id", null: false
    t.uuid "integration_id", null: false
    t.uuid "history_account_identity", null: false
    t.uuid "source_id", null: false
    t.uuid "broker_conversation_id", null: false
    t.string "record_kind", null: false
    t.string "request_hash", limit: 64, null: false
    t.jsonb "recipient", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "inbox_id", "integration_id", "history_account_identity", "record_kind", "source_id"], name: "jrc_broker_history_fact_identity", unique: true
    t.index ["account_id", "message_id"], name: "jrc_broker_history_message_identity", unique: true, where: "(message_id IS NOT NULL)"
    t.index ["account_id"], name: "index_jrc_broker_history_receipts_on_account_id"
    t.index ["contact_id"], name: "index_jrc_broker_history_receipts_on_contact_id"
    t.index ["conversation_id"], name: "index_jrc_broker_history_receipts_on_conversation_id"
    t.index ["inbox_id"], name: "index_jrc_broker_history_receipts_on_inbox_id"
    t.index ["message_id"], name: "index_jrc_broker_history_receipts_on_message_id"
    t.index ["receipt_id"], name: "index_jrc_broker_history_receipts_on_receipt_id", unique: true
    t.check_constraint "record_kind::text = 'CHAT'::text AND message_id IS NULL OR record_kind::text = 'MESSAGE'::text AND message_id IS NOT NULL", name: "jrc_broker_history_receipt_kind"
    t.check_constraint "request_hash::text ~ '^[a-f0-9]{64}$'::text", name: "jrc_broker_history_hash"
  end

  create_table "jrc_broker_history_visibilities", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "revision", default: 0, null: false
    t.index ["account_id"], name: "index_jrc_broker_history_visibilities_on_account_id"
    t.index ["inbox_id"], name: "index_jrc_broker_history_visibilities_on_inbox_id", unique: true
  end

  create_table "jrc_broker_inbox_bindings", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.uuid "integration_id", null: false
    t.uuid "instance_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "connection_state", default: {}, null: false
    t.index ["account_id", "inbox_id"], name: "jrc_broker_binding_tenant_unique", unique: true
    t.index ["account_id", "integration_id"], name: "jrc_broker_connection_unique", unique: true
    t.index ["inbox_id"], name: "index_jrc_broker_inbox_bindings_on_inbox_id", unique: true
  end

  create_table "jrc_broker_inbox_grants", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "user_id", null: false
    t.boolean "can_pair", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "inbox_id", "user_id"], name: "jrc_broker_grant_unique", unique: true
  end

  create_table "jrc_broker_integrations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "broker_origin", null: false
    t.uuid "organization_id", null: false
    t.integer "destination_revision", null: false
    t.text "encrypted_control_key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_broker_integrations_on_account_id", unique: true
    t.index ["broker_origin", "organization_id"], name: "jrc_broker_remote_org_unique", unique: true
    t.check_constraint "destination_revision > 0", name: "jrc_broker_revision_positive"
  end

  create_table "jrc_broker_webhook_obligations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "message_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "binding_id", null: false
    t.string "integration_id", null: false
    t.string "instance_id", null: false
    t.text "url", null: false
    t.jsonb "payload", null: false
    t.uuid "delivery_id", default: -> { "gen_random_uuid()" }, null: false
    t.string "state", default: "pending", null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "available_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.uuid "lease_token"
    t.datetime "lease_until"
    t.string "last_error_code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_broker_webhook_obligations_on_account_id"
    t.index ["delivery_id"], name: "index_jrc_broker_webhook_obligations_on_delivery_id", unique: true
    t.index ["message_id"], name: "index_jrc_broker_webhook_obligations_on_message_id", unique: true
    t.index ["state", "available_at"], name: "idx_jrc_broker_obligations_due"
    t.check_constraint "(state::text = ANY (ARRAY['pending'::character varying::text, 'running'::character varying::text, 'delivered'::character varying::text, 'rejected'::character varying::text, 'failed'::character varying::text])) AND attempts >= 0", name: "jrc_broker_obligation_state"
  end

  create_table "jrc_campaign_blacklists", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "created_by_id"
    t.string "phone_number", null: false
    t.string "reason"
    t.string "source", default: "manual", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "phone_number"], name: "index_jrc_campaign_blacklists_on_account_id_and_phone_number", unique: true
    t.index ["account_id"], name: "index_jrc_campaign_blacklists_on_account_id"
    t.index ["created_by_id"], name: "index_jrc_campaign_blacklists_on_created_by_id"
  end

  create_table "jrc_campaign_consents", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "recorded_by_id", null: false
    t.string "phone_number", null: false
    t.text "evidence", null: false
    t.datetime "granted_at", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "purpose"
    t.bigint "supersedes_id"
    t.index ["account_id", "phone_number"], name: "index_jrc_campaign_consents_active_phone", unique: true, where: "(revoked_at IS NULL)"
    t.index ["account_id"], name: "index_jrc_campaign_consents_on_account_id"
    t.index ["recorded_by_id"], name: "index_jrc_campaign_consents_on_recorded_by_id"
    t.index ["supersedes_id"], name: "index_jrc_campaign_consents_on_supersedes_id", unique: true
  end

  create_table "jrc_campaign_deliveries", force: :cascade do |t|
    t.bigint "recipient_id", null: false
    t.bigint "step_id", null: false
    t.integer "inbox_id", null: false
    t.string "external_id"
    t.string "status", default: "queued", null: false
    t.datetime "sent_at"
    t.datetime "delivered_at"
    t.datetime "read_at"
    t.datetime "failed_at"
    t.text "error_message"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["external_id"], name: "index_jrc_campaign_deliveries_on_external_id", unique: true, where: "(external_id IS NOT NULL)"
    t.index ["inbox_id"], name: "index_jrc_campaign_deliveries_on_inbox_id"
    t.index ["recipient_id", "step_id"], name: "index_jrc_campaign_deliveries_on_recipient_id_and_step_id", unique: true
    t.index ["recipient_id"], name: "index_jrc_campaign_deliveries_on_recipient_id"
    t.index ["step_id"], name: "index_jrc_campaign_deliveries_on_step_id"
  end

  create_table "jrc_campaign_events", force: :cascade do |t|
    t.bigint "campaign_id", null: false
    t.bigint "execution_id"
    t.bigint "recipient_id"
    t.string "event_type", null: false
    t.jsonb "payload", default: {}, null: false
    t.datetime "occurred_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["campaign_id", "event_type"], name: "index_jrc_campaign_events_on_campaign_id_and_event_type"
    t.index ["campaign_id"], name: "index_jrc_campaign_events_on_campaign_id"
    t.index ["execution_id"], name: "index_jrc_campaign_events_on_execution_id"
    t.index ["recipient_id"], name: "index_jrc_campaign_events_on_recipient_id"
  end

  create_table "jrc_campaign_executions", force: :cascade do |t|
    t.bigint "campaign_id", null: false
    t.integer "run_number", default: 1, null: false
    t.string "status", default: "queued", null: false
    t.integer "total_count", default: 0, null: false
    t.integer "sent_count", default: 0, null: false
    t.integer "failed_count", default: 0, null: false
    t.integer "delivered_count", default: 0, null: false
    t.integer "read_count", default: 0, null: false
    t.integer "replied_count", default: 0, null: false
    t.datetime "started_at"
    t.datetime "completed_at"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["campaign_id", "run_number"], name: "index_jrc_campaign_executions_on_campaign_id_and_run_number", unique: true
    t.index ["campaign_id"], name: "index_jrc_campaign_executions_on_campaign_id"
  end

  create_table "jrc_campaign_inboxes", force: :cascade do |t|
    t.bigint "campaign_id", null: false
    t.integer "inbox_id", null: false
    t.integer "position", default: 0, null: false
    t.integer "weight", default: 1, null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["campaign_id", "inbox_id"], name: "index_jrc_campaign_inboxes_on_campaign_id_and_inbox_id", unique: true
    t.index ["campaign_id"], name: "index_jrc_campaign_inboxes_on_campaign_id"
    t.index ["inbox_id"], name: "index_jrc_campaign_inboxes_on_inbox_id"
  end

  create_table "jrc_campaign_media_assets", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "created_by_id"
    t.string "kind"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_campaign_media_assets_on_account_id"
    t.index ["created_by_id"], name: "index_jrc_campaign_media_assets_on_created_by_id"
  end

  create_table "jrc_campaign_recipients", force: :cascade do |t|
    t.bigint "campaign_id", null: false
    t.bigint "execution_id", null: false
    t.integer "contact_id"
    t.integer "inbox_id"
    t.integer "conversation_id"
    t.string "name"
    t.string "phone_number"
    t.string "source", default: "contact", null: false
    t.string "status", default: "queued", null: false
    t.datetime "scheduled_at"
    t.datetime "sent_at"
    t.datetime "delivered_at"
    t.datetime "read_at"
    t.datetime "replied_at"
    t.datetime "failed_at"
    t.text "error_message"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email"
    t.string "destination", null: false
    t.index ["campaign_id", "email"], name: "index_jrc_campaign_recipients_on_campaign_id_and_email"
    t.index ["campaign_id", "phone_number"], name: "index_jrc_campaign_recipients_on_campaign_id_and_phone_number"
    t.index ["campaign_id"], name: "index_jrc_campaign_recipients_on_campaign_id"
    t.index ["contact_id"], name: "index_jrc_campaign_recipients_on_contact_id"
    t.index ["conversation_id"], name: "index_jrc_campaign_recipients_on_conversation_id"
    t.index ["execution_id", "email"], name: "index_jrc_campaign_recipients_on_execution_id_and_email", unique: true, where: "(email IS NOT NULL)"
    t.index ["execution_id", "phone_number"], name: "index_jrc_campaign_recipients_on_execution_id_and_phone_number", unique: true, where: "(phone_number IS NOT NULL)"
    t.index ["execution_id", "status"], name: "index_jrc_campaign_recipients_on_execution_id_and_status"
    t.index ["execution_id"], name: "index_jrc_campaign_recipients_on_execution_id"
    t.index ["inbox_id"], name: "index_jrc_campaign_recipients_on_inbox_id"
  end

  create_table "jrc_campaign_sanitized_entries", force: :cascade do |t|
    t.bigint "sanitized_list_id", null: false
    t.string "name"
    t.string "phone_number"
    t.string "normalized_phone"
    t.string "status", default: "valid", null: false
    t.string "reason"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "email"
    t.string "normalized_email"
    t.index ["sanitized_list_id", "normalized_email"], name: "idx_jrc_sanitized_entries_list_email"
    t.index ["sanitized_list_id", "normalized_phone"], name: "idx_on_sanitized_list_id_normalized_phone_b94ac446e9"
    t.index ["sanitized_list_id", "status"], name: "idx_on_sanitized_list_id_status_b19511a848"
    t.index ["sanitized_list_id"], name: "index_jrc_campaign_sanitized_entries_on_sanitized_list_id"
  end

  create_table "jrc_campaign_sanitized_lists", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "created_by_id"
    t.string "name", null: false
    t.jsonb "stats", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_campaign_sanitized_lists_on_account_id"
    t.index ["created_by_id"], name: "index_jrc_campaign_sanitized_lists_on_created_by_id"
  end

  create_table "jrc_campaign_steps", force: :cascade do |t|
    t.bigint "campaign_id", null: false
    t.integer "position", default: 0, null: false
    t.string "kind", default: "text", null: false
    t.text "body", default: "", null: false
    t.string "media_url"
    t.string "file_name"
    t.string "template_name"
    t.string "template_namespace"
    t.string "template_language"
    t.jsonb "template_params", default: {}, null: false
    t.jsonb "inbox_overrides", default: {}, null: false
    t.integer "delay_after_seconds", default: 0, null: false
    t.boolean "only_if_no_reply", default: false, null: false
    t.integer "follow_up_after_hours"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "subject"
    t.bigint "media_asset_id"
    t.index ["campaign_id", "position"], name: "index_jrc_campaign_steps_on_campaign_id_and_position"
    t.index ["campaign_id"], name: "index_jrc_campaign_steps_on_campaign_id"
    t.index ["media_asset_id"], name: "index_jrc_campaign_steps_on_media_asset_id"
  end

  create_table "jrc_campaign_test_authorizations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "recorded_by_id", null: false
    t.bigint "test_delivery_id"
    t.string "phone_number", null: false
    t.text "evidence", null: false
    t.jsonb "connector_snapshot", default: {}, null: false
    t.datetime "granted_at", null: false
    t.datetime "consumed_at"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "inbox_id", "phone_number"], name: "idx_jrc_test_authorization_available", unique: true, where: "((consumed_at IS NULL) AND (revoked_at IS NULL))"
    t.index ["account_id"], name: "index_jrc_campaign_test_authorizations_on_account_id"
    t.index ["inbox_id"], name: "index_jrc_campaign_test_authorizations_on_inbox_id"
    t.index ["recorded_by_id"], name: "index_jrc_campaign_test_authorizations_on_recorded_by_id"
    t.index ["test_delivery_id"], name: "index_jrc_campaign_test_authorizations_on_test_delivery_id", unique: true
  end

  create_table "jrc_campaign_test_deliveries", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "requested_by_id", null: false
    t.string "idempotency_key", null: false
    t.string "payload_digest", null: false
    t.string "status", default: "sending", null: false
    t.string "phone_number", null: false
    t.string "external_id"
    t.text "error_message"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "idempotency_key"], name: "idx_jrc_campaign_test_idempotency", unique: true
    t.index ["account_id"], name: "index_jrc_campaign_test_deliveries_on_account_id"
    t.index ["inbox_id"], name: "index_jrc_campaign_test_deliveries_on_inbox_id"
    t.index ["requested_by_id"], name: "index_jrc_campaign_test_deliveries_on_requested_by_id"
  end

  create_table "jrc_campaigns", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id"
    t.bigint "created_by_id"
    t.string "name", null: false
    t.string "status", default: "draft", null: false
    t.string "trigger_type", default: "manual", null: false
    t.datetime "scheduled_at"
    t.string "audience_type", default: "all_contacts", null: false
    t.jsonb "audience_config", default: {}, null: false
    t.text "message_body", default: "", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "started_at"
    t.datetime "paused_at"
    t.datetime "completed_at"
    t.integer "estimated_recipients", default: 0, null: false
    t.integer "sent_count", default: 0, null: false
    t.integer "failed_count", default: 0, null: false
    t.integer "replied_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "rotation_mode", default: "round_robin", null: false
    t.integer "delay_min_seconds", default: 5, null: false
    t.integer "delay_max_seconds", default: 20, null: false
    t.jsonb "sending_window", default: {"end" => "18:00", "days" => [1, 2, 3, 4, 5], "start" => "08:00"}, null: false
    t.string "conversation_mode", default: "reply_only", null: false
    t.jsonb "recurrence_config", default: {}, null: false
    t.jsonb "follow_up_config", default: {}, null: false
    t.integer "delivered_count", default: 0, null: false
    t.integer "read_count", default: 0, null: false
    t.integer "clicked_count", default: 0, null: false
    t.datetime "last_execution_at"
    t.text "last_error"
    t.jsonb "review_snapshot"
    t.string "review_digest"
    t.string "approved_digest"
    t.datetime "approved_at"
    t.datetime "approval_expires_at"
    t.bigint "approved_by_id"
    t.string "delivery_channel", default: "whatsapp", null: false
    t.index ["account_id", "delivery_channel"], name: "index_jrc_campaigns_on_account_id_and_delivery_channel"
    t.index ["account_id", "scheduled_at"], name: "index_jrc_campaigns_on_account_id_and_scheduled_at"
    t.index ["account_id", "status"], name: "index_jrc_campaigns_on_account_id_and_status"
    t.index ["account_id"], name: "index_jrc_campaigns_on_account_id"
    t.index ["approved_by_id"], name: "index_jrc_campaigns_on_approved_by_id"
    t.index ["created_by_id"], name: "index_jrc_campaigns_on_created_by_id"
    t.index ["inbox_id"], name: "index_jrc_campaigns_on_inbox_id"
  end

  create_table "jrc_contact_center_access_grants", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "account_user_id"
    t.bigint "team_id"
    t.boolean "eligible", default: false, null: false
    t.text "allowed", default: [], null: false, array: true
    t.text "denied", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_contact_center_access_grants_on_account_id"
    t.index ["account_user_id"], name: "index_jrc_contact_center_access_grants_on_account_user_id", unique: true
    t.index ["team_id"], name: "index_jrc_contact_center_access_grants_on_team_id", unique: true
    t.check_constraint "(account_user_id IS NULL) <> (team_id IS NULL)", name: "cc_access_one_subject"
    t.check_constraint "allowed <@ ARRAY['jrc_contact_center_view'::text, 'jrc_contact_center_operate'::text, 'jrc_contact_center_supervise'::text, 'jrc_contact_center_configure'::text, 'jrc_contact_center_reports'::text, 'jrc_contact_center_administer'::text, 'jrc_contact_center_monitor'::text, 'jrc_contact_center_recordings_view'::text, 'jrc_contact_center_recordings_listen'::text, 'jrc_contact_center_recordings_download'::text, 'jrc_contact_center_publish'::text, 'jrc_contact_center_approve'::text, 'jrc_contact_center_audit'::text, 'jrc_contact_center_quality_review'::text, 'jrc_contact_center_recordings_share'::text]", name: "cc_access_allowed_known"
    t.check_constraint "denied <@ ARRAY['jrc_contact_center_view'::text, 'jrc_contact_center_operate'::text, 'jrc_contact_center_supervise'::text, 'jrc_contact_center_configure'::text, 'jrc_contact_center_reports'::text, 'jrc_contact_center_administer'::text, 'jrc_contact_center_monitor'::text, 'jrc_contact_center_recordings_view'::text, 'jrc_contact_center_recordings_listen'::text, 'jrc_contact_center_recordings_download'::text, 'jrc_contact_center_publish'::text, 'jrc_contact_center_approve'::text, 'jrc_contact_center_audit'::text, 'jrc_contact_center_quality_review'::text, 'jrc_contact_center_recordings_share'::text]", name: "cc_access_denied_known"
    t.check_constraint "team_id IS NULL OR NOT eligible AND denied = '{}'::text[]", name: "cc_access_team_allow_only"
  end

  create_table "jrc_contact_center_acw_form_templates", comment: "jrc_cc_acw_forms_v1:2c22e6706f688b25c9400eaf97b1f3adb73b1639a5e0360b36fcc309677b209b", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.jsonb "scope_snapshot", null: false
    t.datetime "created_at", null: false
    t.index ["account_id"], name: "index_jrc_contact_center_acw_form_templates_on_account_id"
    t.index ["id", "account_id"], name: "cc_acw_form_account_key", unique: true
    t.check_constraint "jsonb_typeof(scope_snapshot) = 'object'::text", name: "cc_acw_form_scope_object"
  end

  create_table "jrc_contact_center_acw_form_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "acw_form_template_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.integer "revision", null: false
    t.string "name", limit: 160, null: false
    t.string "description", limit: 1000, default: "", null: false
    t.string "status", limit: 16, null: false
    t.uuid "request_id", null: false
    t.jsonb "definition", null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "acw_form_template_id", "revision"], name: "cc_acw_form_revision_key", unique: true
    t.index ["account_id", "request_id"], name: "cc_acw_form_request_key", unique: true
    t.index ["account_id"], name: "index_jrc_contact_center_acw_form_versions_on_account_id"
    t.check_constraint "integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_acw_form_version_digest"
    t.check_constraint "jsonb_typeof(definition) = 'object'::text AND octet_length(definition::text) <= 270336 AND definition ? 'fields'::text AND jsonb_typeof(definition -> 'fields'::text) = 'array'::text AND jsonb_array_length(definition -> 'fields'::text) >= 1 AND jsonb_array_length(definition -> 'fields'::text) <= 50 AND (definition - 'fields'::text) = '{}'::jsonb", name: "cc_acw_form_definition_object"
    t.check_constraint "revision > 0 AND btrim(name::text) <> ''::text AND (status::text = ANY (ARRAY['active'::text, 'archived'::text]))", name: "cc_acw_form_version_state"
  end

  create_table "jrc_contact_center_agent_state_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "account_user_id", null: false
    t.bigint "queue_id"
    t.string "external_event_id"
    t.string "state", null: false
    t.string "reason_code"
    t.string "source", default: "jrc_pabx", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "account_user_id", "started_at"], name: "jrc_cc_agent_state_history"
    t.index ["account_id", "external_event_id"], name: "jrc_cc_agent_state_external", unique: true, where: "(external_event_id IS NOT NULL)"
    t.index ["account_id", "id"], name: "jrc_cc_agent_states_ref", unique: true
    t.check_constraint "state::text = ANY (ARRAY['offline'::character varying::text, 'available'::character varying::text, 'busy'::character varying::text, 'ringing'::character varying::text, 'in_call'::character varying::text, 'acw'::character varying::text, 'paused'::character varying::text, 'unavailable'::character varying::text])", name: "jrc_cc_agent_state"
  end

  create_table "jrc_contact_center_audio_assets", comment: "jrc_cc_audio_files_v1:e7d413e092256bcccd2a638752060bf5b3d0237af700b8ef2b8d47041490c28f", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "folder_id"
    t.string "name", limit: 120, null: false
    t.text "description"
    t.string "purpose", limit: 160
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "id"], name: "cc_audio_asset_origin_key", unique: true
    t.index ["account_id"], name: "index_jrc_contact_center_audio_assets_on_account_id"
    t.index ["unit_id", "folder_id", "id"], name: "cc_audio_asset_folder_list"
    t.check_constraint "description IS NULL OR length(description) <= 1000", name: "cc_audio_asset_description"
    t.check_constraint "length(btrim(name::text)) > 0 AND name::text = btrim(name::text)", name: "cc_audio_asset_name"
    t.check_constraint "lock_version >= 0", name: "cc_audio_asset_revision"
  end

  create_table "jrc_contact_center_audio_catalog_retirements", comment: "jrc_cc_audio_catalog_retirement_v1:68423558747b34b6f4e0705461bfdee8c0b7da0d5d92ee6e9e73879d4a7b1769", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "audio_asset_id", null: false
    t.bigint "created_by_id", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "id"], name: "cc_audio_catalog_retirement_scope"
    t.index ["audio_asset_id"], name: "cc_audio_catalog_retirement_once", unique: true
  end

  create_table "jrc_contact_center_audio_folders", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "parent_id"
    t.string "name", limit: 120, null: false
    t.text "description"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "unit_id, COALESCE(parent_id, (0)::bigint), lower((name)::text)", name: "cc_audio_folder_sibling_name", unique: true
    t.index ["account_id", "unit_id", "id"], name: "cc_audio_folder_origin_key", unique: true
    t.index ["account_id"], name: "index_jrc_contact_center_audio_folders_on_account_id"
    t.check_constraint "length(btrim(name::text)) > 0 AND name::text = btrim(name::text)", name: "cc_audio_folder_name"
    t.check_constraint "lock_version >= 0", name: "cc_audio_folder_revision"
    t.check_constraint "parent_id IS NULL OR parent_id <> id", name: "cc_audio_folder_not_self"
  end

  create_table "jrc_contact_center_audio_inspections", comment: "jrc_cc_audio_inspections_v1:131cb27db33407e2c130176e772e21749c265b673a5019b2c9720a9422875a59", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "audio_version_id", null: false
    t.bigint "source_blob_id", null: false
    t.bigint "created_by_id", null: false
    t.integer "attempt", null: false
    t.string "idempotency_key", limit: 100, null: false
    t.string "input_digest", limit: 64, null: false
    t.string "expected_sha256", limit: 64, null: false
    t.string "observed_sha256", limit: 64
    t.string "state", limit: 30, null: false
    t.string "probe_state", limit: 30, null: false
    t.string "scanner_adapter", limit: 50, null: false
    t.string "decoder_version", limit: 200
    t.jsonb "metadata", default: {}, null: false
    t.datetime "observed_at", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "created_by_id", "idempotency_key"], name: "cc_audio_inspection_request", unique: true
    t.index ["account_id", "unit_id", "id"], name: "cc_audio_inspection_origin_key", unique: true
    t.index ["account_id"], name: "index_jrc_contact_center_audio_inspections_on_account_id"
    t.index ["audio_version_id", "attempt"], name: "cc_audio_inspection_sequence", unique: true
    t.index ["created_by_id"], name: "cc_audio_inspection_author"
    t.index ["source_blob_id"], name: "cc_audio_inspection_blob"
    t.check_constraint "attempt > 0", name: "cc_audio_inspection_attempt"
    t.check_constraint "expected_sha256::text ~ '^[0-9a-f]{64}$'::text AND input_digest::text ~ '^[0-9a-f]{64}$'::text", name: "cc_audio_inspection_sha"
    t.check_constraint "idempotency_key::text ~ '^[A-Za-z0-9_-]{16,100}$'::text", name: "cc_audio_inspection_idempotency"
    t.check_constraint "jsonb_typeof(metadata) = 'object'::text", name: "cc_audio_inspection_metadata_object"
    t.check_constraint "observed_sha256 IS NULL OR observed_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_audio_inspection_observed_sha"
    t.check_constraint "probe_state::text = 'not_run'::text OR state::text = 'clean'::text", name: "cc_audio_inspection_probe_requires_scan"
    t.check_constraint "probe_state::text = 'valid'::text OR metadata = '{}'::jsonb AND decoder_version IS NULL", name: "cc_audio_inspection_metadata_state"
    t.check_constraint "probe_state::text = ANY (ARRAY['not_run'::text, 'valid'::text, 'invalid'::text, 'unavailable'::text])", name: "cc_audio_inspection_probe_state"
    t.check_constraint "scanner_adapter::text = 'clamav-instream-v1'::text", name: "cc_audio_inspection_adapter"
    t.check_constraint "state::text <> 'clean'::text OR observed_sha256 IS NOT NULL AND observed_sha256::text = expected_sha256::text", name: "cc_audio_inspection_clean_sha"
    t.check_constraint "state::text = ANY (ARRAY['clean'::text, 'infected'::text, 'unavailable'::text, 'checksum_mismatch'::text])", name: "cc_audio_inspection_state"
  end

  create_table "jrc_contact_center_audio_synthesis_requests", comment: "jrc_cc_audio_synthesis_v1:c63007f592911a2c052438f9c82625dc019bfa7e6d6702db7a02f061782d26f2", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "actor_user_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "provider_id", null: false
    t.string "idempotency_key", limit: 100, null: false
    t.string "input_digest", limit: 64, null: false
    t.string "configuration_fingerprint", limit: 64, null: false
    t.jsonb "input_parameters", null: false
    t.jsonb "configuration", null: false
    t.jsonb "scope_snapshot", null: false
    t.string "state", limit: 20, default: "processing", null: false
    t.bigint "blob_id"
    t.bigint "byte_size"
    t.bigint "saved_version_id"
    t.string "output_sha256", limit: 64
    t.jsonb "provenance", default: {}, null: false
    t.jsonb "observation", default: {}, null: false
    t.string "result_code", limit: 80
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "actor_user_id", "idempotency_key"], name: "cc_synthesis_request_once", unique: true
    t.index ["account_id", "unit_id", "id"], name: "cc_synthesis_request_origin", unique: true
    t.index ["blob_id"], name: "cc_synthesis_request_blob", unique: true
    t.index ["saved_version_id"], name: "cc_synthesis_saved_version", unique: true
    t.check_constraint "(state::text <> 'ready'::text OR blob_id IS NOT NULL) AND (state::text = 'ready'::text OR blob_id IS NULL) AND (state::text <> 'saved'::text OR saved_version_id IS NOT NULL) AND (state::text = 'saved'::text OR saved_version_id IS NULL)", name: "cc_synthesis_state_references"
    t.check_constraint "(state::text <> ALL (ARRAY['ready'::text, 'saved'::text])) OR byte_size > 0 AND output_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_synthesis_output"
    t.check_constraint "COALESCE((scope_snapshot ->> 'account_id'::text) = account_id::text AND (scope_snapshot ->> 'unit_id'::text) = unit_id::text, false)", name: "cc_synthesis_corporate_origin"
    t.check_constraint "idempotency_key::text ~ '^[A-Za-z0-9_-]{16,100}$'::text AND lock_version >= 0", name: "cc_synthesis_request_key"
    t.check_constraint "input_digest::text ~ '^[0-9a-f]{64}$'::text AND configuration_fingerprint::text ~ '^[0-9a-f]{64}$'::text", name: "cc_synthesis_input_sha"
    t.check_constraint "jsonb_typeof(input_parameters) = 'object'::text AND jsonb_typeof(configuration) = 'object'::text AND jsonb_typeof(scope_snapshot) = 'object'::text AND jsonb_typeof(provenance) = 'object'::text AND jsonb_typeof(observation) = 'object'::text", name: "cc_synthesis_objects"
    t.check_constraint "state::text = ANY (ARRAY['processing'::text, 'ready'::text, 'saved'::text, 'failed'::text, 'uncertain'::text, 'cancelled'::text])", name: "cc_synthesis_state"
  end

  create_table "jrc_contact_center_audio_synthesis_versions", comment: "jrc_cc_audio_synthesis_v1:c63007f592911a2c052438f9c82625dc019bfa7e6d6702db7a02f061782d26f2", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "audio_synthesis_request_id", null: false
    t.bigint "audio_version_id", null: false
    t.bigint "copied_from_version_id"
    t.datetime "created_at", null: false
    t.index ["audio_synthesis_request_id"], name: "cc_synthesis_version_request"
    t.index ["audio_version_id"], name: "cc_synthesis_version_once", unique: true
  end

  create_table "jrc_contact_center_audio_versions", comment: "jrc_cc_audio_files_v1:e7d413e092256bcccd2a638752060bf5b3d0237af700b8ef2b8d47041490c28f", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "audio_asset_id", null: false
    t.bigint "blob_id", null: false
    t.bigint "created_by_id", null: false
    t.integer "number", null: false
    t.string "source_kind", limit: 30, null: false
    t.string "idempotency_key", limit: 100, null: false
    t.string "input_digest", limit: 64, null: false
    t.datetime "created_at", null: false
    t.string "file_name", limit: 255, null: false
    t.string "content_type", limit: 100, null: false
    t.bigint "byte_size", null: false
    t.string "sha256", limit: 64, null: false
    t.index ["account_id", "unit_id", "created_by_id", "idempotency_key"], name: "cc_audio_version_request", unique: true
    t.index ["account_id", "unit_id", "id"], name: "cc_audio_version_origin_key", unique: true
    t.index ["account_id"], name: "index_jrc_contact_center_audio_versions_on_account_id"
    t.index ["audio_asset_id", "number"], name: "cc_audio_version_sequence", unique: true
    t.index ["blob_id"], name: "cc_audio_version_blob", unique: true
    t.index ["created_by_id"], name: "cc_audio_version_author"
    t.check_constraint "(source_kind::text = ANY (ARRAY['user_upload'::text, 'browser_capture'::text, 'nico_synthesis'::text])) AND (content_type::text = ANY (ARRAY['audio/mpeg'::text, 'audio/wav'::text, 'audio/ogg'::text, 'audio/mp4'::text, 'audio/webm'::text]))", name: "cc_audio_version_type"
    t.check_constraint "byte_size > 0", name: "cc_audio_version_size"
    t.check_constraint "idempotency_key::text ~ '^[A-Za-z0-9_-]{16,100}$'::text", name: "cc_audio_version_idempotency"
    t.check_constraint "length(file_name::text) > 0 AND POSITION((chr(13)) IN (file_name)) = 0 AND POSITION((chr(10)) IN (file_name)) = 0", name: "cc_audio_version_filename"
    t.check_constraint "number > 0", name: "cc_audio_version_number"
    t.check_constraint "sha256::text ~ '^[0-9a-f]{64}$'::text AND input_digest::text ~ '^[0-9a-f]{64}$'::text", name: "cc_audio_version_sha"
  end

  create_table "jrc_contact_center_call_legs", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "call_session_id", null: false
    t.bigint "parent_leg_id"
    t.bigint "queue_id"
    t.bigint "account_user_id"
    t.string "external_leg_id"
    t.string "direction", null: false
    t.string "status", default: "created", null: false
    t.datetime "started_at", null: false
    t.datetime "answered_at"
    t.datetime "ended_at"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "ending_action_scope_version_id"
    t.datetime "ending_action_captured_started_at"
    t.index ["account_id", "call_session_id", "started_at"], name: "jrc_cc_leg_journey"
    t.index ["account_id", "external_leg_id"], name: "jrc_cc_leg_external", unique: true, where: "(external_leg_id IS NOT NULL)"
    t.index ["account_id", "id"], name: "jrc_cc_legs_ref", unique: true
    t.index ["ending_action_scope_version_id"], name: "cc_ending_execution_leg_scope"
    t.check_constraint "direction::text = ANY (ARRAY['inbound'::character varying::text, 'outbound'::character varying::text, 'internal'::character varying::text])", name: "jrc_cc_leg_direction"
    t.check_constraint "ending_action_scope_version_id IS NULL AND ending_action_captured_started_at IS NULL OR ending_action_scope_version_id IS NOT NULL AND ending_action_captured_started_at IS NOT NULL", name: "cc_ending_execution_leg_capture"
    t.check_constraint "status::text = ANY (ARRAY['created'::character varying::text, 'ringing'::character varying::text, 'queued'::character varying::text, 'connected'::character varying::text, 'held'::character varying::text, 'transferred'::character varying::text, 'ended'::character varying::text, 'failed'::character varying::text])", name: "jrc_cc_leg_status"
  end

  create_table "jrc_contact_center_call_observations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "call_session_id", null: false
    t.bigint "author_user_id"
    t.integer "call_version", null: false
    t.text "text", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "call_session_id", "call_version"], name: "jrc_cc_observation_once", unique: true
    t.index ["account_id", "call_session_id", "id"], name: "jrc_cc_observation_page"
    t.check_constraint "call_version >= 0", name: "jrc_cc_observation_version"
    t.check_constraint "char_length(text) <= 1000", name: "jrc_cc_observation_length"
  end

  create_table "jrc_contact_center_call_sessions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "provider", default: "jrc_pabx", null: false
    t.string "external_session_id"
    t.string "correlation_id", null: false
    t.string "direction", null: false
    t.string "status", default: "created", null: false
    t.string "ani"
    t.string "dnis"
    t.integer "contact_id"
    t.bigint "company_id"
    t.bigint "current_unit_id"
    t.bigint "current_queue_id"
    t.datetime "started_at", null: false
    t.datetime "answered_at"
    t.datetime "ended_at"
    t.jsonb "metadata", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "ending_reason_version_id"
    t.datetime "ending_reason_captured_started_at"
    t.index ["account_id", "correlation_id"], name: "jrc_cc_session_correlation", unique: true
    t.index ["account_id", "id"], name: "jrc_cc_sessions_ref", unique: true
    t.index ["account_id", "provider", "external_session_id"], name: "jrc_cc_session_external", unique: true, where: "(external_session_id IS NOT NULL)"
    t.index ["account_id", "status", "started_at"], name: "jrc_cc_session_live"
    t.index ["ending_reason_version_id"], name: "cc_ending_reason_call_version"
    t.check_constraint "direction::text = ANY (ARRAY['inbound'::character varying::text, 'outbound'::character varying::text])", name: "jrc_cc_session_direction"
    t.check_constraint "ending_reason_version_id IS NULL AND ending_reason_captured_started_at IS NULL OR ending_reason_version_id IS NOT NULL AND ending_reason_captured_started_at IS NOT NULL", name: "cc_ending_reason_call_capture"
    t.check_constraint "status::text = ANY (ARRAY['created'::character varying::text, 'ringing'::character varying::text, 'queued'::character varying::text, 'connected'::character varying::text, 'held'::character varying::text, 'transferring'::character varying::text, 'ended'::character varying::text, 'failed'::character varying::text])", name: "jrc_cc_session_status"
  end

  create_table "jrc_contact_center_callbacks", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "call_session_id"
    t.bigint "case_id"
    t.integer "contact_id"
    t.bigint "queue_id"
    t.bigint "owner_account_user_id"
    t.string "target_phone"
    t.string "consent_channel"
    t.string "idempotency_key", null: false
    t.string "state", default: "scheduled", null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "scheduled_at", null: false
    t.datetime "completed_at"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_cc_callbacks_ref", unique: true
    t.index ["account_id", "idempotency_key"], name: "jrc_cc_callback_once", unique: true
    t.index ["account_id", "state", "scheduled_at"], name: "jrc_cc_callback_schedule"
    t.check_constraint "contact_id IS NOT NULL OR target_phone IS NOT NULL", name: "jrc_cc_callback_target"
    t.check_constraint "state::text = ANY (ARRAY['scheduled'::character varying::text, 'in_progress'::character varying::text, 'completed'::character varying::text, 'failed'::character varying::text, 'canceled'::character varying::text])", name: "jrc_cc_callback_state"
  end

  create_table "jrc_contact_center_case_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "case_id", null: false
    t.bigint "actor_account_user_id"
    t.string "event_type", null: false
    t.datetime "occurred_at", null: false
    t.jsonb "data", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "case_id", "occurred_at"], name: "jrc_cc_case_timeline"
    t.index ["account_id", "id"], name: "jrc_cc_case_events_ref", unique: true
  end

  create_table "jrc_contact_center_cases", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "protocol", null: false
    t.integer "contact_id"
    t.bigint "company_id"
    t.bigint "call_session_id"
    t.bigint "owner_account_user_id"
    t.bigint "unit_id"
    t.bigint "queue_id"
    t.string "channel", default: "voice", null: false
    t.string "category", null: false
    t.string "subcategory"
    t.string "priority", default: "normal", null: false
    t.string "status", default: "open", null: false
    t.datetime "due_at"
    t.string "summary", null: false
    t.text "details"
    t.jsonb "metadata", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_cc_cases_ref", unique: true
    t.index ["account_id", "protocol"], name: "jrc_cc_case_protocol", unique: true
    t.index ["account_id", "status", "due_at"], name: "jrc_cc_case_queue"
    t.check_constraint "priority::text = ANY (ARRAY['low'::character varying::text, 'normal'::character varying::text, 'high'::character varying::text, 'urgent'::character varying::text])", name: "jrc_cc_case_priority"
    t.check_constraint "status::text = ANY (ARRAY['open'::character varying::text, 'in_progress'::character varying::text, 'waiting'::character varying::text, 'resolved'::character varying::text, 'closed'::character varying::text, 'canceled'::character varying::text])", name: "jrc_cc_case_status"
  end

  create_table "jrc_contact_center_commands", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "call_session_id"
    t.bigint "actor_account_user_id", null: false
    t.string "command_id", null: false
    t.string "action", null: false
    t.string "status", default: "requested", null: false
    t.integer "expected_state_version"
    t.string "reason_code"
    t.datetime "requested_at", null: false
    t.datetime "completed_at"
    t.jsonb "parameters", default: {}, null: false
    t.jsonb "response", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "command_id"], name: "jrc_cc_command_once", unique: true
    t.index ["account_id", "id"], name: "jrc_cc_commands_ref", unique: true
    t.index ["account_id", "status", "requested_at"], name: "jrc_cc_command_pending"
    t.check_constraint "status::text = ANY (ARRAY['requested'::character varying::text, 'accepted_by_gateway'::character varying::text, 'confirmed_by_pabx'::character varying::text, 'rejected'::character varying::text, 'unknown'::character varying::text])", name: "jrc_cc_command_status"
  end

  create_table "jrc_contact_center_daily_facts", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.date "fact_date", null: false
    t.bigint "unit_id"
    t.bigint "queue_id"
    t.bigint "account_user_id"
    t.string "direction", default: "inbound", null: false
    t.integer "offered_count", default: 0, null: false
    t.integer "answered_count", default: 0, null: false
    t.integer "abandoned_count", default: 0, null: false
    t.integer "transferred_count", default: 0, null: false
    t.integer "fallback_count", default: 0, null: false
    t.bigint "wait_seconds", default: 0, null: false
    t.bigint "talk_seconds", default: 0, null: false
    t.bigint "hold_seconds", default: 0, null: false
    t.bigint "acw_seconds", default: 0, null: false
    t.jsonb "data", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "fact_date", "unit_id", "queue_id", "account_user_id", "direction"], name: "jrc_cc_daily_fact_dimension", unique: true, nulls_not_distinct: true
    t.index ["account_id", "id"], name: "jrc_cc_daily_facts_ref", unique: true
    t.check_constraint "direction::text = ANY (ARRAY['inbound'::character varying::text, 'outbound'::character varying::text, 'mixed'::character varying::text])", name: "jrc_cc_daily_fact_direction"
    t.check_constraint "offered_count >= 0 AND answered_count >= 0 AND abandoned_count >= 0 AND transferred_count >= 0 AND fallback_count >= 0", name: "jrc_cc_daily_fact_counts"
  end

  create_table "jrc_contact_center_deferred_pause_requests", comment: "jrc_cc_deferred_pause_v1:8741b9ab0234104dec7d5b7f4d9d8abcb975a85dfc4daad6162ad5a90a8d5c21", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.uuid "request_id", null: false
    t.string "request_digest", limit: 64, null: false
    t.string "catalog_revision", limit: 64, null: false
    t.string "reason_code", limit: 100, null: false
    t.string "reason_label", limit: 255, null: false
    t.bigint "queue_id"
    t.string "justification", limit: 1000, default: "", null: false
    t.string "state", limit: 16, null: false
    t.string "failure_code", limit: 64
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "account_user_id", "id"], name: "cc_deferred_pause_member_key"
    t.index ["account_id", "account_user_id"], name: "cc_deferred_pause_active_key", unique: true, where: "((state)::text = ANY (ARRAY['pending'::text, 'blocked'::text]))"
    t.index ["account_id", "request_id"], name: "cc_deferred_pause_request_key", unique: true
    t.index ["account_id"], name: "index_jrc_contact_center_deferred_pause_requests_on_account_id"
    t.check_constraint "(state::text = ANY (ARRAY['pending'::text, 'blocked'::text])) = (finished_at IS NULL) AND (state::text = 'blocked'::text) = (failure_code IS NOT NULL)", name: "cc_deferred_pause_terminal"
    t.check_constraint "failure_code IS NULL OR (failure_code::text = ANY (ARRAY['access_revoked'::text, 'pause_catalog_changed'::text, 'queue_membership_missing'::text, 'pause_request_review_required'::text]))", name: "cc_deferred_pause_failure"
    t.check_constraint "request_digest::text ~ '^[0-9a-f]{64}$'::text AND catalog_revision::text ~ '^[0-9a-f]{64}$'::text AND btrim(reason_code::text) <> ''::text AND btrim(reason_label::text) <> ''::text", name: "cc_deferred_pause_identity"
    t.check_constraint "state::text = ANY (ARRAY['pending'::text, 'blocked'::text, 'applied'::text, 'cancelled'::text])", name: "cc_deferred_pause_state"
  end

  create_table "jrc_contact_center_ending_action_attempt_outcomes", comment: "jrc_cc_ending_attempt_history_v1:ce8a3a5822ea95137809126a71d82552f71ef9b1544cce03ba6d7ec138cae479", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "attempt_id", null: false
    t.bigint "execution_id"
    t.string "outcome", limit: 50, null: false
    t.string "result_code", limit: 50, null: false
    t.datetime "created_at", null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.index ["account_id", "attempt_id"], name: "cc_ending_attempt_one_outcome", unique: true
    t.check_constraint "account_id > 0 AND attempt_id > 0", name: "cc_ending_outcome_identity"
    t.check_constraint "integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_ending_outcome_digest"
    t.check_constraint "outcome::text = 'succeeded'::text AND result_code::text = 'completed'::text AND execution_id IS NOT NULL AND execution_id > 0 OR outcome::text = 'blocked'::text AND (result_code::text = ANY (ARRAY['authorization_denied'::text, 'reference_unavailable'::text, 'deactivated'::text, 'confirmation_required'::text, 'trigger_pending'::text, 'operation_unavailable'::text])) AND execution_id IS NULL OR outcome::text = 'failed'::text AND result_code::text = 'destination_failure'::text AND execution_id IS NULL", name: "cc_ending_outcome_result"
  end

  create_table "jrc_contact_center_ending_action_attempts", comment: "jrc_cc_ending_attempt_history_v1:ce8a3a5822ea95137809126a71d82552f71ef9b1544cce03ba6d7ec138cae479", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "origin_id", null: false
    t.bigint "readiness_id", null: false
    t.bigint "version_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.string "rule_code", limit: 100, null: false
    t.string "destination_kind", limit: 50, null: false
    t.uuid "request_key", null: false
    t.datetime "created_at", null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.index ["account_id", "origin_id", "rule_code", "destination_kind"], name: "cc_ending_attempt_destination"
    t.index ["account_id", "request_key"], name: "cc_ending_attempt_request", unique: true
    t.index ["id", "account_id"], name: "cc_ending_attempt_account", unique: true
    t.check_constraint "account_id > 0 AND origin_id > 0 AND readiness_id > 0 AND version_id > 0 AND actor_account_user_id > 0 AND actor_user_id > 0", name: "cc_ending_attempt_identity"
    t.check_constraint "destination_kind::text = 'project_task'::text AND btrim(rule_code::text) <> ''::text", name: "cc_ending_attempt_kind"
    t.check_constraint "integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_ending_attempt_digest"
  end

  create_table "jrc_contact_center_ending_action_completions", comment: "jrc_cc_ending_execution_origins_v1:152935bbaa1524cdaf7f6b35ace4a21245ab596f049c071dfcc601b054a72f40", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "origin_id", null: false
    t.bigint "source_qualification_id", null: false
    t.string "reason_code", limit: 100, null: false
    t.string "outcome_code", limit: 100, null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.jsonb "private_completion_evidence", default: {}, null: false
    t.datetime "completed_at", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "origin_id"], name: "cc_ending_execution_completion_origin", unique: true
    t.check_constraint "btrim(reason_code::text) <> ''::text AND btrim(outcome_code::text) <> ''::text", name: "cc_ending_execution_completion_reason"
    t.check_constraint "integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "jrc_contact_center_ending_action_completions_digest"
    t.check_constraint "jsonb_typeof(private_completion_evidence) = 'object'::text AND octet_length(private_completion_evidence::text) <= 16384", name: "cc_ending_execution_completion_evidence"
    t.check_constraint "origin_id > 0 AND source_qualification_id > 0", name: "cc_ending_execution_completion_identity"
  end

  create_table "jrc_contact_center_ending_action_executions", comment: "jrc_cc_ending_destination_success_v1:11ba52530da3d1024635f07599be4b0212479b3a880830d7c295d6cc6ecd22df", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "origin_id", null: false
    t.bigint "readiness_id", null: false
    t.bigint "version_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.bigint "target_id", null: false
    t.bigint "trigger_id", null: false
    t.string "rule_code", limit: 100, null: false
    t.string "destination_kind", limit: 50, null: false
    t.string "trigger_kind", limit: 50, null: false
    t.uuid "request_key", null: false
    t.datetime "triggered_at", null: false
    t.datetime "created_at", null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.index ["account_id", "origin_id", "rule_code", "destination_kind"], name: "cc_ending_success_once", unique: true
    t.index ["account_id", "request_key"], name: "cc_ending_success_request", unique: true
    t.index ["id", "account_id"], name: "cc_ending_success_account", unique: true
    t.check_constraint "account_id > 0 AND origin_id > 0 AND readiness_id > 0 AND version_id > 0 AND actor_account_user_id > 0 AND actor_user_id > 0 AND target_id > 0 AND trigger_id > 0", name: "cc_ending_success_identity"
    t.check_constraint "destination_kind::text = 'project_task'::text AND btrim(rule_code::text) <> ''::text", name: "cc_ending_success_destination"
    t.check_constraint "integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_ending_success_digest"
    t.check_constraint "trigger_kind::text = ANY (ARRAY['ending_reason_confirmation'::text, 'ending_action_completion'::text])", name: "cc_ending_success_trigger"
  end

  create_table "jrc_contact_center_ending_action_origins", comment: "jrc_cc_ending_execution_origins_v1:152935bbaa1524cdaf7f6b35ace4a21245ab596f049c071dfcc601b054a72f40", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "qualification_id"
    t.bigint "source_qualification_id", null: false
    t.bigint "origin_event_id", null: false
    t.bigint "call_session_id", null: false
    t.bigint "call_leg_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.bigint "version_id", null: false
    t.bigint "ending_reason_catalog_id", null: false
    t.bigint "queue_scope_version_id", null: false
    t.bigint "queue_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "issuer_company_id", null: false
    t.bigint "business_unit_id"
    t.string "integrity_sha256", limit: 64, null: false
    t.jsonb "private_origin_evidence", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "origin_event_id"], name: "cc_ending_execution_origin_event", unique: true
    t.index ["account_id", "source_qualification_id"], name: "cc_ending_execution_origin_source", unique: true
    t.index ["id", "account_id"], name: "cc_ending_execution_origin_account", unique: true
    t.index ["qualification_id"], name: "cc_ending_execution_origin_live", unique: true, where: "(qualification_id IS NOT NULL)"
    t.check_constraint "integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "jrc_contact_center_ending_action_origins_digest"
    t.check_constraint "jsonb_typeof(private_origin_evidence) = 'object'::text AND octet_length(private_origin_evidence::text) <= 16384", name: "cc_ending_execution_origin_evidence"
    t.check_constraint "source_qualification_id > 0 AND origin_event_id > 0 AND call_session_id > 0 AND call_leg_id > 0 AND actor_account_user_id > 0 AND actor_user_id > 0 AND version_id > 0 AND ending_reason_catalog_id > 0 AND queue_scope_version_id > 0 AND queue_id > 0 AND unit_id > 0 AND issuer_company_id > 0 AND (business_unit_id IS NULL OR business_unit_id > 0) AND (qualification_id IS NULL OR qualification_id = source_qualification_id)", name: "cc_ending_execution_origin_identity"
  end

  create_table "jrc_contact_center_ending_action_queue_scopes", comment: "jrc_cc_ending_action_scopes_v1:b930f5ca3754d6a9ea97fb0e1e064fdeb25265f4b9a5eb42decc0da111f0b3bb", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "queue_id"
    t.bigint "source_queue_id", null: false
    t.bigint "unit_id", null: false
    t.integer "revision", null: false
    t.bigint "issuer_company_id"
    t.bigint "business_unit_id"
    t.string "scope_state", limit: 16, null: false
    t.string "scope_digest", limit: 64, null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "source_queue_id", "created_at"], name: "cc_ending_action_scope_effective"
    t.index ["account_id", "source_queue_id", "revision"], name: "cc_ending_action_scope_revision", unique: true
    t.index ["id", "account_id"], name: "cc_ending_action_scope_account", unique: true
    t.index ["queue_id"], name: "cc_ending_action_scope_live_queue"
    t.check_constraint "(scope_state::text = ANY (ARRAY['mapped'::text, 'unmapped'::text, 'invalid'::text])) AND (issuer_company_id IS NULL OR issuer_company_id > 0) AND (business_unit_id IS NULL OR business_unit_id > 0) AND (scope_state::text <> 'mapped'::text OR issuer_company_id IS NOT NULL)", name: "cc_ending_action_scope_state"
    t.check_constraint "jsonb_typeof(payload) = 'object'::text AND octet_length(payload::text) <= 8192", name: "cc_ending_action_scope_payload"
    t.check_constraint "scope_digest::text ~ '^[0-9a-f]{64}$'::text AND integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_ending_action_scope_digests"
    t.check_constraint "source_queue_id > 0 AND unit_id > 0 AND revision > 0 AND (queue_id IS NULL OR queue_id = source_queue_id)", name: "cc_ending_action_scope_identity"
  end

  create_table "jrc_contact_center_ending_action_readinesses", comment: "jrc_cc_ending_action_readiness_v1:408efe74b249317c8e6594a72afb8b892776d49a24d232da26368e3d567a7d16", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "version_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.bigint "cutoff_call_id", null: false
    t.bigint "cutoff_leg_id", null: false
    t.uuid "request_key", null: false
    t.string "rule_code", limit: 100, null: false
    t.string "source_timezone", limit: 100, null: false
    t.string "rule_sha256", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "request_key"], name: "cc_ending_readiness_request", unique: true
    t.index ["account_id", "rule_code", "version_id"], name: "cc_ending_readiness_rule"
    t.index ["id", "account_id"], name: "cc_ending_readiness_account", unique: true
    t.check_constraint "account_id > 0 AND version_id > 0 AND actor_account_user_id > 0 AND actor_user_id > 0 AND cutoff_call_id >= 0 AND cutoff_leg_id >= 0", name: "cc_ending_readiness_identity"
    t.check_constraint "btrim(rule_code::text) <> ''::text AND btrim(source_timezone::text) <> ''::text", name: "cc_ending_readiness_text"
    t.check_constraint "rule_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_ending_readiness_digest"
  end

  create_table "jrc_contact_center_ending_action_versions", comment: "jrc_cc_ending_action_versions_v1:dbb05fdddd28385b5edbae8804ce1bd7bd35bf8b9c625a80a2648879a198ae7b", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.integer "revision", null: false
    t.bigint "source_audit_id", null: false
    t.bigint "actor_user_id", null: false
    t.string "actor_user_type", null: false
    t.uuid "head_nonce", null: false
    t.jsonb "private_definition", null: false
    t.string "definition_sha256", limit: 64, null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "created_at"], name: "cc_ending_action_version_effective"
    t.index ["account_id", "head_nonce"], name: "cc_ending_action_version_head", unique: true
    t.index ["account_id", "revision"], name: "cc_ending_action_version_revision", unique: true
    t.index ["id", "account_id"], name: "cc_ending_action_version_account", unique: true
    t.index ["source_audit_id"], name: "cc_ending_action_version_audit", unique: true
    t.check_constraint "definition_sha256::text ~ '^[0-9a-f]{64}$'::text AND integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_ending_action_version_hashes"
    t.check_constraint "jsonb_typeof(private_definition) = 'object'::text AND octet_length(private_definition::text) <= 524288 AND jsonb_typeof(private_definition -> 'version'::text) = 'number'::text AND ((private_definition ->> 'version'::text)::integer) = revision AND jsonb_typeof(private_definition -> 'entries'::text) = 'array'::text AND jsonb_array_length(private_definition -> 'entries'::text) <= 100", name: "cc_ending_action_version_definition"
    t.check_constraint "revision > 0 AND actor_user_id > 0 AND actor_user_type::text = 'User'::text AND head_nonce::text ~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'::text", name: "cc_ending_action_version_identity"
  end

  create_table "jrc_contact_center_ending_destination_attempts", comment: "jrc_cc_typed_ending_history_v1:5171755bcad946c2be0b5f6ebdcade039f564db4b776fdf408b829f4d5c81704", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "origin_id", null: false
    t.bigint "readiness_id", null: false
    t.bigint "version_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.string "rule_code", limit: 100, null: false
    t.string "destination_kind", limit: 50, null: false
    t.string "operation", limit: 50, null: false
    t.string "trigger_kind", limit: 50, null: false
    t.string "rule_sha256", limit: 64, null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.bigint "trigger_id", null: false
    t.datetime "triggered_at", null: false
    t.datetime "created_at", null: false
    t.bigint "consent_id"
    t.bigint "retry_of_id"
    t.bigint "retry_requested_by_account_user_id"
    t.uuid "request_key", null: false
    t.uuid "effect_key", null: false
    t.index ["account_id", "consent_id"], name: "cc_typed_consent_used_once", unique: true, where: "(consent_id IS NOT NULL)"
    t.index ["account_id", "origin_id", "rule_code", "destination_kind", "id"], name: "cc_typed_attempt_history"
    t.index ["account_id", "origin_id", "rule_code", "destination_kind"], name: "cc_typed_one_root_attempt", unique: true, where: "(retry_of_id IS NULL)"
    t.index ["account_id", "request_key"], name: "cc_typed_attempt_request", unique: true
    t.index ["account_id", "retry_of_id"], name: "cc_typed_one_retry_child", unique: true, where: "(retry_of_id IS NOT NULL)"
    t.index ["id", "account_id"], name: "cc_typed_attempt_account", unique: true
    t.check_constraint "(consent_id IS NULL OR consent_id > 0) AND (retry_of_id IS NULL OR retry_of_id > 0) AND (retry_requested_by_account_user_id IS NULL OR retry_requested_by_account_user_id > 0)", name: "cc_typed_attempt_optional_refs"
    t.check_constraint "(retry_of_id IS NULL) = (retry_requested_by_account_user_id IS NULL)", name: "cc_typed_retry_actor"
    t.check_constraint "account_id > 0 AND origin_id > 0 AND readiness_id > 0 AND version_id > 0 AND actor_account_user_id > 0 AND actor_user_id > 0 AND trigger_id > 0", name: "cc_typed_attempt_identity"
    t.check_constraint "btrim(rule_code::text) <> ''::text AND (trigger_kind::text = ANY (ARRAY['ending_reason_confirmation'::text, 'ending_action_completion'::text]))", name: "cc_typed_attempt_trigger"
    t.check_constraint "created_at >= triggered_at", name: "cc_typed_attempt_clock"
    t.check_constraint "destination_kind::text = 'project_task'::text AND operation::text = 'create_task'::text OR destination_kind::text = 'crm'::text AND (operation::text = ANY (ARRAY['create_lead'::text, 'create_activity'::text])) OR destination_kind::text = 'service_desk'::text AND (operation::text = ANY (ARRAY['create_ticket'::text, 'update_ticket'::text])) OR destination_kind::text = 'nico'::text AND operation::text = 'analyze_recording'::text", name: "cc_typed_attempt_operation"
    t.check_constraint "rule_sha256::text ~ '^[0-9a-f]{64}$'::text AND integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_typed_attempt_digests"
  end

  create_table "jrc_contact_center_ending_destination_consents", comment: "jrc_cc_typed_ending_history_v1:5171755bcad946c2be0b5f6ebdcade039f564db4b776fdf408b829f4d5c81704", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "origin_id", null: false
    t.bigint "readiness_id", null: false
    t.bigint "version_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.string "rule_code", limit: 100, null: false
    t.string "destination_kind", limit: 50, null: false
    t.string "operation", limit: 50, null: false
    t.string "trigger_kind", limit: 50, null: false
    t.string "rule_sha256", limit: 64, null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.bigint "trigger_id", null: false
    t.datetime "triggered_at", null: false
    t.datetime "created_at", null: false
    t.uuid "request_key", null: false
    t.index ["account_id", "request_key"], name: "cc_typed_consent_request", unique: true
    t.index ["id", "account_id"], name: "cc_typed_consent_account", unique: true
    t.check_constraint "account_id > 0 AND origin_id > 0 AND readiness_id > 0 AND version_id > 0 AND actor_account_user_id > 0 AND actor_user_id > 0 AND trigger_id > 0", name: "cc_typed_consent_identity"
    t.check_constraint "btrim(rule_code::text) <> ''::text AND (trigger_kind::text = ANY (ARRAY['ending_reason_confirmation'::text, 'ending_action_completion'::text]))", name: "cc_typed_consent_trigger"
    t.check_constraint "created_at >= triggered_at", name: "cc_typed_consent_clock"
    t.check_constraint "destination_kind::text = 'project_task'::text AND operation::text = 'create_task'::text OR destination_kind::text = 'crm'::text AND (operation::text = ANY (ARRAY['create_lead'::text, 'create_activity'::text])) OR destination_kind::text = 'service_desk'::text AND (operation::text = ANY (ARRAY['create_ticket'::text, 'update_ticket'::text])) OR destination_kind::text = 'nico'::text AND operation::text = 'analyze_recording'::text", name: "cc_typed_consent_operation"
    t.check_constraint "rule_sha256::text ~ '^[0-9a-f]{64}$'::text AND integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_typed_consent_digests"
  end

  create_table "jrc_contact_center_ending_destination_executions", comment: "jrc_cc_typed_ending_history_v1:5171755bcad946c2be0b5f6ebdcade039f564db4b776fdf408b829f4d5c81704", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "origin_id", null: false
    t.bigint "readiness_id", null: false
    t.bigint "version_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.string "rule_code", limit: 100, null: false
    t.string "destination_kind", limit: 50, null: false
    t.string "operation", limit: 50, null: false
    t.string "trigger_kind", limit: 50, null: false
    t.string "rule_sha256", limit: 64, null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.bigint "trigger_id", null: false
    t.datetime "triggered_at", null: false
    t.datetime "created_at", null: false
    t.bigint "attempt_id", null: false
    t.bigint "target_id", null: false
    t.uuid "request_key", null: false
    t.uuid "effect_key", null: false
    t.string "target_type", limit: 100, null: false
    t.bigint "native_audit_id"
    t.bigint "native_version"
    t.index ["account_id", "attempt_id"], name: "cc_typed_execution_attempt", unique: true
    t.index ["account_id", "origin_id", "rule_code", "destination_kind"], name: "cc_typed_one_native_success", unique: true
    t.index ["id", "account_id"], name: "cc_typed_execution_account", unique: true
    t.check_constraint "account_id > 0 AND origin_id > 0 AND readiness_id > 0 AND version_id > 0 AND actor_account_user_id > 0 AND actor_user_id > 0 AND trigger_id > 0", name: "cc_typed_execution_identity"
    t.check_constraint "attempt_id > 0 AND target_id > 0 AND (native_audit_id IS NULL OR native_audit_id > 0)", name: "cc_typed_execution_target"
    t.check_constraint "btrim(rule_code::text) <> ''::text AND (trigger_kind::text = ANY (ARRAY['ending_reason_confirmation'::text, 'ending_action_completion'::text]))", name: "cc_typed_execution_trigger"
    t.check_constraint "created_at >= triggered_at", name: "cc_typed_execution_clock"
    t.check_constraint "destination_kind::text = 'project_task'::text AND operation::text = 'create_task'::text OR destination_kind::text = 'crm'::text AND (operation::text = ANY (ARRAY['create_lead'::text, 'create_activity'::text])) OR destination_kind::text = 'service_desk'::text AND (operation::text = ANY (ARRAY['create_ticket'::text, 'update_ticket'::text])) OR destination_kind::text = 'nico'::text AND operation::text = 'analyze_recording'::text", name: "cc_typed_execution_operation"
    t.check_constraint "destination_kind::text = 'service_desk'::text AND native_version IS NOT NULL AND native_version >= 0 OR destination_kind::text <> 'service_desk'::text AND native_version IS NULL", name: "cc_typed_execution_version"
    t.check_constraint "operation::text = 'create_task'::text AND target_type::text = 'JrcProjects::Task'::text OR operation::text = 'create_lead'::text AND target_type::text = 'JrcCrm::Lead'::text OR operation::text = 'create_activity'::text AND target_type::text = 'JrcCrm::Activity'::text OR (operation::text = ANY (ARRAY['create_ticket'::text, 'update_ticket'::text])) AND target_type::text = 'JrcServiceDesk::Ticket'::text OR operation::text = 'analyze_recording'::text AND target_type::text = 'JrcContactCenter::EndingNicoReceipt'::text", name: "cc_typed_execution_type"
    t.check_constraint "rule_sha256::text ~ '^[0-9a-f]{64}$'::text AND integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_typed_execution_digests"
  end

  create_table "jrc_contact_center_ending_destination_outcomes", comment: "jrc_cc_typed_ending_history_v1:5171755bcad946c2be0b5f6ebdcade039f564db4b776fdf408b829f4d5c81704", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "attempt_id", null: false
    t.bigint "execution_id"
    t.string "outcome", limit: 50, null: false
    t.string "result_code", limit: 50, null: false
    t.datetime "created_at", null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.index ["account_id", "attempt_id"], name: "cc_typed_one_outcome", unique: true
    t.check_constraint "account_id > 0 AND attempt_id > 0", name: "cc_typed_outcome_identity"
    t.check_constraint "integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_typed_outcome_digest"
    t.check_constraint "outcome::text = 'succeeded'::text AND result_code::text = 'completed'::text AND execution_id IS NOT NULL AND execution_id > 0 OR outcome::text = 'blocked'::text AND (result_code::text = ANY (ARRAY['authorization_denied'::text, 'reference_unavailable'::text, 'deactivated'::text, 'confirmation_required'::text, 'trigger_pending'::text, 'operation_unavailable'::text])) AND execution_id IS NULL OR outcome::text = 'failed'::text AND result_code::text = 'destination_failure'::text AND execution_id IS NULL", name: "cc_typed_outcome_result"
  end

  create_table "jrc_contact_center_ending_nico_invocations", comment: "jrc_cc_ending_nico_v1:96e5c1e9297ae6c093308d7f82a0184c3efe246265811db369133ce92843b8ff", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "attempt_id", null: false
    t.bigint "recording_id", null: false
    t.bigint "call_session_id", null: false
    t.string "external_call_id", limit: 255, null: false
    t.string "integration_sha256", limit: 64, null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.jsonb "source_evidence", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "attempt_id"], name: "cc_nico_one_invocation", unique: true
    t.index ["account_id", "external_call_id", "id"], name: "cc_nico_call_admissions"
    t.index ["id", "account_id"], name: "cc_nico_invocation_account", unique: true
    t.check_constraint "account_id > 0 AND attempt_id > 0 AND recording_id > 0 AND call_session_id > 0", name: "cc_nico_invocation_identity"
    t.check_constraint "external_call_id::text ~ '^[0-9A-Za-z_.:-]{1,255}$'::text", name: "cc_nico_invocation_call"
    t.check_constraint "integration_sha256::text ~ '^[0-9a-f]{64}$'::text AND integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_nico_invocation_digests"
    t.check_constraint "jsonb_typeof(source_evidence) = 'object'::text AND octet_length(source_evidence::text) <= 8192", name: "cc_nico_invocation_source"
  end

  create_table "jrc_contact_center_ending_nico_receipts", comment: "jrc_cc_ending_nico_v1:96e5c1e9297ae6c093308d7f82a0184c3efe246265811db369133ce92843b8ff", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "invocation_id", null: false
    t.string "analysis_id", limit: 255, null: false
    t.string "registered_call_id", limit: 255, null: false
    t.string "analysis_sha256", limit: 64, null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.string "observed_audio_sha256", limit: 64
    t.jsonb "source_evidence", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "invocation_id"], name: "cc_nico_one_receipt", unique: true
    t.index ["id", "account_id"], name: "cc_nico_receipt_account", unique: true
    t.check_constraint "account_id > 0 AND invocation_id > 0", name: "cc_nico_receipt_identity"
    t.check_constraint "analysis_id::text ~ '^[0-9A-Za-z_.:-]{1,255}$'::text AND registered_call_id::text ~ '^[0-9A-Za-z_.:-]{1,255}$'::text", name: "cc_nico_receipt_analysis"
    t.check_constraint "analysis_sha256::text ~ '^[0-9a-f]{64}$'::text AND integrity_sha256::text ~ '^[0-9a-f]{64}$'::text AND (observed_audio_sha256 IS NULL OR observed_audio_sha256::text ~ '^[0-9a-f]{64}$'::text)", name: "cc_nico_receipt_digests"
    t.check_constraint "jsonb_typeof(source_evidence) = 'object'::text AND octet_length(source_evidence::text) <= 8192", name: "cc_nico_receipt_source"
  end

  create_table "jrc_contact_center_ending_notification_deliveries", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "execution_id", null: false
    t.string "state", limit: 20, default: "pending", null: false
    t.integer "attempt_count", default: 0, null: false
    t.integer "lock_version", default: 0, null: false
    t.bigint "recipient_account_user_id"
    t.bigint "recipient_user_id"
    t.bigint "notification_id"
    t.string "result_code", limit: 50
    t.datetime "last_attempted_at"
    t.datetime "delivered_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "execution_id"], name: "cc_ending_notification_once", unique: true
    t.index ["account_id", "state", "id"], name: "cc_ending_notification_pending"
    t.check_constraint "(state::text = 'pending'::text AND result_code IS NULL AND delivered_at IS NULL AND recipient_account_user_id IS NULL AND recipient_user_id IS NULL AND notification_id IS NULL OR (state::text = ANY (ARRAY['failed'::text, 'blocked'::text])) AND result_code IS NOT NULL AND result_code::text <> 'completed'::text AND attempt_count > 0 AND last_attempted_at IS NOT NULL AND delivered_at IS NULL AND recipient_account_user_id IS NULL AND recipient_user_id IS NULL AND notification_id IS NULL OR state::text = 'delivered'::text AND result_code::text = 'completed'::text AND attempt_count > 0 AND last_attempted_at IS NOT NULL AND delivered_at IS NOT NULL AND recipient_account_user_id > 0 AND recipient_user_id > 0 AND notification_id > 0) IS TRUE", name: "cc_ending_notification_terminal"
    t.check_constraint "attempt_count >= 0 AND lock_version >= 0", name: "cc_ending_notification_counter"
    t.check_constraint "result_code IS NULL OR (result_code::text = ANY (ARRAY['completed'::text, 'authorization_denied'::text, 'reference_unavailable'::text, 'recipient_unassigned'::text, 'deactivated'::text, 'operation_unavailable'::text, 'delivery_failure'::text]))", name: "cc_ending_notification_result"
    t.check_constraint "state::text = ANY (ARRAY['pending'::text, 'failed'::text, 'blocked'::text, 'delivered'::text])", name: "cc_ending_notification_state"
  end

  create_table "jrc_contact_center_ending_reason_confirmations", comment: "jrc_cc_ending_confirmation_v1:2398533a12d5a9381fa9fa01bfc9c925e56c90dad273a477169e1e96706db9cc", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "qualification_id"
    t.bigint "source_qualification_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.bigint "catalogue_id", null: false
    t.string "request_key", limit: 120, null: false
    t.string "reason_code", limit: 100, null: false
    t.string "reason_label", limit: 120, null: false
    t.string "input_digest", limit: 64, null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "actor_account_user_id", "request_key"], name: "cc_ending_confirmation_request", unique: true
    t.index ["account_id", "source_qualification_id"], name: "cc_ending_confirmation_source", unique: true
    t.index ["catalogue_id"], name: "cc_ending_confirmation_catalogue"
    t.index ["qualification_id"], name: "cc_ending_confirmation_live", unique: true, where: "(qualification_id IS NOT NULL)"
    t.check_constraint "input_digest::text ~ '^[0-9a-f]{64}$'::text AND integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_ending_confirmation_digests"
    t.check_constraint "jsonb_typeof(payload) = 'object'::text AND octet_length(payload::text) <= 16384 AND octet_length(request_key::text) >= 1 AND octet_length(request_key::text) <= 120 AND btrim(request_key::text) <> ''::text AND request_key::text !~ '[[:cntrl:]]'::text", name: "cc_ending_confirmation_capture"
    t.check_constraint "source_qualification_id > 0 AND actor_account_user_id > 0 AND actor_user_id > 0 AND catalogue_id > 0", name: "cc_ending_confirmation_identity"
  end

  create_table "jrc_contact_center_ending_reason_versions", comment: "jrc_cc_ending_reasons_v1:d3af5d42c17e1d2973ad86f4c7fc53e526b7f4ca1248564574bcf1558f19ddcd", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.integer "revision", null: false
    t.bigint "source_audit_id", null: false
    t.bigint "actor_user_id"
    t.string "actor_user_type"
    t.jsonb "definition", null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "created_at"], name: "cc_ending_reason_effective_time"
    t.index ["account_id", "revision"], name: "cc_ending_reason_revision_key", unique: true
    t.index ["account_id"], name: "index_jrc_contact_center_ending_reason_versions_on_account_id"
    t.index ["id", "account_id"], name: "cc_ending_reason_account_key", unique: true
    t.index ["source_audit_id"], name: "cc_ending_reason_audit_key", unique: true
    t.check_constraint "jsonb_typeof(definition) = 'object'::text AND octet_length(definition::text) <= 145000 AND definition ? 'version'::text AND definition ? 'entries'::text AND jsonb_typeof(definition -> 'version'::text) = 'number'::text AND ((definition ->> 'version'::text)::integer) = revision AND jsonb_typeof(definition -> 'entries'::text) = 'array'::text AND jsonb_array_length(definition -> 'entries'::text) <= 100", name: "cc_ending_reason_definition"
    t.check_constraint "revision > 0 AND integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_ending_reason_identity"
  end

  create_table "jrc_contact_center_ending_scope_accounts", primary_key: "account_id", id: :bigint, default: nil, comment: "jrc_cc_ending_action_scopes_v1:b930f5ca3754d6a9ea97fb0e1e064fdeb25265f4b9a5eb42decc0da111f0b3bb", force: :cascade do |t|
  end

  create_table "jrc_contact_center_event_inboxes", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "provider", null: false
    t.string "external_event_id", null: false
    t.string "event_type", null: false
    t.string "schema_version", null: false
    t.datetime "occurred_at", null: false
    t.datetime "received_at", null: false
    t.string "payload_digest", null: false
    t.boolean "signature_verified", default: false, null: false
    t.string "status", default: "pending", null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "processed_at"
    t.text "last_error"
    t.jsonb "payload", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_cc_event_inbox_ref", unique: true
    t.index ["account_id", "provider", "external_event_id"], name: "jrc_cc_event_once", unique: true
    t.index ["account_id", "status", "received_at"], name: "jrc_cc_event_pending"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'processed'::character varying::text, 'failed'::character varying::text, 'ignored'::character varying::text])", name: "jrc_cc_event_status"
  end

  create_table "jrc_contact_center_fallback_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "call_session_id", null: false
    t.bigint "source_unit_id"
    t.bigint "source_queue_id"
    t.bigint "target_queue_id"
    t.string "reason_code", null: false
    t.string "result", default: "requested", null: false
    t.boolean "terminal", default: false, null: false
    t.datetime "occurred_at", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "call_session_id", "occurred_at"], name: "jrc_cc_fallback_journey"
    t.index ["account_id", "id"], name: "jrc_cc_fallback_ref", unique: true
    t.check_constraint "result::text = ANY (ARRAY['requested'::character varying::text, 'confirmed'::character varying::text, 'rejected'::character varying::text, 'failed'::character varying::text, 'terminal'::character varying::text])", name: "jrc_cc_fallback_result"
  end

  create_table "jrc_contact_center_ivr_draft_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "ivr_draft_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.integer "revision", null: false
    t.string "name", limit: 160, null: false
    t.string "status", limit: 16, null: false
    t.uuid "request_id", null: false
    t.jsonb "definition", null: false
    t.string "integrity_sha256", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "ivr_draft_id", "revision"], name: "cc_ivr_revision_key", unique: true
    t.index ["account_id", "request_id"], name: "cc_ivr_request_key", unique: true
    t.index ["account_id"], name: "index_jrc_contact_center_ivr_draft_versions_on_account_id"
    t.check_constraint "integrity_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_ivr_version_digest"
    t.check_constraint "jsonb_typeof(definition) = 'object'::text AND octet_length(definition::text) <= 1048576", name: "cc_ivr_definition_object"
    t.check_constraint "revision > 0 AND btrim(name::text) <> ''::text AND (status::text = ANY (ARRAY['draft'::character varying::text, 'archived'::character varying::text]))", name: "cc_ivr_version_state"
  end

  create_table "jrc_contact_center_ivr_drafts", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.jsonb "scope_snapshot", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "id"], name: "cc_ivr_draft_unit_list"
    t.index ["account_id"], name: "index_jrc_contact_center_ivr_drafts_on_account_id"
    t.index ["id", "account_id"], name: "cc_ivr_draft_account_key", unique: true
    t.check_constraint "jsonb_typeof(scope_snapshot) = 'object'::text", name: "cc_ivr_draft_scope_object"
  end

  create_table "jrc_contact_center_ivr_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "call_session_id", null: false
    t.string "external_event_id"
    t.string "event_type", null: false
    t.string "menu_key"
    t.string "option_key"
    t.datetime "occurred_at", null: false
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "call_session_id", "occurred_at"], name: "jrc_cc_ivr_journey"
    t.index ["account_id", "external_event_id"], name: "jrc_cc_ivr_external", unique: true, where: "(external_event_id IS NOT NULL)"
    t.index ["account_id", "id"], name: "jrc_cc_ivr_ref", unique: true
  end

  create_table "jrc_contact_center_pause_approval_reviews", comment: "jrc_cc_pause_approval_v1:b78efb9796ead24be4f79e8680d0e5ad030e9cefb918abf61c171ca62b6f4b84", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "deferred_pause_request_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.jsonb "payload", null: false
    t.string "context_digest", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "actor_account_user_id", "id"], name: "cc_pause_approval_review_actor"
    t.index ["account_id", "deferred_pause_request_id"], name: "cc_pause_approval_review_parent", unique: true
    t.index ["account_id", "id"], name: "cc_pause_approval_review_owned", unique: true
    t.index ["account_id"], name: "index_jrc_contact_center_pause_approval_reviews_on_account_id"
    t.check_constraint "context_digest::text ~ '^[0-9a-f]{64}$'::text AND jsonb_typeof(payload) = 'object'::text", name: "cc_pause_approval_review_capture"
    t.check_constraint "deferred_pause_request_id > 0 AND actor_account_user_id > 0 AND actor_user_id > 0", name: "cc_pause_approval_review_identity"
  end

  create_table "jrc_contact_center_pause_approval_scopes", comment: "jrc_cc_pause_approval_v1:b78efb9796ead24be4f79e8680d0e5ad030e9cefb918abf61c171ca62b6f4b84", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "review_id", null: false
    t.bigint "issuer_company_id", null: false
    t.bigint "business_unit_id"
    t.jsonb "unit_ids", null: false
    t.datetime "created_at", null: false
    t.index "account_id, review_id, issuer_company_id, COALESCE(business_unit_id, (0)::bigint)", name: "cc_pause_approval_scope_identity", unique: true
    t.index ["account_id", "review_id", "id"], name: "cc_pause_approval_scope_review"
    t.index ["account_id"], name: "index_jrc_contact_center_pause_approval_scopes_on_account_id"
    t.check_constraint "issuer_company_id > 0 AND (business_unit_id IS NULL OR business_unit_id > 0) AND jsonb_typeof(unit_ids) = 'array'::text", name: "cc_pause_approval_scope_capture"
  end

  create_table "jrc_contact_center_qualification_forms", comment: "jrc_cc_qualification_forms_v1:f5f647c16224b52c7a58916610549e7629b1eda08a36f8a5999485455a01d0bb", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "qualification_id", null: false
    t.bigint "unit_id"
    t.bigint "queue_id"
    t.jsonb "snapshot", null: false
    t.jsonb "answers", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_contact_center_qualification_forms_on_account_id"
    t.index ["qualification_id"], name: "jrc_cc_qualification_forms_identity", unique: true
    t.check_constraint "COALESCE(jsonb_typeof(snapshot) = 'object'::text AND jsonb_typeof(answers) = 'object'::text, false)", name: "jrc_cc_qualification_forms_objects"
    t.check_constraint "octet_length(snapshot::text) <= 262144 AND octet_length(answers::text) <= 262144", name: "jrc_cc_qualification_forms_bounds"
  end

  create_table "jrc_contact_center_qualifications", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "call_session_id"
    t.bigint "account_user_id", null: false
    t.string "outcome_code"
    t.string "reason_code"
    t.text "notes"
    t.jsonb "data", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "conversation_id"
    t.integer "conversation_cycle", default: 0, null: false
    t.string "channel", default: "voice", null: false
    t.datetime "started_at"
    t.datetime "completed_at"
    t.integer "acw_limit_seconds"
    t.integer "duration_seconds"
    t.boolean "overdue", default: false, null: false
    t.integer "exceeded_seconds", default: 0, null: false
    t.index ["account_id", "account_user_id"], name: "jrc_cc_qualification_pending", where: "(completed_at IS NULL)"
    t.index ["account_id", "call_session_id", "account_user_id"], name: "jrc_cc_qualification_once", unique: true
    t.index ["account_id", "conversation_id", "account_user_id", "conversation_cycle"], name: "jrc_cc_qualification_conversation_once", unique: true, where: "(conversation_id IS NOT NULL)"
    t.index ["account_id", "id"], name: "jrc_cc_qualifications_ref", unique: true
    t.check_constraint "channel::text = 'voice'::text AND call_session_id IS NOT NULL AND conversation_id IS NULL OR channel::text = 'whatsapp'::text AND conversation_id IS NOT NULL AND call_session_id IS NULL", name: "jrc_cc_qualification_target"
    t.check_constraint "started_at IS NULL OR acw_limit_seconds > 0 AND (completed_at IS NULL OR completed_at >= started_at AND length(TRIM(BOTH FROM reason_code)) > 0 AND length(TRIM(BOTH FROM outcome_code)) > 0)", name: "jrc_cc_qualification_completion"
  end

  create_table "jrc_contact_center_quality_review_revisions", comment: "jrc_cc_quality_review_v1:fd248343ff84ff58e338df6f9830dfb08953e19047ff369a6d7063476f7f63d1", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "recording_id", null: false
    t.bigint "call_session_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.bigint "actor_user_id", null: false
    t.integer "revision", null: false
    t.uuid "request_key", null: false
    t.string "source_sha256", limit: 64, null: false
    t.string "input_sha256", limit: 64, null: false
    t.jsonb "original_analysis", null: false
    t.jsonb "reviewed_values", null: false
    t.jsonb "scope_snapshot", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "recording_id", "revision"], name: "cc_quality_review_revision", unique: true
    t.index ["account_id", "request_key"], name: "cc_quality_review_request", unique: true
    t.check_constraint "COALESCE(((reviewed_values ->> 'classification'::text) = ANY (ARRAY['positive'::text, 'neutral'::text, 'negative'::text])) AND jsonb_typeof(reviewed_values -> 'justification'::text) = 'string'::text AND btrim(reviewed_values ->> 'justification'::text) <> ''::text, false)", name: "cc_quality_review_reason"
    t.check_constraint "COALESCE(jsonb_typeof(reviewed_values -> 'adjusted_themes'::text) = 'array'::text AND jsonb_typeof(reviewed_values -> 'recommendation_ids'::text) = 'array'::text AND jsonb_typeof(reviewed_values -> 'adjusted_summary'::text) = 'string'::text, false)", name: "cc_quality_review_content"
    t.check_constraint "account_id > 0 AND recording_id > 0 AND call_session_id > 0 AND actor_account_user_id > 0 AND actor_user_id > 0 AND revision > 0", name: "cc_quality_review_identity"
    t.check_constraint "jsonb_typeof(original_analysis) = 'object'::text AND jsonb_typeof(reviewed_values) = 'object'::text AND jsonb_typeof(scope_snapshot) = 'object'::text", name: "cc_quality_review_objects"
    t.check_constraint "source_sha256::text ~ '^[0-9a-f]{64}$'::text AND input_sha256::text ~ '^[0-9a-f]{64}$'::text", name: "cc_quality_review_fingerprints"
  end

  create_table "jrc_contact_center_queue_memberships", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "queue_id", null: false
    t.bigint "account_user_id", null: false
    t.string "role", default: "agent", null: false
    t.integer "priority", default: 100, null: false
    t.boolean "active", default: true, null: false
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_cc_memberships_ref", unique: true
    t.index ["account_id", "queue_id", "account_user_id"], name: "jrc_cc_membership_once", unique: true
    t.check_constraint "ends_at IS NULL OR starts_at IS NULL OR ends_at > starts_at", name: "jrc_cc_membership_window"
    t.check_constraint "priority > 0", name: "jrc_cc_membership_priority"
    t.check_constraint "role::text = ANY (ARRAY['agent'::character varying::text, 'supervisor'::character varying::text])", name: "jrc_cc_membership_role"
  end

  create_table "jrc_contact_center_queues", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.string "code", null: false
    t.string "name", null: false
    t.string "external_ref"
    t.string "service_kind", default: "voice", null: false
    t.string "strategy", default: "provider", null: false
    t.string "status", default: "active", null: false
    t.integer "max_wait_seconds"
    t.datetime "active_from"
    t.datetime "active_until"
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "code"], name: "jrc_cc_queues_code", unique: true
    t.index ["account_id", "external_ref"], name: "jrc_cc_queues_external", unique: true, where: "(external_ref IS NOT NULL)"
    t.index ["account_id", "id"], name: "jrc_cc_queues_ref", unique: true
    t.check_constraint "max_wait_seconds IS NULL OR max_wait_seconds > 0", name: "jrc_cc_queues_wait"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'inactive'::character varying::text])", name: "jrc_cc_queues_status"
  end

  create_table "jrc_contact_center_recording_links", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "call_session_id", null: false
    t.bigint "call_leg_id"
    t.string "provider", null: false
    t.string "external_recording_id", null: false
    t.string "status", default: "available", null: false
    t.integer "duration_seconds"
    t.datetime "recorded_at"
    t.datetime "expires_at"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_cc_recordings_ref", unique: true
    t.index ["account_id", "provider", "external_recording_id"], name: "jrc_cc_recording_once", unique: true
    t.check_constraint "duration_seconds IS NULL OR duration_seconds >= 0", name: "jrc_cc_recording_duration"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'available'::character varying::text, 'expired'::character varying::text, 'revoked'::character varying::text])", name: "jrc_cc_recording_status"
  end

  create_table "jrc_contact_center_recording_task_links", comment: "jrc_cc_recording_task_v1:328e159b79ee4d09401923e604794c6ee65e9929e3c3ab2711b62e87e720ab8d", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "recording_id", null: false
    t.bigint "call_session_id", null: false
    t.bigint "project_id", null: false
    t.bigint "task_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "actor_account_user_id", null: false
    t.uuid "idempotency_key", null: false
    t.string "request_fingerprint", limit: 64, null: false
    t.jsonb "scope_snapshot", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "idempotency_key"], name: "cc_recording_task_request", unique: true
    t.index ["account_id", "recording_id", "id"], name: "cc_recording_task_source"
    t.check_constraint "account_id > 0 AND recording_id > 0 AND call_session_id > 0 AND project_id > 0 AND task_id > 0 AND created_by_id > 0 AND actor_account_user_id > 0", name: "cc_recording_task_identity"
    t.check_constraint "jsonb_typeof(scope_snapshot) = 'object'::text", name: "cc_recording_task_scope"
    t.check_constraint "request_fingerprint::text ~ '^[0-9a-f]{64}$'::text", name: "cc_recording_task_fingerprint"
  end

  create_table "jrc_contact_center_routing_rules", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.integer "version", null: false
    t.string "rule_key", null: false
    t.string "kind", null: false
    t.string "source_value"
    t.bigint "target_unit_id"
    t.bigint "target_queue_id"
    t.integer "priority", default: 100, null: false
    t.string "state", default: "draft", null: false
    t.datetime "starts_at"
    t.datetime "ends_at"
    t.bigint "created_by_account_user_id", null: false
    t.jsonb "conditions", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_cc_routing_ref", unique: true
    t.index ["account_id", "state", "priority"], name: "jrc_cc_routing_active"
    t.index ["account_id", "version", "rule_key"], name: "jrc_cc_routing_version", unique: true
    t.check_constraint "ends_at IS NULL OR starts_at IS NULL OR ends_at > starts_at", name: "jrc_cc_routing_window"
    t.check_constraint "kind::text = ANY (ARRAY['ddd'::character varying::text, 'customer'::character varying::text, 'portfolio'::character varying::text, 'service'::character varying::text, 'fallback'::character varying::text])", name: "jrc_cc_routing_kind"
    t.check_constraint "state::text = ANY (ARRAY['draft'::character varying::text, 'published'::character varying::text, 'retired'::character varying::text])", name: "jrc_cc_routing_state"
    t.check_constraint "target_unit_id IS NOT NULL OR target_queue_id IS NOT NULL", name: "jrc_cc_routing_target"
  end

  create_table "jrc_contact_center_team_queue_links", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "team_id", null: false
    t.bigint "queue_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_contact_center_team_queue_links_on_account_id"
    t.index ["queue_id"], name: "index_jrc_contact_center_team_queue_links_on_queue_id"
    t.index ["team_id", "queue_id"], name: "cc_team_queue_link_identity", unique: true
    t.index ["team_id"], name: "index_jrc_contact_center_team_queue_links_on_team_id"
  end

  create_table "jrc_contact_center_team_states", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "team_id", null: false
    t.boolean "active", default: true, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_contact_center_team_states_on_account_id"
    t.index ["team_id"], name: "index_jrc_contact_center_team_states_on_team_id", unique: true
    t.check_constraint "lock_version >= 0", name: "cc_team_state_revision_nonnegative"
  end

  create_table "jrc_contact_center_team_supervisions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "team_id", null: false
    t.bigint "account_user_id", null: false
    t.text "kind", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_contact_center_team_supervisions_on_account_id"
    t.index ["account_user_id"], name: "index_jrc_contact_center_team_supervisions_on_account_user_id"
    t.index ["team_id", "account_user_id"], name: "cc_team_supervision_member", unique: true
    t.index ["team_id"], name: "cc_team_supervision_primary", unique: true, where: "(kind = 'primary'::text)"
    t.index ["team_id"], name: "index_jrc_contact_center_team_supervisions_on_team_id"
    t.check_constraint "kind = ANY (ARRAY['primary'::text, 'additional'::text])", name: "cc_team_supervision_kind"
  end

  create_table "jrc_contact_center_units", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "parent_unit_id"
    t.string "code", null: false
    t.string "name", null: false
    t.string "kind", null: false
    t.string "status", default: "active", null: false
    t.string "timezone", default: "UTC", null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "code"], name: "jrc_cc_units_code", unique: true
    t.index ["account_id", "id"], name: "jrc_cc_units_ref", unique: true
    t.index ["id", "account_id"], name: "cc_ivr_unit_account_key", unique: true
    t.check_constraint "kind::text = ANY (ARRAY['sac'::character varying::text, 'finance'::character varying::text, 'coe'::character varying::text, 'administrative'::character varying::text])", name: "jrc_cc_units_kind"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'inactive'::character varying::text])", name: "jrc_cc_units_status"
  end

  create_table "jrc_crm_activities", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "deal_id"
    t.bigint "lead_id"
    t.integer "contact_id"
    t.bigint "company_id"
    t.bigint "organization_id"
    t.integer "conversation_id"
    t.integer "user_id"
    t.string "activity_type"
    t.string "title"
    t.text "description"
    t.datetime "due_at"
    t.datetime "completed_at"
    t.jsonb "metadata"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "legacy_sales_activity_id"
    t.string "status", default: "scheduled", null: false
    t.bigint "business_unit_id"
    t.index ["account_id", "legacy_sales_activity_id"], name: "idx_jrc_crm_activities_legacy_sales", unique: true, where: "(legacy_sales_activity_id IS NOT NULL)"
    t.index ["account_id"], name: "index_jrc_crm_activities_on_account_id"
    t.index ["activity_type"], name: "index_jrc_crm_activities_on_activity_type"
    t.index ["business_unit_id"], name: "index_jrc_crm_activities_on_business_unit_id"
    t.index ["deal_id"], name: "index_jrc_crm_activities_on_deal_id"
    t.index ["due_at"], name: "index_jrc_crm_activities_on_due_at"
    t.index ["organization_id"], name: "index_jrc_crm_activities_on_organization_id"
    t.index ["user_id"], name: "index_jrc_crm_activities_on_user_id"
  end

  create_table "jrc_crm_audit_events", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "event_type"
    t.string "actor_type"
    t.integer "actor_id"
    t.string "resource_type"
    t.bigint "resource_id"
    t.jsonb "from_value"
    t.jsonb "to_value"
    t.jsonb "metadata"
    t.string "ip_address"
    t.datetime "created_at", null: false
    t.bigint "legacy_sales_stage_history_id"
    t.index ["account_id", "legacy_sales_stage_history_id"], name: "idx_jrc_crm_audits_legacy_sales", unique: true, where: "(legacy_sales_stage_history_id IS NOT NULL)"
    t.index ["account_id"], name: "index_jrc_crm_audit_events_on_account_id"
    t.index ["actor_id"], name: "index_jrc_crm_audit_events_on_actor_id"
    t.index ["created_at"], name: "index_jrc_crm_audit_events_on_created_at"
    t.index ["event_type"], name: "index_jrc_crm_audit_events_on_event_type"
    t.index ["resource_type", "resource_id"], name: "index_jrc_crm_audit_events_on_resource_type_and_resource_id"
  end

  create_table "jrc_crm_automation_executions", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "automation_rule_id", null: false
    t.string "execution_id", null: false
    t.string "correlation_id", null: false
    t.string "event_type", null: false
    t.integer "depth", default: 0, null: false
    t.string "status", default: "pending", null: false
    t.datetime "started_at"
    t.datetime "finished_at"
    t.text "error_message"
    t.jsonb "metadata", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "correlation_id", "automation_rule_id"], name: "idx_jrc_crm_auto_exec_idempotency"
    t.index ["account_id"], name: "index_jrc_crm_automation_executions_on_account_id"
    t.index ["automation_rule_id"], name: "index_jrc_crm_automation_executions_on_automation_rule_id"
    t.index ["execution_id"], name: "index_jrc_crm_automation_executions_on_execution_id", unique: true
    t.index ["status"], name: "index_jrc_crm_automation_executions_on_status"
  end

  create_table "jrc_crm_automation_rules", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "name", null: false
    t.text "description"
    t.string "trigger_type", null: false
    t.jsonb "conditions", default: []
    t.jsonb "actions", default: []
    t.boolean "active", default: true, null: false
    t.integer "execution_count", default: 0, null: false
    t.datetime "last_executed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_crm_automation_rules_on_account_id"
    t.index ["active"], name: "index_jrc_crm_automation_rules_on_active"
    t.index ["trigger_type"], name: "index_jrc_crm_automation_rules_on_trigger_type"
  end

  create_table "jrc_crm_backoffice_requests", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "business_unit_id"
    t.bigint "sales_order_id", null: false
    t.bigint "contract_id"
    t.bigint "contact_id"
    t.bigint "owner_id", null: false
    t.bigint "requested_by_id", null: false
    t.string "request_number", null: false
    t.string "request_kind", default: "fulfillment", null: false
    t.string "stage", default: "analysis", null: false
    t.string "status", default: "pending", null: false
    t.string "priority", default: "normal", null: false
    t.string "title", null: false
    t.text "description"
    t.datetime "due_at"
    t.datetime "completed_at"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "operations_queue_id"
    t.bigint "operations_sla_policy_id"
    t.datetime "sla_started_at"
    t.datetime "first_action_due_at"
    t.datetime "first_action_at"
    t.datetime "stage_due_at"
    t.datetime "sla_due_at"
    t.datetime "sla_paused_at"
    t.integer "sla_paused_seconds", default: 0, null: false
    t.integer "workflow_version", default: 1, null: false
    t.index ["account_id", "id"], name: "bo_contract_version_request_tenant", unique: true
    t.index ["account_id", "operations_queue_id", "status"], name: "idx_jrc_bko_queue_status"
    t.index ["account_id", "request_number"], name: "idx_jrc_crm_backoffice_number", unique: true
    t.index ["account_id", "sales_order_id", "request_kind"], name: "idx_jrc_crm_backoffice_order_kind", unique: true, where: "((request_kind)::text = 'fulfillment'::text)"
    t.index ["account_id", "sales_order_id"], name: "idx_jrc_crm_order_approval_source", unique: true, where: "(((request_kind)::text = 'approval'::text) AND ((metadata ->> 'source'::text) = 'order_approval'::text))"
    t.index ["account_id", "sla_due_at"], name: "idx_jrc_bko_sla_due"
    t.index ["account_id", "status", "stage"], name: "idx_jrc_crm_backoffice_queue"
    t.index ["account_id"], name: "index_jrc_crm_backoffice_requests_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_backoffice_requests_on_business_unit_id"
    t.index ["contact_id"], name: "index_jrc_crm_backoffice_requests_on_contact_id"
    t.index ["contract_id"], name: "index_jrc_crm_backoffice_requests_on_contract_id"
    t.index ["operations_queue_id"], name: "index_jrc_crm_backoffice_requests_on_operations_queue_id"
    t.index ["operations_sla_policy_id"], name: "index_jrc_crm_backoffice_requests_on_operations_sla_policy_id"
    t.index ["owner_id"], name: "index_jrc_crm_backoffice_requests_on_owner_id"
    t.index ["requested_by_id"], name: "index_jrc_crm_backoffice_requests_on_requested_by_id"
    t.index ["sales_order_id"], name: "index_jrc_crm_backoffice_requests_on_sales_order_id"
    t.check_constraint "workflow_version = ANY (ARRAY[1, 2])", name: "backoffice_workflow_version"
  end

  create_table "jrc_crm_business_units", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.string "code", null: false
    t.string "segment"
    t.boolean "active", default: true, null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "company_id"
    t.index ["account_id", "code"], name: "idx_jrc_crm_bu_account_code", unique: true
    t.index ["account_id", "company_id", "id"], name: "jrc_ap_unit_ref", unique: true
    t.index ["account_id", "company_id"], name: "idx_jrc_crm_bu_company"
    t.index ["account_id", "id"], name: "jrc_crm_bu_account_id_unique", unique: true
    t.index ["account_id"], name: "index_jrc_crm_business_units_on_account_id"
  end

  create_table "jrc_crm_campaigns", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "name"
    t.text "description"
    t.string "status", default: "active"
    t.bigint "pipeline_id"
    t.jsonb "settings"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_crm_campaigns_on_account_id"
    t.index ["status"], name: "index_jrc_crm_campaigns_on_status"
  end

  create_table "jrc_crm_commission_programs", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "business_unit_id"
    t.string "name", null: false
    t.string "release_condition", default: "order_approved", null: false
    t.date "starts_on"
    t.date "ends_on"
    t.boolean "active", default: true, null: false
    t.jsonb "rules", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_crm_commission_programs_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_commission_programs_on_business_unit_id"
  end

  create_table "jrc_crm_contract_items", force: :cascade do |t|
    t.bigint "contract_id", null: false
    t.bigint "product_id"
    t.string "name", null: false
    t.decimal "quantity", precision: 14, scale: 3, default: "1.0", null: false
    t.bigint "one_time_cents", default: 0, null: false
    t.bigint "monthly_cents", default: 0, null: false
    t.date "starts_on"
    t.string "status", default: "pending", null: false
    t.string "operational_identifier"
    t.jsonb "snapshot", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["contract_id"], name: "index_jrc_crm_contract_items_on_contract_id"
    t.index ["product_id"], name: "index_jrc_crm_contract_items_on_product_id"
  end

  create_table "jrc_crm_contract_templates", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.string "category"
    t.text "description"
    t.text "body", null: false
    t.jsonb "variables", default: [], null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "selection_rules", default: {}, null: false
    t.index ["account_id", "name"], name: "index_jrc_crm_contract_templates_on_account_id_and_name", unique: true
    t.index ["account_id"], name: "index_jrc_crm_contract_templates_on_account_id"
  end

  create_table "jrc_crm_contracts", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "sales_order_id", null: false
    t.bigint "deal_id"
    t.bigint "contact_id"
    t.bigint "owner_id", null: false
    t.string "contract_number", null: false
    t.string "status", default: "draft", null: false
    t.date "starts_on"
    t.date "ends_on"
    t.integer "term_months"
    t.string "renewal_type", default: "automatic"
    t.string "adjustment_index", default: "IPCA"
    t.bigint "monthly_cents", default: 0, null: false
    t.bigint "one_time_cents", default: 0, null: false
    t.date "next_adjustment_on"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "business_unit_id"
    t.string "contract_type"
    t.string "payment_condition"
    t.integer "due_day"
    t.boolean "auto_renew", default: false, null: false
    t.integer "renewal_notice_days", default: 30, null: false
    t.integer "renewal_term_months"
    t.bigint "contract_template_id"
    t.string "signature_status", default: "not_started", null: false
    t.string "signature_mode"
    t.string "signature_provider"
    t.string "signature_external_id"
    t.string "signed_by_name"
    t.datetime "signed_at"
    t.jsonb "lifecycle_metadata", default: {}, null: false
    t.text "content_override"
    t.bigint "source_contract_id"
    t.index ["account_id", "contract_number"], name: "idx_jrc_crm_contracts_account_number", unique: true
    t.index ["account_id", "id"], name: "bo_contract_version_contract_tenant", unique: true
    t.index ["account_id", "id"], name: "jrc_sd_r3_jrc_crm_contracts_account_ref", unique: true
    t.index ["account_id"], name: "index_jrc_crm_contracts_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_contracts_on_business_unit_id"
    t.index ["contact_id"], name: "index_jrc_crm_contracts_on_contact_id"
    t.index ["contract_template_id"], name: "index_jrc_crm_contracts_on_contract_template_id"
    t.index ["deal_id"], name: "index_jrc_crm_contracts_on_deal_id"
    t.index ["owner_id"], name: "index_jrc_crm_contracts_on_owner_id"
    t.index ["sales_order_id"], name: "index_jrc_crm_contracts_on_sales_order_id"
    t.index ["source_contract_id"], name: "index_jrc_crm_contracts_on_source_contract_id"
  end

  create_table "jrc_crm_custom_attribute_definitions", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "entity_type"
    t.string "name"
    t.string "key"
    t.string "attribute_type"
    t.jsonb "options"
    t.boolean "required", default: false
    t.boolean "active", default: true
    t.integer "position"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "entity_type"], name: "idx_jrc_crm_custom_attrs_account_entity"
    t.index ["account_id"], name: "index_jrc_crm_custom_attribute_definitions_on_account_id"
  end

  create_table "jrc_crm_deal_contacts", force: :cascade do |t|
    t.bigint "deal_id", null: false
    t.integer "contact_id", null: false
    t.string "role", default: "primary"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["deal_id", "contact_id"], name: "index_jrc_crm_deal_contacts_on_deal_id_and_contact_id", unique: true
  end

  create_table "jrc_crm_deal_conversations", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "deal_id", null: false
    t.integer "conversation_id", null: false
    t.integer "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_crm_deal_conversations_on_account_id"
    t.index ["conversation_id"], name: "index_jrc_crm_deal_conversations_on_conversation_id"
    t.index ["deal_id", "conversation_id"], name: "idx_jrc_crm_deal_conversations_uniq", unique: true
    t.index ["deal_id"], name: "index_jrc_crm_deal_conversations_on_deal_id"
  end

  create_table "jrc_crm_deal_products", force: :cascade do |t|
    t.bigint "deal_id"
    t.bigint "product_id"
    t.text "description_snapshot"
    t.integer "quantity", default: 1
    t.bigint "unit_price_cents"
    t.bigint "discount_cents", default: 0
    t.bigint "total_cents"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "commercial_gratuity", default: {}, null: false
    t.index ["deal_id"], name: "index_jrc_crm_deal_products_on_deal_id"
    t.index ["product_id"], name: "index_jrc_crm_deal_products_on_product_id"
  end

  create_table "jrc_crm_deals", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "pipeline_id", null: false
    t.bigint "stage_id", null: false
    t.integer "contact_id"
    t.bigint "organization_id"
    t.bigint "company_id"
    t.integer "owner_id", null: false
    t.bigint "team_id"
    t.string "title", null: false
    t.text "description"
    t.bigint "value_cents", default: 0, null: false
    t.string "currency", default: "BRL", null: false
    t.string "source"
    t.string "status", default: "open", null: false
    t.decimal "probability", precision: 5, scale: 2
    t.datetime "expected_close_at"
    t.datetime "won_at"
    t.datetime "lost_at"
    t.bigint "lost_reason_id"
    t.text "lost_reason_note"
    t.bigint "lead_id"
    t.jsonb "custom_attributes", default: {}
    t.jsonb "metadata", default: {}
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "legacy_sales_opportunity_id"
    t.string "product_name"
    t.string "temperature", default: "warm", null: false
    t.string "conversion_key"
    t.bigint "business_unit_id"
    t.index ["account_id", "conversion_key"], name: "idx_jrc_crm_deals_account_conversion", unique: true, where: "(conversion_key IS NOT NULL)"
    t.index ["account_id", "legacy_sales_opportunity_id"], name: "idx_jrc_crm_deals_legacy_sales", unique: true, where: "(legacy_sales_opportunity_id IS NOT NULL)"
    t.index ["account_id"], name: "index_jrc_crm_deals_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_deals_on_business_unit_id"
    t.index ["company_id"], name: "index_jrc_crm_deals_on_company_id"
    t.index ["expected_close_at"], name: "index_jrc_crm_deals_on_expected_close_at"
    t.index ["lead_id"], name: "index_jrc_crm_deals_on_lead_id"
    t.index ["organization_id"], name: "index_jrc_crm_deals_on_organization_id"
    t.index ["owner_id"], name: "index_jrc_crm_deals_on_owner_id"
    t.index ["pipeline_id"], name: "index_jrc_crm_deals_on_pipeline_id"
    t.index ["stage_id"], name: "index_jrc_crm_deals_on_stage_id"
    t.index ["status"], name: "index_jrc_crm_deals_on_status"
    t.index ["team_id"], name: "index_jrc_crm_deals_on_team_id"
  end

  create_table "jrc_crm_follow_ups", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "deal_id"
    t.bigint "lead_id"
    t.integer "user_id"
    t.string "title"
    t.text "description"
    t.datetime "due_at"
    t.boolean "is_completed", default: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_crm_follow_ups_on_account_id"
    t.index ["deal_id"], name: "index_jrc_crm_follow_ups_on_deal_id"
    t.index ["user_id"], name: "index_jrc_crm_follow_ups_on_user_id"
  end

  create_table "jrc_crm_import_batches", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "user_id"
    t.string "file_name"
    t.string "import_type", default: "leads"
    t.integer "row_count"
    t.integer "success_count", default: 0
    t.integer "error_count", default: 0
    t.integer "duplicate_count", default: 0
    t.string "status", default: "pending"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_crm_import_batches_on_account_id"
    t.index ["status"], name: "index_jrc_crm_import_batches_on_status"
    t.index ["user_id"], name: "index_jrc_crm_import_batches_on_user_id"
  end

  create_table "jrc_crm_import_row_errors", force: :cascade do |t|
    t.bigint "batch_id"
    t.integer "row_number"
    t.jsonb "row_data"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.index ["batch_id"], name: "index_jrc_crm_import_row_errors_on_batch_id"
  end

  create_table "jrc_crm_invoices", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "business_unit_id"
    t.bigint "contact_id"
    t.bigint "sales_order_id"
    t.bigint "contract_id"
    t.string "invoice_number", null: false
    t.string "status", default: "draft", null: false
    t.date "competence_on"
    t.date "issued_on"
    t.date "due_on", null: false
    t.bigint "subtotal_cents", default: 0, null: false
    t.bigint "discount_cents", default: 0, null: false
    t.bigint "tax_cents", default: 0, null: false
    t.bigint "total_cents", default: 0, null: false
    t.bigint "balance_cents", default: 0, null: false
    t.string "payment_method"
    t.jsonb "snapshot", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "invoice_number"], name: "idx_jrc_crm_invoice_number", unique: true
    t.index ["account_id"], name: "index_jrc_crm_invoices_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_invoices_on_business_unit_id"
    t.index ["contact_id"], name: "index_jrc_crm_invoices_on_contact_id"
    t.index ["contract_id"], name: "index_jrc_crm_invoices_on_contract_id"
    t.index ["sales_order_id"], name: "index_jrc_crm_invoices_on_sales_order_id"
  end

  create_table "jrc_crm_leads", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "owner_id", null: false
    t.integer "contact_id"
    t.integer "conversation_id"
    t.bigint "team_id"
    t.string "name", null: false
    t.string "company_name"
    t.string "email"
    t.string "phone"
    t.string "source"
    t.string "temperature", default: "warm", null: false
    t.string "status", default: "new"
    t.integer "score", default: 0
    t.text "notes"
    t.jsonb "custom_attributes"
    t.datetime "converted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "idempotency_key"
    t.datetime "classified_at"
    t.bigint "business_unit_id"
    t.bigint "company_id"
    t.index ["account_id", "company_id"], name: "index_jrc_crm_leads_on_account_id_and_company_id"
    t.index ["account_id", "idempotency_key"], name: "idx_jrc_crm_leads_account_idempotency", unique: true, where: "(idempotency_key IS NOT NULL)"
    t.index ["account_id"], name: "index_jrc_crm_leads_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_leads_on_business_unit_id"
    t.index ["contact_id"], name: "index_jrc_crm_leads_on_contact_id"
    t.index ["conversation_id"], name: "index_jrc_crm_leads_on_conversation_id"
    t.index ["email"], name: "index_jrc_crm_leads_on_email"
    t.index ["owner_id"], name: "index_jrc_crm_leads_on_owner_id"
    t.index ["phone"], name: "index_jrc_crm_leads_on_phone"
    t.index ["status"], name: "index_jrc_crm_leads_on_status"
    t.index ["team_id"], name: "index_jrc_crm_leads_on_team_id"
  end

  create_table "jrc_crm_lost_reasons", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "legacy_sales_loss_reason_id"
    t.index ["account_id", "legacy_sales_loss_reason_id"], name: "idx_jrc_crm_reasons_legacy_sales", unique: true, where: "(legacy_sales_loss_reason_id IS NOT NULL)"
    t.index ["account_id", "name"], name: "index_jrc_crm_lost_reasons_on_account_id_and_name", unique: true
  end

  create_table "jrc_crm_order_items", force: :cascade do |t|
    t.bigint "sales_order_id", null: false
    t.bigint "product_id"
    t.string "name", null: false
    t.decimal "quantity", precision: 14, scale: 3, default: "1.0", null: false
    t.bigint "unit_cents", default: 0, null: false
    t.bigint "discount_cents", default: 0, null: false
    t.bigint "one_time_cents", default: 0, null: false
    t.bigint "recurring_cents", default: 0, null: false
    t.jsonb "snapshot", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_id"], name: "index_jrc_crm_order_items_on_product_id"
    t.index ["sales_order_id"], name: "index_jrc_crm_order_items_on_sales_order_id"
  end

  create_table "jrc_crm_organizations", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "owner_id"
    t.string "name", null: false
    t.string "domain"
    t.string "phone"
    t.string "website"
    t.text "description"
    t.boolean "active", default: true, null: false
    t.jsonb "custom_attributes", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "company_id"
    t.index ["account_id", "company_id"], name: "index_jrc_crm_organizations_on_account_id_and_company_id"
    t.index ["account_id", "id"], name: "jrc_master_jrc_crm_organizations_account_id", unique: true
    t.index ["account_id"], name: "index_jrc_crm_organizations_on_account_id"
    t.index ["active"], name: "index_jrc_crm_organizations_on_active"
    t.index ["name"], name: "index_jrc_crm_organizations_on_name"
    t.index ["owner_id"], name: "index_jrc_crm_organizations_on_owner_id"
  end

  create_table "jrc_crm_payments", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "business_unit_id"
    t.bigint "invoice_id", null: false
    t.bigint "amount_cents", null: false
    t.datetime "paid_at", null: false
    t.string "method"
    t.string "external_id"
    t.string "reconciliation_status", default: "pending", null: false
    t.bigint "interest_cents", default: 0, null: false
    t.bigint "penalty_cents", default: 0, null: false
    t.bigint "discount_cents", default: 0, null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "external_id"], name: "idx_jrc_crm_payment_external", unique: true, where: "(external_id IS NOT NULL)"
    t.index ["account_id"], name: "index_jrc_crm_payments_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_payments_on_business_unit_id"
    t.index ["invoice_id"], name: "index_jrc_crm_payments_on_invoice_id"
  end

  create_table "jrc_crm_pipelines", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "name", null: false
    t.string "key", null: false
    t.boolean "active", default: true, null: false
    t.integer "position", null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "legacy_sales_pipeline_id"
    t.index ["account_id", "key"], name: "index_jrc_crm_pipelines_on_account_id_and_key", unique: true
    t.index ["account_id", "legacy_sales_pipeline_id"], name: "idx_jrc_crm_pipelines_legacy_sales", unique: true, where: "(legacy_sales_pipeline_id IS NOT NULL)"
  end

  create_table "jrc_crm_products", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "name", null: false
    t.string "sku"
    t.string "category"
    t.text "description"
    t.bigint "unit_price_cents", default: 0
    t.string "currency", default: "BRL"
    t.boolean "active", default: true, null: false
    t.jsonb "metadata", default: {}, null: false
    t.jsonb "custom_attributes", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "product_type", default: "service", null: false
    t.string "subcategory"
    t.jsonb "tags", default: [], null: false
    t.string "sales_unit", default: "unidade", null: false
    t.string "billing_model", default: "one_time", null: false
    t.bigint "cost_cents", default: 0, null: false
    t.bigint "setup_fee_cents", default: 0, null: false
    t.bigint "minimum_price_cents", default: 0, null: false
    t.decimal "tax_rate", precision: 6, scale: 2, default: "0.0", null: false
    t.decimal "commission_rate", precision: 6, scale: 2, default: "0.0", null: false
    t.decimal "included_quantity", precision: 14, scale: 2, default: "0.0", null: false
    t.string "included_unit"
    t.bigint "overage_unit_price_cents", default: 0, null: false
    t.integer "minimum_quantity", default: 1, null: false
    t.boolean "allow_variable_quantity", default: true, null: false
    t.integer "activation_days", default: 0, null: false
    t.integer "validation_period_days", default: 0, null: false
    t.boolean "rollover_allowance", default: false, null: false
    t.integer "contract_term_months", default: 12, null: false
    t.decimal "maximum_discount_percent", precision: 6, scale: 2, default: "20.0", null: false
    t.decimal "discount_approval_percent", precision: 6, scale: 2, default: "10.0", null: false
    t.string "renewal_type", default: "automatic", null: false
    t.string "adjustment_index", default: "IPCA", null: false
    t.integer "adjustment_period_months", default: 12, null: false
    t.decimal "cancellation_penalty_percent", precision: 6, scale: 2, default: "0.0", null: false
    t.boolean "allow_standalone_sale", default: true, null: false
    t.boolean "requires_contract", default: false, null: false
    t.string "fiscal_service_code"
    t.jsonb "available_for", default: [], null: false
    t.jsonb "integrations", default: [], null: false
    t.string "proposal_template_name"
    t.string "contract_template_name"
    t.text "sales_notes"
    t.text "technical_requirements"
    t.text "scope_included"
    t.text "scope_excluded"
    t.bigint "business_unit_id"
    t.jsonb "document_rules", default: [], null: false
    t.index ["account_id", "billing_model"], name: "idx_jrc_crm_products_account_billing"
    t.index ["account_id", "product_type"], name: "idx_jrc_crm_products_account_type"
    t.index ["account_id", "sku"], name: "idx_jrc_crm_products_account_sku"
    t.index ["account_id"], name: "index_jrc_crm_products_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_products_on_business_unit_id"
  end

  create_table "jrc_crm_proposal_events", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "proposal_id", null: false
    t.integer "user_id"
    t.string "event_type", null: false
    t.text "description"
    t.jsonb "metadata", default: {}
    t.datetime "created_at", null: false
    t.index ["account_id"], name: "index_jrc_crm_proposal_events_on_account_id"
    t.index ["event_type"], name: "index_jrc_crm_proposal_events_on_event_type"
    t.index ["proposal_id"], name: "index_jrc_crm_proposal_events_on_proposal_id"
  end

  create_table "jrc_crm_proposal_items", force: :cascade do |t|
    t.bigint "proposal_id", null: false
    t.bigint "product_id"
    t.string "name_snapshot", null: false
    t.text "description_snapshot"
    t.integer "quantity", default: 1, null: false
    t.bigint "unit_price_cents", default: 0, null: false
    t.bigint "discount_cents", default: 0, null: false
    t.bigint "total_cents", default: 0, null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "billing_model", default: "one_time", null: false
    t.string "unit_name", default: "unidade", null: false
    t.bigint "setup_fee_cents", default: 0, null: false
    t.bigint "recurring_total_cents", default: 0, null: false
    t.bigint "initial_total_cents", default: 0, null: false
    t.decimal "included_quantity", precision: 14, scale: 2, default: "0.0", null: false
    t.string "included_unit"
    t.bigint "overage_unit_price_cents", default: 0, null: false
    t.integer "activation_days", default: 0, null: false
    t.integer "validation_period_days", default: 0, null: false
    t.jsonb "commercial_gratuity", default: {}, null: false
    t.index ["product_id"], name: "index_jrc_crm_proposal_items_on_product_id"
    t.index ["proposal_id"], name: "index_jrc_crm_proposal_items_on_proposal_id"
  end

  create_table "jrc_crm_proposals", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "deal_id"
    t.integer "owner_id", null: false
    t.string "title", null: false
    t.string "status", default: "draft", null: false
    t.bigint "subtotal_cents", default: 0, null: false
    t.bigint "discount_cents", default: 0, null: false
    t.bigint "total_cents", default: 0, null: false
    t.string "public_token_digest", null: false
    t.datetime "public_token_expires_at"
    t.datetime "public_token_revoked_at"
    t.text "notes"
    t.text "customer_notes"
    t.datetime "sent_at"
    t.datetime "viewed_at"
    t.datetime "accepted_at"
    t.datetime "rejected_at"
    t.datetime "canceled_at"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "solution_description"
    t.bigint "implementation_cents", default: 0, null: false
    t.bigint "monthly_cents", default: 0, null: false
    t.date "valid_until"
    t.integer "term_months", default: 12, null: false
    t.text "commercial_notes"
    t.text "next_steps"
    t.string "last_sent_channel"
    t.bigint "last_sent_message_id"
    t.integer "last_sent_conversation_id"
    t.string "proposal_number", null: false
    t.integer "version_number", default: 1, null: false
    t.string "issuer_company_name", default: "Grupo JRC", null: false
    t.string "issuer_tax_id"
    t.string "issuer_unit"
    t.string "payment_method"
    t.integer "billing_day"
    t.integer "first_billing_days", default: 0, null: false
    t.boolean "taxes_included", default: true, null: false
    t.string "annual_adjustment_index", default: "IPCA", null: false
    t.string "renewal_type", default: "automatic", null: false
    t.decimal "cancellation_penalty_percent", precision: 6, scale: 2, default: "0.0", null: false
    t.string "approval_status", default: "not_required", null: false
    t.string "commercial_approval_status", default: "not_required", null: false
    t.string "financial_approval_status", default: "not_required", null: false
    t.string "technical_approval_status", default: "not_required", null: false
    t.integer "viewed_count", default: 0, null: false
    t.datetime "last_viewed_at"
    t.string "accepted_by_name"
    t.string "accepted_by_document"
    t.string "accepted_from_ip"
    t.string "accepted_user_agent"
    t.datetime "locked_at"
    t.boolean "follow_up_enabled", default: true, null: false
    t.integer "follow_up_days", default: 3, null: false
    t.bigint "shipping_cents", default: 0, null: false
    t.string "shipping_mode", default: "not_applicable", null: false
    t.string "payment_condition", default: "cash", null: false
    t.bigint "down_payment_cents", default: 0, null: false
    t.integer "installments_count", default: 1, null: false
    t.boolean "has_monthly_fee", default: true, null: false
    t.boolean "shipping_in_installments", default: true, null: false
    t.bigint "business_unit_id"
    t.bigint "company_id"
    t.bigint "contact_id"
    t.integer "financial_version", default: 2, null: false
    t.index ["account_id", "proposal_number"], name: "idx_jrc_crm_proposals_account_number", unique: true
    t.index ["account_id"], name: "index_jrc_crm_proposals_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_proposals_on_business_unit_id"
    t.index ["company_id"], name: "index_jrc_crm_proposals_on_company_id"
    t.index ["contact_id"], name: "index_jrc_crm_proposals_on_contact_id"
    t.index ["deal_id"], name: "index_jrc_crm_proposals_on_deal_id"
    t.index ["last_sent_conversation_id"], name: "index_jrc_crm_proposals_on_last_sent_conversation_id"
    t.index ["last_sent_message_id"], name: "index_jrc_crm_proposals_on_last_sent_message_id"
    t.index ["public_token_digest"], name: "index_jrc_crm_proposals_on_public_token_digest", unique: true
    t.index ["status"], name: "index_jrc_crm_proposals_on_status"
  end

  create_table "jrc_crm_sales_commissions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "sales_order_id", null: false
    t.bigint "user_id", null: false
    t.bigint "base_cents", default: 0, null: false
    t.decimal "rate_percent", precision: 7, scale: 3, default: "0.0", null: false
    t.bigint "commission_cents", default: 0, null: false
    t.string "status", default: "forecast", null: false
    t.datetime "released_at"
    t.datetime "paid_at"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "business_unit_id"
    t.bigint "commission_program_id"
    t.jsonb "calculation", default: {}, null: false
    t.decimal "goal_attainment_percent", precision: 8, scale: 3
    t.decimal "share_percent", precision: 8, scale: 3, default: "100.0", null: false
    t.string "event_key"
    t.datetime "accrued_at"
    t.index ["account_id", "sales_order_id", "user_id"], name: "idx_jrc_crm_commission_unique", unique: true
    t.index ["account_id"], name: "index_jrc_crm_sales_commissions_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_sales_commissions_on_business_unit_id"
    t.index ["commission_program_id"], name: "index_jrc_crm_sales_commissions_on_commission_program_id"
    t.index ["event_key"], name: "index_jrc_crm_sales_commissions_on_event_key"
    t.index ["sales_order_id"], name: "index_jrc_crm_sales_commissions_on_sales_order_id"
    t.index ["user_id"], name: "index_jrc_crm_sales_commissions_on_user_id"
  end

  create_table "jrc_crm_sales_goals", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id"
    t.date "period_start", null: false
    t.date "period_end", null: false
    t.bigint "target_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "business_unit_id"
    t.string "scope_kind", default: "user", null: false
    t.bigint "product_id"
    t.string "metric", default: "revenue", null: false
    t.bigint "target_quantity"
    t.string "name"
    t.text "description"
    t.string "status", default: "draft", null: false
    t.string "period_kind", default: "monthly", null: false
    t.string "calculation_method", default: "approved_orders", null: false
    t.string "currency", default: "BRL", null: false
    t.bigint "team_id"
    t.jsonb "allocations", default: [], null: false
    t.jsonb "product_targets", default: [], null: false
    t.jsonb "indicators", default: [], null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "published_at"
    t.index ["account_id", "status"], name: "index_jrc_crm_sales_goals_on_account_id_and_status"
    t.index ["account_id", "user_id", "period_start", "period_end"], name: "idx_jrc_crm_goals_period", unique: true
    t.index ["account_id"], name: "index_jrc_crm_sales_goals_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_sales_goals_on_business_unit_id"
    t.index ["product_id"], name: "index_jrc_crm_sales_goals_on_product_id"
    t.index ["team_id"], name: "index_jrc_crm_sales_goals_on_team_id"
    t.index ["user_id"], name: "index_jrc_crm_sales_goals_on_user_id"
  end

  create_table "jrc_crm_sales_orders", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "deal_id"
    t.bigint "proposal_id"
    t.bigint "contact_id"
    t.bigint "owner_id", null: false
    t.string "order_number", null: false
    t.string "status", default: "pending", null: false
    t.bigint "products_cents", default: 0, null: false
    t.bigint "shipping_cents", default: 0, null: false
    t.bigint "discount_cents", default: 0, null: false
    t.bigint "total_cents", default: 0, null: false
    t.bigint "monthly_cents", default: 0, null: false
    t.string "payment_condition"
    t.string "payment_method"
    t.bigint "down_payment_cents", default: 0, null: false
    t.integer "installments_count", default: 1, null: false
    t.datetime "sold_at"
    t.datetime "closed_at"
    t.text "notes"
    t.jsonb "snapshot", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "business_unit_id"
    t.string "source_type", default: "proposal", null: false
    t.string "order_origin", default: "direct_sale", null: false
    t.integer "proposal_version"
    t.bigint "created_by_id"
    t.index ["account_id", "order_number"], name: "idx_jrc_crm_orders_account_number", unique: true
    t.index ["account_id", "order_origin"], name: "idx_jrc_crm_orders_account_origin"
    t.index ["account_id"], name: "index_jrc_crm_sales_orders_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_sales_orders_on_business_unit_id"
    t.index ["contact_id"], name: "index_jrc_crm_sales_orders_on_contact_id"
    t.index ["created_by_id"], name: "index_jrc_crm_sales_orders_on_created_by_id"
    t.index ["deal_id"], name: "index_jrc_crm_sales_orders_on_deal_id"
    t.index ["owner_id"], name: "index_jrc_crm_sales_orders_on_owner_id"
    t.index ["proposal_id"], name: "index_jrc_crm_sales_orders_on_proposal_id"
  end

  create_table "jrc_crm_stages", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "pipeline_id", null: false
    t.string "name", null: false
    t.string "key", null: false
    t.integer "position", null: false
    t.string "color"
    t.decimal "probability", precision: 5, scale: 2
    t.boolean "is_terminal", default: false, null: false
    t.boolean "is_won", default: false, null: false
    t.boolean "is_lost", default: false, null: false
    t.boolean "requires_handoff", default: false, null: false
    t.boolean "active", default: true, null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "legacy_sales_stage_id"
    t.index ["account_id", "legacy_sales_stage_id"], name: "idx_jrc_crm_stages_legacy_sales", unique: true, where: "(legacy_sales_stage_id IS NOT NULL)"
    t.index ["account_id"], name: "index_jrc_crm_stages_on_account_id"
    t.index ["pipeline_id", "key"], name: "index_jrc_crm_stages_on_pipeline_id_and_key", unique: true
  end

  create_table "jrc_crm_team_scopes", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "team_id", null: false
    t.bigint "company_id"
    t.bigint "business_unit_id"
    t.string "scope", default: "GROUP", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "business_unit_id"], name: "idx_jrc_crm_team_scope_unit"
    t.index ["account_id", "company_id"], name: "idx_jrc_crm_team_scope_company"
    t.index ["account_id", "team_id"], name: "idx_jrc_crm_team_scope_team"
    t.index ["account_id"], name: "index_jrc_crm_team_scopes_on_account_id"
    t.index ["team_id", "business_unit_id"], name: "idx_jrc_crm_team_scope_unit_unique", unique: true, where: "(((scope)::text = 'BUSINESS_UNIT'::text) AND (active = true))"
    t.index ["team_id", "company_id"], name: "idx_jrc_crm_team_scope_company_unique", unique: true, where: "(((scope)::text = 'COMPANY'::text) AND (active = true))"
    t.index ["team_id"], name: "idx_jrc_crm_team_scope_group_unique", unique: true, where: "(((scope)::text = 'GROUP'::text) AND (active = true))"
    t.index ["team_id"], name: "index_jrc_crm_team_scopes_on_team_id"
    t.check_constraint "scope::text = 'GROUP'::text AND company_id IS NULL AND business_unit_id IS NULL OR scope::text = 'COMPANY'::text AND company_id IS NOT NULL AND business_unit_id IS NULL OR scope::text = 'BUSINESS_UNIT'::text AND business_unit_id IS NOT NULL", name: "jrc_crm_team_scope_shape"
  end

  create_table "jrc_crm_user_business_units", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "business_unit_id"
    t.bigint "user_id", null: false
    t.string "scope", default: "OWN", null: false
    t.jsonb "permissions", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "company_id"
    t.bigint "team_id"
    t.boolean "active", default: true, null: false
    t.boolean "structure_managed", default: false, null: false
    t.index "account_id, user_id, COALESCE(team_id, (0)::bigint)", name: "idx_jrc_crm_user_scope_group_unique", unique: true, where: "((structure_managed = true) AND (active = true) AND ((scope)::text = 'GROUP'::text))"
    t.index "account_id, user_id, COALESCE(team_id, (0)::bigint), business_unit_id", name: "idx_jrc_crm_user_scope_unit_unique", unique: true, where: "((structure_managed = true) AND (active = true) AND ((scope)::text = 'BUSINESS_UNIT'::text))"
    t.index "account_id, user_id, COALESCE(team_id, (0)::bigint), company_id", name: "idx_jrc_crm_user_scope_company_unique", unique: true, where: "((structure_managed = true) AND (active = true) AND ((scope)::text = 'COMPANY'::text))"
    t.index ["account_id", "business_unit_id"], name: "idx_jrc_crm_user_scope_unit"
    t.index ["account_id", "company_id"], name: "idx_jrc_crm_user_scope_company"
    t.index ["account_id", "team_id"], name: "idx_jrc_crm_user_scope_team"
    t.index ["account_id", "user_id"], name: "idx_jrc_crm_user_scope_user"
    t.index ["account_id"], name: "index_jrc_crm_user_business_units_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_crm_user_business_units_on_business_unit_id"
    t.index ["user_id"], name: "index_jrc_crm_user_business_units_on_user_id"
    t.check_constraint "structure_managed = false OR scope::text = 'GROUP'::text AND company_id IS NULL AND business_unit_id IS NULL OR scope::text = 'COMPANY'::text AND company_id IS NOT NULL AND business_unit_id IS NULL OR scope::text = 'BUSINESS_UNIT'::text AND business_unit_id IS NOT NULL", name: "jrc_crm_user_scope_shape"
  end

  create_table "jrc_customer_economic_groups", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.text "name", null: false
    t.text "description"
    t.bigint "principal_company_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "account_id, md5(name)", name: "customer_economic_group_name", unique: true
    t.index ["account_id"], name: "index_jrc_customer_economic_groups_on_account_id"
  end

  create_table "jrc_customer_segment_overrides", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "taxonomy_id", null: false
    t.bigint "company_id"
    t.integer "contact_id"
    t.string "mode", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_customer_segment_overrides_on_account_id"
    t.index ["company_id"], name: "index_jrc_customer_segment_overrides_on_company_id"
    t.index ["contact_id"], name: "index_jrc_customer_segment_overrides_on_contact_id"
    t.index ["taxonomy_id", "company_id"], name: "customer_segment_company_override", unique: true, where: "(company_id IS NOT NULL)"
    t.index ["taxonomy_id", "contact_id"], name: "customer_segment_contact_override", unique: true, where: "(contact_id IS NOT NULL)"
    t.index ["taxonomy_id"], name: "index_jrc_customer_segment_overrides_on_taxonomy_id"
    t.check_constraint "(company_id IS NULL) <> (contact_id IS NULL)", name: "customer_segment_override_subject"
    t.check_constraint "mode::text = ANY (ARRAY['include'::character varying::text, 'exclude'::character varying::text])", name: "customer_segment_override_mode"
  end

  create_table "jrc_customer_signing_identities", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "created_by_id", null: false
    t.text "personal_tax_identifier", null: false
    t.string "lookup_digest", null: false
    t.integer "revision", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "contact_id"], name: "jrc_signing_contact_once", unique: true
    t.index ["account_id", "id"], name: "jrc_signing_identity_tenant_ref", unique: true
    t.index ["account_id", "lookup_digest"], name: "jrc_signing_identifier_once", unique: true
    t.index ["account_id"], name: "index_jrc_customer_signing_identities_on_account_id"
    t.index ["contact_id"], name: "index_jrc_customer_signing_identities_on_contact_id"
    t.index ["created_by_id"], name: "index_jrc_customer_signing_identities_on_created_by_id"
    t.check_constraint "revision > 0", name: "jrc_signing_identity_revision"
  end

  create_table "jrc_customer_taxonomies", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "kind", null: false
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.string "selection_mode", default: "classification", null: false
    t.jsonb "criteria", default: {"match" => "all", "rules" => []}, null: false
    t.string "modules", default: [], null: false, array: true
    t.index "account_id, kind, lower((name)::text)", name: "idx_jrc_customer_taxonomies_unique", unique: true
    t.index ["account_id", "kind", "active", "position"], name: "idx_jrc_customer_taxonomies_directory"
    t.check_constraint "kind::text = 'segment'::text", name: "jrc_customer_taxonomy_kind"
    t.check_constraint "selection_mode::text = ANY (ARRAY['classification'::character varying::text, 'dynamic'::character varying::text])", name: "customer_segment_selection_mode"
  end

  create_table "jrc_flow_connections", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "public_id", null: false
    t.string "name", null: false
    t.string "base_url", null: false
    t.bigint "remote_account_id", null: false
    t.bigint "bot_id"
    t.bigint "dashboard_app_id"
    t.boolean "enabled", default: false, null: false
    t.jsonb "inbox_ids", default: [], null: false
    t.jsonb "catalog", default: {}, null: false
    t.text "credential_ciphertext"
    t.datetime "verified_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "base_url", "remote_account_id"], name: "idx_jrc_connection_destination", unique: true
    t.index ["account_id"], name: "index_jrc_flow_connections_on_account_id"
    t.index ["public_id"], name: "index_jrc_flow_connections_on_public_id", unique: true
  end

  create_table "jrc_flow_effect_receipts", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "conversation_id", null: false
    t.uuid "organization_id", null: false
    t.uuid "operation_id", null: false
    t.bigint "remote_conversation_id", null: false
    t.bigint "remote_contact_id", null: false
    t.bigint "contact_inbox_id", null: false
    t.bigint "actor_user_id", null: false
    t.string "routing_source_hash", limit: 64, null: false
    t.string "request_hash", limit: 64, null: false
    t.string "dispatch_proof_hash", limit: 64, null: false
    t.string "operation", null: false
    t.bigint "resource_id"
    t.bigint "message_id"
    t.string "resource_revision", limit: 64
    t.bigint "control_revision_before", null: false
    t.bigint "control_revision_after", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "domain_result"
    t.index ["account_id", "organization_id", "operation_id"], name: "jrc_effect_receipt_identity", unique: true
    t.index ["account_id"], name: "index_jrc_flow_effect_receipts_on_account_id"
    t.index ["conversation_id"], name: "index_jrc_flow_effect_receipts_on_conversation_id"
    t.index ["inbox_id"], name: "index_jrc_flow_effect_receipts_on_inbox_id"
    t.index ["message_id"], name: "index_jrc_flow_effect_receipts_on_message_id", unique: true, where: "(message_id IS NOT NULL)"
    t.check_constraint "(operation::text = 'domain'::text) = (domain_result IS NOT NULL) AND (domain_result IS NULL OR jsonb_typeof(domain_result) = 'object'::text AND octet_length(domain_result::text) <= 4096)", name: "jrc_effect_domain_result"
    t.check_constraint "(operation::text = 'note'::text) = (message_id IS NOT NULL)", name: "jrc_effect_message"
    t.check_constraint "(operation::text = ANY (ARRAY['tag'::character varying::text, 'attribute'::character varying::text])) AND resource_id IS NOT NULL AND resource_revision IS NOT NULL OR (operation::text <> ALL (ARRAY['tag'::character varying::text, 'attribute'::character varying::text])) AND resource_id IS NULL AND resource_revision IS NULL", name: "jrc_effect_resource"
    t.check_constraint "control_revision_before >= 0 AND control_revision_after >= control_revision_before", name: "jrc_effect_revision"
    t.check_constraint "operation::text = ANY (ARRAY['tag'::character varying::text, 'attribute'::character varying::text, 'note'::character varying::text, 'resolve'::character varying::text, 'domain'::character varying::text])", name: "jrc_effect_operation"
  end

  create_table "jrc_flow_native_bindings", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "registration_id", null: false
    t.bigint "inbox_id", null: false
    t.uuid "integration_id", null: false
    t.uuid "channel_id", null: false
    t.string "transport", null: false
    t.string "provider"
    t.integer "registration_revision", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["registration_id", "inbox_id"], name: "jrc_flow_binding_inbox_unique", unique: true
    t.index ["registration_id", "integration_id"], name: "jrc_flow_binding_integration_unique", unique: true
    t.check_constraint "(transport::text = ANY (ARRAY['BROKER_TRANSPORT'::character varying::text, 'CENTRAL_TRANSPORT'::character varying::text])) AND registration_revision > 0", name: "jrc_flow_binding_transport_revision"
  end

  create_table "jrc_flow_native_configurations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id", null: false
    t.string "broker_origin", null: false
    t.string "host_origin", null: false
    t.uuid "organization_id", null: false
    t.uuid "credential_id", null: false
    t.integer "credential_revision", null: false
    t.integer "destination_revision", null: false
    t.integer "account_credential_version", null: false
    t.integer "revision", null: false
    t.text "encrypted_outbound_credential", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_flow_native_configurations_on_account_id", unique: true
    t.index ["created_by_id"], name: "index_jrc_flow_native_configurations_on_created_by_id"
    t.check_constraint "revision > 0 AND credential_revision > 0 AND destination_revision > 0 AND account_credential_version > 0", name: "jrc_flow_configuration_revisions_positive"
  end

  create_table "jrc_flow_native_installations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "registration_id", null: false
    t.uuid "grant_id", null: false
    t.integer "generation", default: 1, null: false
    t.string "state", default: "PENDING", null: false
    t.jsonb "tuple", null: false
    t.string "tuple_digest", null: false
    t.uuid "operation_nonce", null: false
    t.uuid "proof_nonce"
    t.string "callback_digest", null: false
    t.text "encrypted_callback", null: false
    t.text "encrypted_grant"
    t.text "encrypted_transfer_nonce"
    t.text "encrypted_renew_callback"
    t.text "encrypted_revoke_bearer"
    t.datetime "lease_until"
    t.datetime "operation_expires_at"
    t.datetime "expires_at"
    t.datetime "revoked_at"
    t.boolean "remote_revoke_pending", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "grant_id"], name: "jrc_flow_installation_account_grant", unique: true
    t.index ["account_id"], name: "index_jrc_flow_native_installations_on_account_id"
    t.index ["callback_digest"], name: "index_jrc_flow_native_installations_on_callback_digest", unique: true
    t.index ["created_by_id"], name: "index_jrc_flow_native_installations_on_created_by_id"
    t.index ["operation_nonce"], name: "index_jrc_flow_native_installations_on_operation_nonce", unique: true
    t.index ["registration_id"], name: "index_jrc_flow_native_installations_on_registration_id"
    t.check_constraint "(state::text <> ALL (ARRAY['ACTIVE'::character varying::text, 'RENEWING'::character varying::text])) OR encrypted_grant IS NOT NULL AND expires_at IS NOT NULL", name: "jrc_flow_installation_active_complete"
    t.check_constraint "generation > 0 AND (state::text = ANY (ARRAY['PENDING'::character varying::text, 'ACTIVE'::character varying::text, 'RENEWING'::character varying::text, 'UNKNOWN'::character varying::text, 'REVOKED'::character varying::text])) AND tuple_digest::text ~ '^[a-f0-9]{64}$'::text AND callback_digest::text ~ '^[a-f0-9]{64}$'::text", name: "jrc_flow_installation_valid"
    t.check_constraint "state::text <> 'REVOKED'::text OR encrypted_grant IS NULL AND encrypted_callback = ''::text AND encrypted_renew_callback IS NULL AND revoked_at IS NOT NULL", name: "jrc_flow_installation_revoked_cipher"
  end

  create_table "jrc_flow_native_registrations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "account_user_id"
    t.string "broker_origin", null: false
    t.string "host_origin", null: false
    t.uuid "organization_id", null: false
    t.uuid "challenge_id", null: false
    t.uuid "broker_registration_id"
    t.uuid "credential_id", null: false
    t.integer "credential_revision", null: false
    t.integer "destination_revision", null: false
    t.integer "account_credential_version", null: false
    t.integer "revision", default: 1, null: false
    t.integer "broker_registration_revision"
    t.string "state", default: "PENDING", null: false
    t.jsonb "tuple", null: false
    t.text "encrypted_outbound_credential"
    t.text "encrypted_pending_callback"
    t.string "callback_digest"
    t.uuid "confirmation_nonce"
    t.datetime "expires_at", null: false
    t.datetime "credential_expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "broker_origin", "challenge_id"], name: "jrc_flow_reg_challenge_unique", unique: true
    t.index ["account_id", "id"], name: "jrc_flow_reg_account_id", unique: true
    t.index ["account_id"], name: "index_jrc_flow_native_registrations_on_account_id"
    t.index ["account_id"], name: "jrc_flow_active_account_unique", unique: true, where: "((state)::text = 'ACTIVE'::text)"
    t.index ["account_user_id"], name: "index_jrc_flow_native_registrations_on_account_user_id"
    t.index ["callback_digest"], name: "jrc_flow_callback_digest_unique", unique: true, where: "(callback_digest IS NOT NULL)"
    t.index ["created_by_id"], name: "index_jrc_flow_native_registrations_on_created_by_id"
    t.check_constraint "(state::text <> ALL (ARRAY['CANCELED'::character varying::text, 'REVOKED'::character varying::text])) OR callback_digest IS NULL AND encrypted_outbound_credential IS NULL AND encrypted_pending_callback IS NULL AND revoked_at IS NOT NULL", name: "jrc_flow_revoked_keys_removed"
    t.check_constraint "revision > 0 AND credential_revision > 0 AND destination_revision > 0 AND account_credential_version > 0", name: "jrc_flow_revisions_positive"
    t.check_constraint "state::text <> 'ACTIVE'::text OR broker_registration_id IS NOT NULL AND broker_registration_revision > 0 AND callback_digest IS NOT NULL AND encrypted_outbound_credential IS NOT NULL AND encrypted_pending_callback IS NULL", name: "jrc_flow_active_registration_complete"
    t.check_constraint "state::text = ANY (ARRAY['PENDING'::character varying::text, 'CHALLENGE_VERIFIED'::character varying::text, 'ACTIVE'::character varying::text, 'CANCELED'::character varying::text, 'REVOKED'::character varying::text])", name: "jrc_flow_state_valid"
  end

  create_table "jrc_flow_native_session_handles", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "registration_id", null: false
    t.bigint "user_id", null: false
    t.uuid "broker_session_id", null: false
    t.uuid "nonce", null: false
    t.uuid "public_id", null: false
    t.text "encrypted_session_bearer"
    t.boolean "remote_close_pending", default: true, null: false
    t.integer "credential_revision", null: false
    t.datetime "expires_at", null: false
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "inbox_ids", default: [], null: false
    t.jsonb "scopes", default: [], null: false
    t.integer "registration_revision", default: 1, null: false
    t.index ["broker_session_id"], name: "index_jrc_flow_native_session_handles_on_broker_session_id", unique: true
    t.index ["nonce"], name: "index_jrc_flow_native_session_handles_on_nonce", unique: true
    t.index ["public_id"], name: "index_jrc_flow_native_session_handles_on_public_id", unique: true
    t.index ["user_id"], name: "index_jrc_flow_native_session_handles_on_user_id"
    t.check_constraint "registration_revision > 0 AND jsonb_typeof(inbox_ids) = 'array'::text AND jsonb_array_length(inbox_ids) <= 100 AND jsonb_typeof(scopes) = 'array'::text AND scopes <@ '[\"flow:read\", \"flow:edit\", \"flow:publish\", \"flow:bind\", \"flow:executions:read\"]'::jsonb", name: "jrc_flow_handle_scope_bound"
  end

  create_table "jrc_flow_ownership_effects", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "scope_key", null: false
    t.bigint "generation", null: false
    t.uuid "execution_id", null: false
    t.string "effect_reference", null: false
    t.string "kind", null: false
    t.string "state", null: false
    t.bigint "message_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["scope_key", "generation", "effect_reference"], name: "jrc_ownership_effect_once", unique: true
    t.check_constraint "generation > 0 AND (kind::text = ANY (ARRAY['EXTERNAL'::character varying::text, 'DATABASE'::character varying::text, 'MESSAGE'::character varying::text])) AND (state::text = ANY (ARRAY['DISPATCHED'::character varying::text, 'OBSERVED'::character varying::text, 'QUEUED'::character varying::text, 'CONFIRMED'::character varying::text, 'CANCELED'::character varying::text, 'UNKNOWN'::character varying::text]))", name: "jrc_ownership_effect_valid"
  end

  create_table "jrc_flow_ownership_epochs", force: :cascade do |t|
    t.bigint "scope_id", null: false
    t.bigint "registration_id", null: false
    t.uuid "organization_id", null: false
    t.uuid "integration_id", null: false
    t.uuid "channel_id", null: false
    t.uuid "cutover_id", null: false
    t.integer "cutover_revision", null: false
    t.integer "registration_revision", null: false
    t.bigint "generation", null: false
    t.bigint "expected_owner_revision", null: false
    t.bigint "reopened_owner_revision"
    t.string "state", null: false
    t.uuid "lease_token", null: false
    t.datetime "lease_until", null: false
    t.datetime "accepted_at"
    t.datetime "retired_at"
    t.datetime "reopened_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "broker_agent_bot_id"
    t.text "broker_agent_bot_callback"
    t.index ["registration_id"], name: "index_jrc_flow_ownership_epochs_on_registration_id"
    t.index ["scope_id", "cutover_id", "cutover_revision"], name: "jrc_ownership_epoch_unique", unique: true
    t.index ["scope_id"], name: "index_jrc_flow_ownership_epochs_on_scope_id"
    t.check_constraint "broker_agent_bot_id IS NULL AND broker_agent_bot_callback IS NULL OR broker_agent_bot_id > 0 AND broker_agent_bot_callback IS NOT NULL", name: "jrc_ownership_bot_pair"
    t.check_constraint "cutover_revision > 0 AND registration_revision > 0 AND generation > 0 AND expected_owner_revision >= 0 AND (state::text = ANY (ARRAY['FENCED'::character varying::text, 'DRAINED'::character varying::text, 'NOT_STARTED_RETIRED'::character varying::text, 'REOPENED'::character varying::text]))", name: "jrc_ownership_epoch_valid"
  end

  create_table "jrc_flow_ownership_executions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.string "scope_key", null: false
    t.bigint "generation", null: false
    t.string "entrypoint", null: false
    t.string "run_reference", null: false
    t.string "state", null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "authority_kind", default: "LEGACY", null: false
    t.bigint "authority_bot_id"
    t.bigint "authority_epoch_id"
    t.index ["scope_key", "generation", "run_reference"], name: "jrc_ownership_execution_scope"
    t.check_constraint "authority_kind::text = 'LEGACY'::text AND authority_bot_id IS NULL AND authority_epoch_id IS NULL OR authority_kind::text = 'BROKER_CALLBACK'::text AND authority_bot_id > 0 AND authority_epoch_id > 0", name: "jrc_ownership_execution_authority"
    t.check_constraint "generation > 0 AND (state::text = ANY (ARRAY['RUNNING'::character varying::text, 'QUIESCENT'::character varying::text, 'UNKNOWN'::character varying::text]))", name: "jrc_ownership_execution_valid"
  end

  create_table "jrc_flow_ownership_scopes", force: :cascade do |t|
    t.string "scope_key", null: false
    t.string "host_origin", null: false
    t.bigint "account_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "generation", default: 1, null: false
    t.string "state", default: "LEGACY", null: false
    t.bigint "current_epoch_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["host_origin", "account_id", "inbox_id"], name: "jrc_ownership_destination_unique", unique: true
    t.index ["scope_key"], name: "index_jrc_flow_ownership_scopes_on_scope_key", unique: true
    t.check_constraint "generation > 0 AND (state::text = ANY (ARRAY['LEGACY'::character varying::text, 'FENCED'::character varying::text]))", name: "jrc_ownership_scope_valid"
  end

  create_table "jrc_flow_remote_events", force: :cascade do |t|
    t.bigint "connection_id", null: false
    t.string "event_key", null: false
    t.text "payload_ciphertext", null: false
    t.string "status", default: "queued", null: false
    t.datetime "claimed_at"
    t.string "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["connection_id", "event_key"], name: "idx_jrc_remote_event_dedup", unique: true
    t.index ["connection_id"], name: "index_jrc_flow_remote_events_on_connection_id"
    t.index ["status", "created_at"], name: "index_jrc_flow_remote_events_on_status_and_created_at"
  end

  create_table "jrc_flow_remote_sessions", force: :cascade do |t|
    t.bigint "connection_id", null: false
    t.bigint "flow_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "inbox_id", null: false
    t.integer "flow_version", null: false
    t.string "status", default: "ready", null: false
    t.string "node_id"
    t.jsonb "variables", default: {}, null: false
    t.jsonb "trace", default: [], null: false
    t.integer "steps", default: 0, null: false
    t.bigint "last_message_id", default: 0, null: false
    t.datetime "wake_at"
    t.datetime "claimed_at"
    t.datetime "finished_at"
    t.string "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["connection_id", "conversation_id"], name: "idx_jrc_remote_session_identity", unique: true
    t.index ["connection_id"], name: "index_jrc_flow_remote_sessions_on_connection_id"
    t.index ["flow_id"], name: "index_jrc_flow_remote_sessions_on_flow_id"
  end

  create_table "jrc_flow_runs", force: :cascade do |t|
    t.bigint "flow_id", null: false
    t.bigint "account_id", null: false
    t.bigint "conversation_id", null: false
    t.string "event_key", null: false
    t.string "status", default: "running", null: false
    t.string "node_id"
    t.jsonb "graph", default: {}, null: false
    t.jsonb "settings", default: {}, null: false
    t.jsonb "variables", default: {}, null: false
    t.jsonb "trace", default: [], null: false
    t.bigint "last_message_id", default: 0, null: false
    t.integer "steps", default: 0, null: false
    t.integer "wake_version", default: 0, null: false
    t.datetime "wake_at"
    t.datetime "finished_at"
    t.datetime "reset_at"
    t.string "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "created_at"], name: "index_jrc_flow_runs_on_account_id_and_created_at"
    t.index ["account_id"], name: "index_jrc_flow_runs_on_account_id"
    t.index ["conversation_id"], name: "idx_jrc_one_live_flow_per_conversation", unique: true, where: "((status)::text = ANY (ARRAY[('running'::character varying)::text, ('waiting'::character varying)::text, ('delayed'::character varying)::text]))"
    t.index ["conversation_id"], name: "index_jrc_flow_runs_on_conversation_id"
    t.index ["flow_id", "event_key"], name: "index_jrc_flow_runs_on_flow_id_and_event_key", unique: true
    t.index ["flow_id"], name: "index_jrc_flow_runs_on_flow_id"
    t.index ["status", "wake_at"], name: "index_jrc_flow_runs_on_status_and_wake_at"
  end

  create_table "jrc_flows", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id"
    t.string "name", null: false
    t.text "description"
    t.string "kind", default: "chatbot", null: false
    t.string "status", default: "draft", null: false
    t.datetime "next_run_at"
    t.jsonb "graph", default: {}, null: false
    t.jsonb "settings", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "engine", default: "native", null: false
    t.text "source_ciphertext"
    t.text "credential_ciphertext"
    t.bigint "connection_id"
    t.index ["account_id", "status"], name: "index_jrc_flows_on_account_id_and_status"
    t.index ["account_id"], name: "index_jrc_flows_on_account_id"
    t.index ["connection_id"], name: "index_jrc_flows_on_connection_id"
    t.index ["created_by_id"], name: "index_jrc_flows_on_created_by_id"
  end

  create_table "jrc_human_assignment_policy_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "inbox_id"
    t.bigint "user_id"
    t.jsonb "previous_policy", default: {}, null: false
    t.jsonb "next_policy", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "inbox_id", "id"], name: "idx_human_policy_history"
    t.index ["account_id"], name: "index_jrc_human_assignment_policy_events_on_account_id"
    t.index ["inbox_id"], name: "index_jrc_human_assignment_policy_events_on_inbox_id"
    t.index ["user_id"], name: "index_jrc_human_assignment_policy_events_on_user_id"
    t.check_constraint "inbox_id IS NOT NULL OR NOT (next_policy ->> 'scope'::text) IS DISTINCT FROM 'GLOBAL_ACCOUNT'::text", name: "jrc_human_policy_global_account_scope"
  end

  create_table "jrc_migration_batches", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "accepted_by_id"
    t.string "source", null: false
    t.string "domain", null: false
    t.string "status", default: "staged", null: false
    t.integer "version", default: 1, null: false
    t.jsonb "field_mapping", default: {}, null: false
    t.string "source_digest", null: false
    t.string "file_name"
    t.jsonb "summary", default: {}, null: false
    t.jsonb "reconciliation", default: {}, null: false
    t.datetime "executed_at"
    t.datetime "accepted_at"
    t.text "acceptance_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["accepted_by_id"], name: "index_jrc_migration_batches_on_accepted_by_id"
    t.index ["account_id", "id"], name: "index_jrc_migration_batches_on_account_id_and_id", unique: true
    t.index ["account_id"], name: "index_jrc_migration_batches_on_account_id"
    t.index ["created_by_id"], name: "index_jrc_migration_batches_on_created_by_id"
  end

  create_table "jrc_migration_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "batch_id", null: false
    t.bigint "user_id"
    t.string "action", null: false
    t.jsonb "metadata", default: {}, null: false
    t.datetime "occurred_at", null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["account_id", "batch_id", "id"], name: "jrc_migration_event_history"
    t.index ["account_id"], name: "index_jrc_migration_events_on_account_id"
    t.index ["user_id"], name: "index_jrc_migration_events_on_user_id"
  end

  create_table "jrc_migration_items", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "batch_id", null: false
    t.string "legacy_id", null: false
    t.jsonb "raw_data", null: false
    t.jsonb "normalized_data", default: {}, null: false
    t.string "source_digest", null: false
    t.string "decision"
    t.string "status", default: "staged", null: false
    t.string "error_code"
    t.jsonb "validation_errors", default: [], null: false
    t.bigint "target_id"
    t.string "target_digest"
    t.jsonb "before_data", default: {}, null: false
    t.datetime "migrated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "batch_id", "id"], name: "jrc_migration_item_tenant_batch", unique: true
    t.index ["account_id"], name: "index_jrc_migration_items_on_account_id"
    t.index ["batch_id", "legacy_id"], name: "index_jrc_migration_items_on_batch_id_and_legacy_id", unique: true
  end

  create_table "jrc_migration_mappings", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "batch_id", null: false
    t.string "source", null: false
    t.string "domain", null: false
    t.string "legacy_id", null: false
    t.bigint "target_id", null: false
    t.string "source_digest", null: false
    t.string "target_digest", null: false
    t.datetime "source_updated_at", null: false
    t.datetime "accepted_at"
    t.bigint "accepted_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["accepted_by_id"], name: "index_jrc_migration_mappings_on_accepted_by_id"
    t.index ["account_id", "domain", "target_id"], name: "jrc_migration_target"
    t.index ["account_id", "source", "domain", "legacy_id"], name: "jrc_migration_source_identity", unique: true
    t.index ["account_id"], name: "index_jrc_migration_mappings_on_account_id"
  end

  create_table "jrc_migration_media_objects", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "batch_id", null: false
    t.bigint "item_id", null: false
    t.integer "generation", null: false
    t.string "service_name", null: false
    t.string "storage_key", null: false
    t.string "source_sha256", null: false
    t.bigint "byte_size", null: false
    t.string "status", default: "reserved", null: false
    t.bigint "blob_id"
    t.uuid "claim_token"
    t.datetime "claimed_at"
    t.datetime "checked_at"
    t.string "error_code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "storage_identity"
    t.datetime "absence_verified_at"
    t.integer "scan_generation", default: 0, null: false
    t.uuid "scan_token"
    t.datetime "scan_started_at"
    t.index ["account_id"], name: "index_jrc_migration_media_objects_on_account_id"
    t.index ["blob_id"], name: "index_jrc_migration_media_objects_on_blob_id"
    t.index ["item_id", "generation"], name: "jrc_migration_media_generation", unique: true
    t.index ["service_name", "storage_key"], name: "jrc_migration_media_storage_identity", unique: true
    t.check_constraint "(status::text <> ALL (ARRAY['planned'::character varying::text, 'attached'::character varying::text, 'recovering'::character varying::text, 'cleanup_required'::character varying::text, 'cleaned'::character varying::text])) OR absence_verified_at IS NOT NULL", name: "jrc_migration_media_absence_before_write"
    t.check_constraint "generation > 0 AND byte_size > 0 AND byte_size <= 1048576", name: "jrc_migration_media_payload_bound"
    t.check_constraint "scan_generation >= 0", name: "jrc_migration_media_scan_generation"
    t.check_constraint "status::text = ANY (ARRAY['reserved'::character varying::text, 'verifying'::character varying::text, 'verification_required'::character varying::text, 'planned'::character varying::text, 'attached'::character varying::text, 'recovering'::character varying::text, 'cleanup_required'::character varying::text, 'cleaned'::character varying::text, 'kept'::character varying::text])", name: "jrc_migration_media_status"
    t.check_constraint "storage_identity IS NULL AND status::text = 'kept'::text OR storage_identity IS NOT NULL AND storage_identity::text ~ '^[a-f0-9]{64}$'::text", name: "jrc_migration_media_destination_identity"
    t.check_constraint "storage_key::text ~ '^[a-z0-9]{28}$'::text AND source_sha256::text ~ '^[a-f0-9]{64}$'::text", name: "jrc_migration_media_identity_format"
  end

  create_table "jrc_nico_broker_send_operations", force: :cascade do |t|
    t.bigint "command_id"
    t.bigint "user_id"
    t.bigint "account_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "actor_id", null: false
    t.bigint "message_id"
    t.uuid "request_id", null: false
    t.uuid "integration_id", null: false
    t.uuid "takeover_id"
    t.string "state", default: "PREVIEW", null: false
    t.string "fingerprint", null: false
    t.jsonb "snapshot", default: {}, null: false
    t.jsonb "recipient_snapshot", default: {}, null: false
    t.string "last_error"
    t.integer "attempts", default: 0, null: false
    t.uuid "lease_token"
    t.datetime "lease_expires_at"
    t.datetime "next_attempt_at"
    t.datetime "message_created_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "request_id"], name: "nico_broker_send_request", unique: true
    t.index ["account_id"], name: "index_jrc_nico_broker_send_operations_on_account_id"
    t.index ["command_id"], name: "index_jrc_nico_broker_send_operations_on_command_id", unique: true
    t.index ["conversation_id"], name: "index_jrc_nico_broker_send_operations_on_conversation_id"
    t.index ["inbox_id"], name: "index_jrc_nico_broker_send_operations_on_inbox_id"
    t.index ["message_id"], name: "index_jrc_nico_broker_send_operations_on_message_id", unique: true
    t.index ["next_attempt_at", "id"], name: "nico_broker_send_recovery", where: "((state)::text = ANY (ARRAY[('PAUSING'::character varying)::text, ('DRAINING'::character varying)::text, ('UNKNOWN'::character varying)::text, ('MESSAGE_CREATED'::character varying)::text, ('CANCELING'::character varying)::text]))"
    t.index ["user_id"], name: "index_jrc_nico_broker_send_operations_on_user_id"
    t.check_constraint "(lease_token IS NULL) = (lease_expires_at IS NULL)", name: "nico_broker_send_lease"
    t.check_constraint "actor_id > 0", name: "nico_broker_send_actor"
    t.check_constraint "message_created_at IS NULL OR (state::text = ANY (ARRAY['MESSAGE_CREATED'::character varying::text, 'COMPLETED'::character varying::text, 'HALTED'::character varying::text]))", name: "nico_broker_send_fact_state"
    t.check_constraint "message_id IS NULL OR message_created_at IS NOT NULL", name: "nico_broker_send_message_fact"
    t.check_constraint "state::text = ANY (ARRAY['PREVIEW'::character varying::text, 'PAUSING'::character varying::text, 'DRAINING'::character varying::text, 'UNKNOWN'::character varying::text, 'MESSAGE_CREATED'::character varying::text, 'COMPLETED'::character varying::text, 'CANCELING'::character varying::text, 'CANCELED'::character varying::text, 'HALTED'::character varying::text])", name: "nico_broker_send_state"
  end

  create_table "jrc_nico_commands", force: :cascade do |t|
    t.bigint "session_id", null: false
    t.uuid "request_id", null: false
    t.text "message", null: false
    t.string "status", default: "planning", null: false
    t.string "tool"
    t.jsonb "arguments", default: {}, null: false
    t.jsonb "result", default: {}, null: false
    t.text "reply"
    t.datetime "approved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "source_notice_id"
    t.jsonb "execution_context", default: {}, null: false
    t.index ["session_id", "request_id"], name: "index_jrc_nico_commands_on_session_id_and_request_id", unique: true
    t.index ["session_id"], name: "index_jrc_nico_commands_on_session_id"
    t.index ["source_notice_id"], name: "index_jrc_nico_commands_on_source_notice_id"
  end

  create_table "jrc_nico_delegations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "agent_bot_id", null: false
    t.string "status", default: "active", null: false
    t.text "objective", null: false
    t.text "summary"
    t.string "reason"
    t.integer "version", default: 1, null: false
    t.boolean "allow_crm", default: false, null: false
    t.datetime "expires_at", null: false
    t.bigint "last_message_id", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "allowed_actions", default: [], null: false
    t.index ["account_id"], name: "index_jrc_nico_delegations_on_account_id"
    t.index ["agent_bot_id"], name: "index_jrc_nico_delegations_on_agent_bot_id"
    t.index ["conversation_id"], name: "index_jrc_nico_delegations_on_conversation_id", unique: true
    t.index ["user_id"], name: "index_jrc_nico_delegations_on_user_id"
  end

  create_table "jrc_nico_erp_bindings", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contact_id", null: false
    t.string "cnpj", null: false
    t.string "customer_name", null: false
    t.string "bemtevi_customer_id", null: false
    t.string "helpdesk_company_id", null: false
    t.string "mode", null: false
    t.string "version", null: false
    t.boolean "enabled", default: true, null: false
    t.bigint "verified_by_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "contact_id"], name: "nico_erp_contact_unique", unique: true
    t.index ["account_id"], name: "index_jrc_nico_erp_bindings_on_account_id"
    t.index ["contact_id"], name: "index_jrc_nico_erp_bindings_on_contact_id"
    t.index ["verified_by_id"], name: "index_jrc_nico_erp_bindings_on_verified_by_id"
  end

  create_table "jrc_nico_erp_settings", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "mode", default: "off", null: false
    t.string "operator_company_id"
    t.string "requester_user_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_nico_erp_settings_on_account_id", unique: true
  end

  create_table "jrc_nico_helpdesk_approvals", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "event_id", null: false
    t.bigint "command_id", null: false
    t.bigint "approver_id", null: false
    t.string "state", default: "pending", null: false
    t.string "payload_digest", null: false
    t.jsonb "scope", default: {}, null: false
    t.datetime "expires_at", null: false
    t.datetime "approved_at"
    t.datetime "reconciled_at"
    t.jsonb "reconciliation", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_nico_helpdesk_approvals_on_account_id"
    t.index ["approver_id"], name: "index_jrc_nico_helpdesk_approvals_on_approver_id"
    t.index ["command_id"], name: "nico_hd_approval_command", unique: true
  end

  create_table "jrc_nico_helpdesk_control_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "policy_version_id", null: false
    t.bigint "actor_id", null: false
    t.string "action", null: false
    t.string "request_key", null: false
    t.text "reason", null: false
    t.datetime "occurred_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "policy_version_id", "actor_id", "request_key"], name: "nico_hd_control_audit_once", unique: true
    t.index ["account_id"], name: "index_jrc_nico_helpdesk_control_events_on_account_id"
    t.index ["actor_id"], name: "index_jrc_nico_helpdesk_control_events_on_actor_id"
  end

  create_table "jrc_nico_helpdesk_daily_reports", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "policy_version_id", null: false
    t.bigint "recipient_id", null: false
    t.date "report_date", null: false
    t.string "scope_digest", null: false
    t.string "timezone", null: false
    t.datetime "cutoff_at", null: false
    t.jsonb "payload", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "recipient_id", "report_date", "scope_digest"], name: "nico_hd_daily_once", unique: true
    t.index ["account_id"], name: "index_jrc_nico_helpdesk_daily_reports_on_account_id"
    t.index ["recipient_id"], name: "index_jrc_nico_helpdesk_daily_reports_on_recipient_id"
  end

  create_table "jrc_nico_helpdesk_delivery_receipts", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "recipient_id", null: false
    t.string "source_type", null: false
    t.bigint "source_id", null: false
    t.string "channel", null: false
    t.string "state", default: "pending", null: false
    t.string "reason"
    t.string "remote_id"
    t.datetime "delivered_at"
    t.datetime "attempted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "claim_token"
    t.integer "attempt_number", default: 0, null: false
    t.string "payload_digest", limit: 64
    t.string "routing_digest", limit: 64
    t.datetime "dispatching_at"
    t.datetime "sent_at"
    t.jsonb "evidence", default: {}, null: false
    t.index ["account_id", "recipient_id", "source_type", "source_id", "channel"], name: "nico_hd_delivery_once", unique: true
    t.index ["account_id"], name: "index_jrc_nico_helpdesk_delivery_receipts_on_account_id"
    t.index ["recipient_id"], name: "index_jrc_nico_helpdesk_delivery_receipts_on_recipient_id"
    t.check_constraint "(state::text <> 'sent'::text OR sent_at IS NOT NULL) AND (sent_at IS NULL OR (state::text = ANY (ARRAY['sent'::character varying::text, 'delivered'::character varying::text])))", name: "nico_hd_receipt_sent"
    t.check_constraint "(state::text <> ALL (ARRAY['dispatching'::character varying::text, 'sent'::character varying::text])) OR claim_token IS NOT NULL AND dispatching_at IS NOT NULL AND attempted_at IS NOT NULL AND payload_digest IS NOT NULL AND routing_digest IS NOT NULL AND attempt_number >= 1", name: "nico_hd_receipt_dispatch"
    t.check_constraint "(state::text = 'delivered'::text) = (delivered_at IS NOT NULL)", name: "nico_hd_receipt_delivered"
    t.check_constraint "attempt_number >= 0", name: "nico_hd_receipt_attempt"
    t.check_constraint "claim_token IS NULL OR attempt_number >= 1", name: "nico_hd_receipt_claim"
    t.check_constraint "payload_digest IS NULL OR payload_digest::text ~ '^[a-f0-9]{64}$'::text", name: "nico_hd_receipt_payload_digest"
    t.check_constraint "routing_digest IS NULL OR routing_digest::text ~ '^[a-f0-9]{64}$'::text", name: "nico_hd_receipt_routing_digest"
    t.check_constraint "state::text = ANY (ARRAY['pending'::character varying::text, 'dispatching'::character varying::text, 'sent'::character varying::text, 'delivered'::character varying::text, 'failed'::character varying::text, 'blocked'::character varying::text, 'unknown'::character varying::text])", name: "nico_hd_receipt_state"
  end

  create_table "jrc_nico_helpdesk_dispatch_intents", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "event_id", null: false
    t.datetime "created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["account_id", "created_at"], name: "nico_hd_dispatch_pending"
    t.index ["event_id"], name: "nico_hd_dispatch_event_once", unique: true
  end

  create_table "jrc_nico_helpdesk_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "policy_version_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "actor_id", null: false
    t.string "rule_key", null: false
    t.string "correlation_key", null: false
    t.string "state", default: "detected", null: false
    t.string "reason"
    t.jsonb "evidence", default: {}, null: false
    t.jsonb "result", default: {}, null: false
    t.datetime "detected_at", null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "correlation_key"], name: "nico_hd_event_once", unique: true
    t.index ["account_id", "id"], name: "nico_hd_event_account_identity", unique: true
    t.index ["account_id"], name: "index_jrc_nico_helpdesk_events_on_account_id"
    t.index ["actor_id"], name: "index_jrc_nico_helpdesk_events_on_actor_id"
  end

  create_table "jrc_nico_helpdesk_policy_controls", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "policy_version_id", null: false
    t.boolean "halted", default: false, null: false
    t.datetime "halted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "policy_version_id"], name: "nico_hd_control_once", unique: true
    t.index ["account_id"], name: "index_jrc_nico_helpdesk_policy_controls_on_account_id"
  end

  create_table "jrc_nico_helpdesk_policy_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "author_id", null: false
    t.integer "number", null: false
    t.string "state", default: "draft", null: false
    t.boolean "enabled", default: false, null: false
    t.jsonb "definition", default: {}, null: false
    t.string "digest", null: false
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "number"], name: "nico_hd_policy_number", unique: true
    t.index ["account_id"], name: "index_jrc_nico_helpdesk_policy_versions_on_account_id"
    t.index ["author_id"], name: "index_jrc_nico_helpdesk_policy_versions_on_author_id"
  end

  create_table "jrc_nico_helpdesk_ticket_profiles", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "company_id"
    t.string "defect_key"
    t.string "case_kind"
    t.jsonb "evidence", default: {}, null: false
    t.datetime "last_relevant_at"
    t.boolean "recurrent", default: false, null: false
    t.boolean "complaint", default: false, null: false
    t.boolean "legal_risk", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "company_id", "defect_key"], name: "nico_hd_defect_scope"
    t.index ["account_id"], name: "index_jrc_nico_helpdesk_ticket_profiles_on_account_id"
    t.index ["company_id"], name: "index_jrc_nico_helpdesk_ticket_profiles_on_company_id"
    t.index ["ticket_id"], name: "nico_hd_profile_ticket", unique: true
  end

  create_table "jrc_nico_inferences", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.string "status", default: "running", null: false
    t.integer "reserved_tokens", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "accounting", default: {}, null: false
    t.datetime "lease_expires_at"
    t.index ["account_id", "created_at"], name: "index_jrc_nico_inferences_on_account_id_and_created_at"
    t.index ["account_id"], name: "index_jrc_nico_inferences_on_account_id"
    t.index ["user_id"], name: "index_jrc_nico_inferences_on_user_id"
  end

  create_table "jrc_nico_knowledge_documents", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "author_id", null: false
    t.bigint "approved_by_id"
    t.string "title", null: false
    t.text "body", null: false
    t.datetime "approved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "customer_visible", default: false, null: false
    t.index ["account_id", "approved_at"], name: "idx_nico_approved_knowledge"
    t.index ["account_id"], name: "index_jrc_nico_knowledge_documents_on_account_id"
    t.index ["approved_by_id"], name: "index_jrc_nico_knowledge_documents_on_approved_by_id"
    t.index ["author_id"], name: "index_jrc_nico_knowledge_documents_on_author_id"
  end

  create_table "jrc_nico_notices", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.bigint "conversation_id"
    t.string "event_key", null: false
    t.string "kind", null: false
    t.string "status", default: "new", null: false
    t.text "body", null: false
    t.text "request"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "user_id", "event_key"], name: "nico_notice_event_once", unique: true
    t.index ["account_id"], name: "index_jrc_nico_notices_on_account_id"
    t.index ["conversation_id"], name: "index_jrc_nico_notices_on_conversation_id"
    t.index ["user_id"], name: "index_jrc_nico_notices_on_user_id"
  end

  create_table "jrc_nico_proposals", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.bigint "run_id", null: false
    t.bigint "activity_id"
    t.uuid "request_id", null: false
    t.jsonb "payload", default: {}, null: false
    t.string "digest", null: false
    t.string "status", default: "pending", null: false
    t.datetime "expires_at", null: false
    t.datetime "approved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "user_id", "request_id"], name: "nico_proposal_idempotency", unique: true
    t.index ["account_id"], name: "index_jrc_nico_proposals_on_account_id"
    t.index ["activity_id"], name: "index_jrc_nico_proposals_on_activity_id"
    t.index ["run_id"], name: "index_jrc_nico_proposals_on_run_id"
    t.index ["user_id"], name: "index_jrc_nico_proposals_on_user_id"
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying::text, 'executed'::character varying::text])", name: "nico_proposal_status"
  end

  create_table "jrc_nico_runs", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.bigint "conversation_id", null: false
    t.uuid "request_id", null: false
    t.string "status", default: "queued", null: false
    t.text "message", null: false
    t.string "fingerprint", null: false
    t.jsonb "result", default: {}, null: false
    t.string "error_code"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "reserved_tokens", default: 0, null: false
    t.jsonb "source_manifest"
    t.string "agent_key", default: "nico", null: false
    t.jsonb "accounting", default: {}, null: false
    t.datetime "lease_expires_at"
    t.index ["account_id", "agent_key", "created_at"], name: "nico_agent_history"
    t.index ["account_id", "created_at"], name: "index_jrc_nico_runs_on_account_id_and_created_at"
    t.index ["account_id", "user_id", "request_id"], name: "idx_nico_run_request", unique: true
    t.index ["account_id"], name: "index_jrc_nico_runs_on_account_id"
    t.index ["conversation_id"], name: "index_jrc_nico_runs_on_conversation_id"
    t.index ["user_id"], name: "index_jrc_nico_runs_on_user_id"
    t.check_constraint "reserved_tokens >= 0", name: "nico_nonnegative_reservation"
    t.check_constraint "status::text = ANY (ARRAY['queued'::character varying::text, 'running'::character varying::text, 'completed'::character varying::text, 'failed'::character varying::text, 'cancelled'::character varying::text])", name: "nico_run_status"
  end

  create_table "jrc_nico_sessions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.jsonb "messages", default: [], null: false
    t.jsonb "context", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "user_id"], name: "index_jrc_nico_sessions_on_account_id_and_user_id", unique: true
    t.index ["account_id"], name: "index_jrc_nico_sessions_on_account_id"
    t.index ["user_id"], name: "index_jrc_nico_sessions_on_user_id"
  end

  create_table "jrc_nico_turns", force: :cascade do |t|
    t.bigint "delegation_id", null: false
    t.bigint "message_id", null: false
    t.integer "version", null: false
    t.string "status", default: "running", null: false
    t.bigint "outgoing_message_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["delegation_id", "version", "message_id"], name: "nico_turn_once", unique: true
    t.index ["delegation_id"], name: "index_jrc_nico_turns_on_delegation_id"
  end

  create_table "jrc_operations_links", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "created_by_id", null: false
    t.bigint "ticket_id"
    t.bigint "project_id", null: false
    t.bigint "task_id"
    t.bigint "conversation_id"
    t.bigint "crm_deal_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "ticket_unit_id"
    t.index ["account_id", "project_id", "conversation_id"], name: "idx_jrc_ops_project_conversation", unique: true
    t.index ["account_id", "project_id", "crm_deal_id"], name: "idx_jrc_ops_project_deal", unique: true
    t.index ["account_id", "project_id", "ticket_id", "task_id"], name: "idx_jrc_ops_project_ticket_task", unique: true, where: "(task_id IS NOT NULL)"
    t.index ["account_id", "project_id", "ticket_id"], name: "idx_jrc_ops_project_ticket", unique: true, where: "(task_id IS NULL)"
    t.index ["account_id"], name: "index_jrc_operations_links_on_account_id"
    t.index ["conversation_id"], name: "index_jrc_operations_links_on_conversation_id"
    t.index ["created_by_id"], name: "index_jrc_operations_links_on_created_by_id"
    t.index ["crm_deal_id"], name: "index_jrc_operations_links_on_crm_deal_id"
    t.index ["project_id"], name: "index_jrc_operations_links_on_project_id"
    t.index ["task_id"], name: "index_jrc_operations_links_on_task_id"
    t.index ["ticket_id"], name: "index_jrc_operations_links_on_ticket_id"
    t.check_constraint "num_nonnulls(ticket_id, conversation_id, crm_deal_id) = 1 AND (task_id IS NULL OR ticket_id IS NOT NULL) AND (ticket_id IS NULL) = (ticket_unit_id IS NULL)", name: "jrc_project_link_shape"
  end

  create_table "jrc_operations_queues", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "operating_company_id"
    t.bigint "business_unit_id"
    t.bigint "team_id"
    t.string "name", null: false
    t.string "code", null: false
    t.string "assignment_strategy", default: "manual", null: false
    t.string "specialty"
    t.boolean "active", default: true, null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "active"], name: "idx_jrc_ops_queues_active"
    t.index ["account_id", "code"], name: "idx_jrc_ops_queues_account_code", unique: true
    t.index ["account_id"], name: "index_jrc_operations_queues_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_operations_queues_on_business_unit_id"
    t.index ["operating_company_id"], name: "index_jrc_operations_queues_on_operating_company_id"
    t.index ["team_id"], name: "index_jrc_operations_queues_on_team_id"
  end

  create_table "jrc_operations_sla_policies", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "operations_queue_id"
    t.string "name", null: false
    t.string "scope_kind", default: "backoffice", null: false
    t.string "request_kind"
    t.string "priority"
    t.integer "first_action_minutes"
    t.integer "stage_minutes"
    t.integer "total_minutes"
    t.boolean "active", default: true, null: false
    t.jsonb "conditions", default: {}, null: false
    t.jsonb "business_hours", default: {}, null: false
    t.jsonb "pause_statuses", default: ["waiting_customer"], null: false
    t.jsonb "alert_thresholds", default: [50, 75, 90, 100], null: false
    t.jsonb "escalation", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "operations_queue_id", "scope_kind", "name"], name: "ops_policy_identity", unique: true
    t.index ["account_id", "scope_kind", "active"], name: "idx_jrc_ops_sla_scope"
    t.index ["account_id"], name: "index_jrc_operations_sla_policies_on_account_id"
    t.index ["operations_queue_id"], name: "index_jrc_operations_sla_policies_on_operations_queue_id"
  end

  create_table "jrc_operator_bindings", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "company_id", null: false
    t.bigint "business_unit_id", null: false
    t.string "bemtevi_customer_id", null: false
    t.bigint "allowed_inbox_ids", default: [], null: false, array: true
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "contact_id", "business_unit_id"], name: "idx_operator_binding_scope", unique: true
    t.index ["account_id"], name: "index_jrc_operator_bindings_on_account_id"
    t.index ["contact_id"], name: "index_jrc_operator_bindings_on_contact_id"
  end

  create_table "jrc_operator_operations", force: :cascade do |t|
    t.bigint "binding_id", null: false
    t.bigint "user_id", null: false
    t.string "kind", null: false
    t.string "key", null: false
    t.jsonb "request_data", default: {}, null: false
    t.jsonb "result", default: {}, null: false
    t.string "state", default: "pending", null: false
    t.bigint "prepared_operation_id"
    t.bigint "conversation_id"
    t.bigint "message_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["binding_id", "key"], name: "index_jrc_operator_operations_on_binding_id_and_key", unique: true
    t.index ["binding_id"], name: "index_jrc_operator_operations_on_binding_id"
    t.index ["conversation_id"], name: "index_jrc_operator_operations_on_conversation_id"
    t.index ["message_id"], name: "index_jrc_operator_operations_on_message_id"
    t.index ["prepared_operation_id", "conversation_id"], name: "idx_operator_boleto_delivery", unique: true, where: "((kind)::text = 'send_boleto'::text)"
    t.index ["user_id"], name: "index_jrc_operator_operations_on_user_id"
  end

  create_table "jrc_projects_audit_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "actor_id"
    t.string "action", null: false
    t.string "auditable_type", null: false
    t.bigint "auditable_id", null: false
    t.jsonb "before_data", default: {}, null: false
    t.jsonb "after_data", default: {}, null: false
    t.string "correlation_id"
    t.datetime "created_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_audit_events_on_account_id"
    t.index ["actor_id"], name: "index_jrc_projects_audit_events_on_actor_id"
    t.index ["auditable_type", "auditable_id"], name: "idx_on_auditable_type_auditable_id_99c282993f"
  end

  create_table "jrc_projects_automation_rules", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id"
    t.string "name", null: false
    t.string "event_name", null: false
    t.jsonb "conditions", default: {}, null: false
    t.jsonb "actions", default: [], null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_automation_rules_on_account_id"
    t.index ["project_id"], name: "index_jrc_projects_automation_rules_on_project_id"
  end

  create_table "jrc_projects_board_columns", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "board_id", null: false
    t.string "name", null: false
    t.string "status_key", null: false
    t.integer "position", default: 0, null: false
    t.integer "wip_limit"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_board_columns_on_account_id"
    t.index ["board_id"], name: "index_jrc_projects_board_columns_on_board_id"
  end

  create_table "jrc_projects_boards", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_boards_on_account_id"
    t.index ["project_id"], name: "index_jrc_projects_boards_on_project_id"
  end

  create_table "jrc_projects_budgets", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.bigint "planned_cents", default: 0, null: false
    t.bigint "committed_cents", default: 0, null: false
    t.bigint "actual_cents", default: 0, null: false
    t.string "currency", default: "BRL", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_budgets_on_account_id"
    t.index ["project_id"], name: "index_jrc_projects_budgets_on_project_id", unique: true
  end

  create_table "jrc_projects_capacities", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.date "starts_on", null: false
    t.date "ends_on", null: false
    t.integer "minutes_per_day", default: 480, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_capacities_on_account_id"
    t.index ["user_id"], name: "index_jrc_projects_capacities_on_user_id"
  end

  create_table "jrc_projects_checklist_items", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "task_id", null: false
    t.string "text", null: false
    t.boolean "completed", default: false, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_checklist_items_on_account_id"
    t.index ["task_id"], name: "index_jrc_projects_checklist_items_on_task_id"
  end

  create_table "jrc_projects_custom_field_definitions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id"
    t.string "name", null: false
    t.string "field_type", null: false
    t.boolean "required", default: false, null: false
    t.jsonb "configuration", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_custom_field_definitions_on_account_id"
    t.index ["project_id"], name: "index_jrc_projects_custom_field_definitions_on_project_id"
  end

  create_table "jrc_projects_decisions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.string "title", null: false
    t.text "description"
    t.string "status", default: "open", null: false
    t.string "severity"
    t.bigint "owner_id"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_decisions_on_account_id"
    t.index ["owner_id"], name: "index_jrc_projects_decisions_on_owner_id"
    t.index ["project_id"], name: "index_jrc_projects_decisions_on_project_id"
  end

  create_table "jrc_projects_issues", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.string "title", null: false
    t.text "description"
    t.string "status", default: "open", null: false
    t.string "severity"
    t.bigint "owner_id"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_issues_on_account_id"
    t.index ["owner_id"], name: "index_jrc_projects_issues_on_owner_id"
    t.index ["project_id"], name: "index_jrc_projects_issues_on_project_id"
  end

  create_table "jrc_projects_milestones", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.bigint "phase_id"
    t.string "name", null: false
    t.date "due_on"
    t.string "status", default: "open", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_milestones_on_account_id"
    t.index ["phase_id"], name: "index_jrc_projects_milestones_on_phase_id"
    t.index ["project_id"], name: "index_jrc_projects_milestones_on_project_id"
  end

  create_table "jrc_projects_outbox_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "event_name", null: false
    t.string "aggregate_type", null: false
    t.bigint "aggregate_id", null: false
    t.jsonb "payload", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.integer "attempts", default: 0, null: false
    t.datetime "available_at", null: false
    t.datetime "delivered_at"
    t.text "last_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_outbox_events_on_account_id"
    t.index ["status", "available_at"], name: "index_jrc_projects_outbox_events_on_status_and_available_at"
  end

  create_table "jrc_projects_phases", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.date "starts_on"
    t.date "ends_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_phases_on_account_id"
    t.index ["project_id"], name: "index_jrc_projects_phases_on_project_id"
  end

  create_table "jrc_projects_project_members", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.bigint "user_id", null: false
    t.string "role", default: "member", null: false
    t.integer "allocation_percent", default: 100, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_project_members_on_account_id"
    t.index ["project_id", "user_id"], name: "index_jrc_projects_project_members_on_project_id_and_user_id", unique: true
    t.index ["project_id"], name: "index_jrc_projects_project_members_on_project_id"
    t.index ["user_id"], name: "index_jrc_projects_project_members_on_user_id"
  end

  create_table "jrc_projects_project_templates", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.integer "version", default: 1, null: false
    t.jsonb "definition", default: {}, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_project_templates_on_account_id"
  end

  create_table "jrc_projects_projects", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "key", null: false
    t.string "name", null: false
    t.text "description"
    t.string "status", default: "planned", null: false
    t.string "visibility", default: "members", null: false
    t.bigint "owner_id", null: false
    t.date "starts_on"
    t.date "due_on"
    t.jsonb "settings", default: {}, null: false
    t.jsonb "template_snapshot", default: {}, null: false
    t.datetime "archived_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "contact_id"
    t.string "idempotency_key"
    t.string "request_fingerprint"
    t.integer "lock_version", default: 0, null: false
    t.text "acceptance_notes"
    t.datetime "completed_at"
    t.bigint "accepted_by_id"
    t.bigint "company_id"
    t.index ["accepted_by_id"], name: "index_jrc_projects_projects_on_accepted_by_id"
    t.index ["account_id", "company_id"], name: "jrc_master_jrc_projects_projects_company_idx"
    t.index ["account_id", "id"], name: "idx_projects_account_identity", unique: true
    t.index ["account_id", "idempotency_key"], name: "idx_jrc_project_request", unique: true, where: "(idempotency_key IS NOT NULL)"
    t.index ["account_id", "key"], name: "index_jrc_projects_projects_on_account_id_and_key", unique: true
    t.index ["account_id"], name: "index_jrc_projects_projects_on_account_id"
    t.index ["contact_id"], name: "index_jrc_projects_projects_on_contact_id"
    t.index ["owner_id"], name: "index_jrc_projects_projects_on_owner_id"
  end

  create_table "jrc_projects_recurrences", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.string "frequency", null: false
    t.integer "interval", default: 1, null: false
    t.jsonb "payload", default: {}, null: false
    t.datetime "next_run_at", null: false
    t.string "last_occurrence_key"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_recurrences_on_account_id"
    t.index ["project_id"], name: "index_jrc_projects_recurrences_on_project_id"
  end

  create_table "jrc_projects_risks", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.string "title", null: false
    t.text "description"
    t.string "status", default: "open", null: false
    t.string "severity"
    t.bigint "owner_id"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_risks_on_account_id"
    t.index ["owner_id"], name: "index_jrc_projects_risks_on_owner_id"
    t.index ["project_id"], name: "index_jrc_projects_risks_on_project_id"
  end

  create_table "jrc_projects_sprints", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.string "name", null: false
    t.string "status", default: "planned", null: false
    t.date "starts_on"
    t.date "ends_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_sprints_on_account_id"
    t.index ["project_id"], name: "index_jrc_projects_sprints_on_project_id"
  end

  create_table "jrc_projects_task_comments", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "task_id", null: false
    t.bigint "user_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "content_format", default: "plain_text", null: false
    t.string "request_key"
    t.string "request_digest"
    t.index ["account_id", "task_id", "user_id", "request_key"], name: "idx_project_comment_request", unique: true, where: "(request_key IS NOT NULL)"
    t.index ["account_id"], name: "index_jrc_projects_task_comments_on_account_id"
    t.index ["task_id"], name: "index_jrc_projects_task_comments_on_task_id"
    t.index ["user_id"], name: "index_jrc_projects_task_comments_on_user_id"
  end

  create_table "jrc_projects_task_dependencies", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "predecessor_id", null: false
    t.bigint "successor_id", null: false
    t.string "kind", default: "finish_to_start", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_task_dependencies_on_account_id"
    t.index ["predecessor_id", "successor_id"], name: "idx_jrc_projects_unique_dependency", unique: true
    t.index ["predecessor_id"], name: "index_jrc_projects_task_dependencies_on_predecessor_id"
    t.index ["successor_id"], name: "index_jrc_projects_task_dependencies_on_successor_id"
  end

  create_table "jrc_projects_tasks", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.bigint "board_column_id"
    t.bigint "parent_id"
    t.bigint "assignee_id"
    t.bigint "created_by_id", null: false
    t.string "title", null: false
    t.text "description"
    t.string "status", default: "backlog", null: false
    t.string "priority", default: "medium", null: false
    t.decimal "position", precision: 20, scale: 10, default: "0.0", null: false
    t.integer "estimated_minutes", default: 0, null: false
    t.date "starts_on"
    t.date "due_on"
    t.jsonb "custom_fields", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "project_id", "id"], name: "idx_project_tasks_scope_identity", unique: true
    t.index ["account_id"], name: "index_jrc_projects_tasks_on_account_id"
    t.index ["assignee_id"], name: "index_jrc_projects_tasks_on_assignee_id"
    t.index ["board_column_id"], name: "index_jrc_projects_tasks_on_board_column_id"
    t.index ["created_by_id"], name: "index_jrc_projects_tasks_on_created_by_id"
    t.index ["parent_id"], name: "index_jrc_projects_tasks_on_parent_id"
    t.index ["project_id", "board_column_id", "position"], name: "idx_jrc_projects_task_order"
    t.index ["project_id"], name: "index_jrc_projects_tasks_on_project_id"
  end

  create_table "jrc_projects_time_entries", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "project_id", null: false
    t.bigint "task_id"
    t.bigint "user_id", null: false
    t.integer "minutes", null: false
    t.date "worked_on", null: false
    t.string "status", default: "submitted", null: false
    t.integer "hourly_cost_cents"
    t.string "currency", default: "BRL", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_projects_time_entries_on_account_id"
    t.index ["project_id"], name: "index_jrc_projects_time_entries_on_project_id"
    t.index ["task_id"], name: "index_jrc_projects_time_entries_on_task_id"
    t.index ["user_id"], name: "index_jrc_projects_time_entries_on_user_id"
  end

  create_table "jrc_relationship_actions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id", null: false
    t.bigint "owner_id"
    t.jsonb "metadata", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.string "kind", null: false
    t.string "reason", null: false
    t.string "source_key", null: false
    t.string "status", default: "open", null: false
    t.integer "priority", default: 50, null: false
    t.datetime "due_at"
    t.bigint "activity_id"
    t.bigint "completed_by_id"
    t.datetime "completed_at"
    t.text "result"
    t.jsonb "factors", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "operations_queue_id"
    t.bigint "operations_sla_policy_id"
    t.datetime "sla_started_at"
    t.datetime "first_action_due_at"
    t.datetime "first_action_at"
    t.datetime "stage_due_at"
    t.datetime "sla_due_at"
    t.datetime "sla_paused_at"
    t.integer "sla_paused_seconds", default: 0, null: false
    t.text "next_step"
    t.datetime "return_at"
    t.string "customer_confirmation", default: "pending", null: false
    t.text "customer_feedback"
    t.datetime "customer_confirmed_at"
    t.bigint "customer_confirmed_by_id"
    t.index ["account_id", "assignment_id"], name: "actions_rel_scope"
    t.index ["account_id", "operations_queue_id", "status"], name: "rel_operational_queue"
    t.index ["account_id", "owner_id", "return_at"], name: "rel_action_return_queue", where: "((status)::text = ANY (ARRAY[('open'::character varying)::text, ('in_progress'::character varying)::text, ('waiting_customer'::character varying)::text, ('waiting_finance'::character varying)::text]))"
    t.index ["account_id", "status", "due_at", "priority"], name: "rel_action_queue"
    t.index ["account_id"], name: "index_jrc_relationship_actions_on_account_id"
    t.index ["activity_id"], name: "index_jrc_relationship_actions_on_activity_id"
    t.index ["assignment_id", "source_key"], name: "rel_action_dedupe", unique: true
    t.index ["completed_by_id"], name: "index_jrc_relationship_actions_on_completed_by_id"
    t.index ["operations_queue_id"], name: "index_jrc_relationship_actions_on_operations_queue_id"
    t.index ["operations_sla_policy_id"], name: "index_jrc_relationship_actions_on_operations_sla_policy_id"
    t.index ["owner_id"], name: "index_jrc_relationship_actions_on_owner_id"
    t.check_constraint "customer_confirmation::text = ANY (ARRAY['pending'::character varying::text, 'confirmed'::character varying::text, 'unresolved'::character varying::text, 'not_applicable'::character varying::text])", name: "rel_action_customer_confirmation"
  end

  create_table "jrc_relationship_assignments", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "company_id"
    t.bigint "contact_id"
    t.bigint "owner_id"
    t.bigint "team_id"
    t.bigint "business_unit_id"
    t.string "status", default: "onboarding", null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "company_id"], name: "rel_unique_company", unique: true, where: "(company_id IS NOT NULL)"
    t.index ["account_id", "contact_id"], name: "rel_unique_contact", unique: true, where: "(contact_id IS NOT NULL)"
    t.index ["account_id", "id"], name: "rel_assignment_batch_ref", unique: true
    t.index ["account_id", "owner_id", "status"], name: "rel_portfolio_owner"
    t.index ["account_id"], name: "index_jrc_relationship_assignments_on_account_id"
    t.index ["business_unit_id"], name: "index_jrc_relationship_assignments_on_business_unit_id"
    t.index ["company_id"], name: "index_jrc_relationship_assignments_on_company_id"
    t.index ["contact_id"], name: "index_jrc_relationship_assignments_on_contact_id"
    t.index ["owner_id"], name: "index_jrc_relationship_assignments_on_owner_id"
    t.index ["team_id"], name: "index_jrc_relationship_assignments_on_team_id"
    t.check_constraint "num_nonnulls(company_id, contact_id) = 1", name: "rel_one_identity"
  end

  create_table "jrc_relationship_batch_items", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "batch_review_id", null: false
    t.bigint "assignment_id"
    t.integer "ordinal", null: false
    t.string "state", default: "pending", null: false
    t.jsonb "receipt"
    t.string "error_code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "company_id"
    t.index ["account_id", "batch_review_id", "assignment_id"], name: "rel_batch_customer_once", unique: true
    t.index ["account_id", "batch_review_id", "company_id"], name: "rel_batch_master_once", unique: true
    t.index ["batch_review_id", "ordinal"], name: "rel_batch_order_once", unique: true
    t.check_constraint "(state::text = ANY (ARRAY['pending'::character varying::text, 'applied'::character varying::text, 'failed'::character varying::text, 'canceled'::character varying::text])) AND ordinal >= 0 AND ordinal <= 49 AND (state::text = 'applied'::text) = (receipt IS NOT NULL)", name: "rel_batch_item_state"
    t.check_constraint "company_id IS NULL AND assignment_id IS NOT NULL OR company_id IS NOT NULL AND (state::text = 'applied'::text AND assignment_id IS NOT NULL OR state::text <> 'applied'::text AND assignment_id IS NULL)", name: "rel_batch_subject_shape"
  end

  create_table "jrc_relationship_batch_reviews", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "actor_id", null: false
    t.uuid "request_id", null: false
    t.jsonb "inputs", null: false
    t.jsonb "snapshot", null: false
    t.string "digest", limit: 64, null: false
    t.string "state", default: "previewed", null: false
    t.bigint "revision", default: 1, null: false
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "actor_id", "request_id"], name: "rel_batch_request_once", unique: true
    t.index ["account_id", "id"], name: "rel_batch_tenant_ref", unique: true
    t.index ["account_id"], name: "index_jrc_relationship_batch_reviews_on_account_id"
    t.check_constraint "(state::text = ANY (ARRAY['previewed'::character varying::text, 'running'::character varying::text, 'completed'::character varying::text, 'canceled'::character varying::text, 'attention'::character varying::text])) AND revision > 0", name: "rel_batch_state"
    t.check_constraint "digest::text ~ '^[a-f0-9]{64}$'::text AND octet_length(snapshot::text) <= 1048576 AND octet_length(inputs::text) <= 65536", name: "rel_batch_bounds"
  end

  create_table "jrc_relationship_cadence_enrollments", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "actor_id", null: false
    t.bigint "assignment_id", null: false
    t.bigint "batch_review_id", null: false
    t.bigint "conversation_id", null: false
    t.jsonb "snapshot", null: false
    t.datetime "starts_at", null: false
    t.string "state", default: "active", null: false
    t.string "stop_reason"
    t.bigint "revision", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "batch_review_id", "assignment_id"], name: "rel_cadence_once", unique: true
    t.index ["account_id", "id"], name: "rel_cadence_tenant_ref", unique: true
    t.index ["account_id"], name: "index_jrc_relationship_cadence_enrollments_on_account_id"
    t.check_constraint "(state::text = ANY (ARRAY['active'::character varying::text, 'completed'::character varying::text, 'stopped'::character varying::text])) AND revision > 0 AND (state::text = 'stopped'::text) = (stop_reason IS NOT NULL) AND octet_length(snapshot::text) <= 1048576", name: "rel_cadence_state"
  end

  create_table "jrc_relationship_cadence_steps", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "cadence_enrollment_id", null: false
    t.integer "ordinal", null: false
    t.jsonb "definition", null: false
    t.datetime "due_at", null: false
    t.string "state", default: "pending", null: false
    t.jsonb "receipt"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cadence_enrollment_id", "ordinal"], name: "rel_cadence_step_once", unique: true
    t.index ["due_at"], name: "rel_cadence_due", where: "((state)::text = 'pending'::text)"
    t.check_constraint "(state::text = ANY (ARRAY['pending'::character varying::text, 'applied'::character varying::text, 'canceled'::character varying::text])) AND ordinal >= 0 AND ordinal <= 49 AND (state::text = 'applied'::text) = (receipt IS NOT NULL)", name: "rel_cadence_step_state"
  end

  create_table "jrc_relationship_configuration_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "configuration_id", null: false
    t.bigint "actor_id"
    t.integer "version", null: false
    t.jsonb "weights", null: false
    t.jsonb "rules", null: false
    t.datetime "created_at", null: false
    t.index ["account_id"], name: "index_jrc_relationship_configuration_versions_on_account_id"
    t.index ["actor_id"], name: "index_jrc_relationship_configuration_versions_on_actor_id"
    t.index ["configuration_id", "version"], name: "rel_config_version", unique: true
    t.index ["configuration_id"], name: "idx_on_configuration_id_58facc4f63"
  end

  create_table "jrc_relationship_configurations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "scope_key", default: "account", null: false
    t.integer "version", default: 1, null: false
    t.jsonb "weights", default: {}, null: false
    t.jsonb "rules", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "scope_key"], name: "rel_config_scope", unique: true
    t.index ["account_id"], name: "index_jrc_relationship_configurations_on_account_id"
  end

  create_table "jrc_relationship_customer_documents", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id", null: false
    t.string "title", null: false
    t.string "category", default: "other", null: false
    t.string "status", default: "active", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "responsible_id"
    t.integer "lock_version", default: 0, null: false
    t.string "requirement_key", limit: 60
    t.string "confidentiality"
    t.index ["account_id", "assignment_id", "requirement_key"], name: "rel_doc_active_requirement", unique: true, where: "(((status)::text = 'active'::text) AND (requirement_key IS NOT NULL))"
    t.index ["account_id", "id"], name: "rel_document_tenant_ref", unique: true
    t.index ["account_id"], name: "index_jrc_relationship_customer_documents_on_account_id"
    t.index ["assignment_id"], name: "index_jrc_relationship_customer_documents_on_assignment_id"
    t.index ["responsible_id"], name: "index_jrc_relationship_customer_documents_on_responsible_id"
    t.check_constraint "confidentiality IS NULL OR (confidentiality::text = ANY (ARRAY['operational'::character varying::text, 'restricted'::character varying::text]))", name: "rel_doc_confidentiality_known"
  end

  create_table "jrc_relationship_document_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "document_id", null: false
    t.bigint "uploaded_by_id", null: false
    t.integer "number", null: false
    t.date "valid_until"
    t.string "change_reason", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_relationship_document_versions_on_account_id"
    t.index ["document_id", "number"], name: "rel_document_version_number", unique: true
    t.index ["document_id"], name: "index_jrc_relationship_document_versions_on_document_id"
    t.index ["uploaded_by_id"], name: "index_jrc_relationship_document_versions_on_uploaded_by_id"
  end

  create_table "jrc_relationship_expansion_signals", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id", null: false
    t.bigint "owner_id"
    t.jsonb "metadata", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.string "title", null: false
    t.string "status", default: "suggested", null: false
    t.bigint "product_id"
    t.bigint "deal_id"
    t.bigint "potential_cents", default: 0, null: false
    t.text "evidence"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "source_contract_id"
    t.bigint "source_product_id"
    t.index ["account_id", "assignment_id"], name: "expansion_signals_rel_scope"
    t.index ["account_id"], name: "index_jrc_relationship_expansion_signals_on_account_id"
    t.index ["deal_id"], name: "index_jrc_relationship_expansion_signals_on_deal_id"
    t.index ["owner_id"], name: "index_jrc_relationship_expansion_signals_on_owner_id"
    t.index ["product_id"], name: "index_jrc_relationship_expansion_signals_on_product_id"
    t.index ["source_contract_id"], name: "index_jrc_relationship_expansion_signals_on_source_contract_id"
    t.index ["source_product_id"], name: "index_jrc_relationship_expansion_signals_on_source_product_id"
  end

  create_table "jrc_relationship_handoff_cases", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id", null: false
    t.string "source_type", null: false
    t.bigint "source_id", null: false
    t.string "status", default: "pending", null: false
    t.jsonb "checklist", default: {}, null: false
    t.text "reason"
    t.bigint "decided_by_id"
    t.datetime "decided_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "source_type", "source_id"], name: "rel_handoff_source", unique: true
    t.index ["account_id"], name: "index_jrc_relationship_handoff_cases_on_account_id"
  end

  create_table "jrc_relationship_health_snapshots", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id", null: false
    t.bigint "viewer_id", null: false
    t.integer "config_version", null: false
    t.string "config_scope_key", null: false
    t.string "fingerprint", null: false
    t.decimal "score", precision: 5, scale: 2
    t.string "band", null: false
    t.jsonb "factors", default: [], null: false
    t.jsonb "signals", default: {}, null: false
    t.string "access_signature", null: false
    t.datetime "calculated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "assignment_id", "viewer_id", "calculated_at"], name: "rel_health_history"
    t.index ["account_id"], name: "index_jrc_relationship_health_snapshots_on_account_id"
    t.index ["assignment_id", "viewer_id", "fingerprint"], name: "rel_health_idempotency", unique: true
    t.index ["viewer_id"], name: "index_jrc_relationship_health_snapshots_on_viewer_id"
  end

  create_table "jrc_relationship_management_requests", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "requester_id", null: false
    t.integer "analyst_id"
    t.bigint "assignment_id"
    t.bigint "batch_review_id"
    t.bigint "resolution_event_id"
    t.string "kind", null: false
    t.string "state", default: "pending", null: false
    t.text "reason", null: false
    t.string "idempotency_key", null: false
    t.string "input_digest", null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "requester_id", "idempotency_key"], name: "rel_mgmt_request_key", unique: true
    t.index ["account_id"], name: "index_jrc_relationship_management_requests_on_account_id"
    t.index ["analyst_id"], name: "index_jrc_relationship_management_requests_on_analyst_id"
    t.index ["assignment_id"], name: "index_jrc_relationship_management_requests_on_assignment_id"
    t.index ["batch_review_id"], name: "index_jrc_relationship_management_requests_on_batch_review_id"
    t.index ["requester_id"], name: "index_jrc_relationship_management_requests_on_requester_id"
    t.index ["resolution_event_id"], name: "idx_on_resolution_event_id_c531b2bfa1"
    t.check_constraint "kind::text = 'transfer'::text AND assignment_id IS NOT NULL AND analyst_id IS NULL OR (kind::text = ANY (ARRAY['suspend'::character varying::text, 'restore'::character varying::text])) AND assignment_id IS NULL AND analyst_id IS NOT NULL", name: "rel_mgmt_request_origin"
    t.check_constraint "state::text = 'pending'::text AND batch_review_id IS NULL AND resolution_event_id IS NULL OR state::text = 'routed'::text AND (kind::text = 'transfer'::text AND batch_review_id IS NOT NULL AND resolution_event_id IS NULL OR (kind::text = ANY (ARRAY['suspend'::character varying::text, 'restore'::character varying::text])) AND resolution_event_id IS NOT NULL AND batch_review_id IS NULL)", name: "rel_mgmt_request_state"
  end

  create_table "jrc_relationship_playbook_executions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id", null: false
    t.bigint "playbook_id", null: false
    t.bigint "actor_id", null: false
    t.integer "version", null: false
    t.string "execution_key", null: false
    t.string "source_key", null: false
    t.jsonb "snapshot", null: false
    t.jsonb "step_source_keys", default: [], null: false
    t.string "status", default: "planned", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "execution_key"], name: "rel_playbook_execution", unique: true
    t.index ["account_id"], name: "index_jrc_relationship_playbook_executions_on_account_id"
    t.index ["actor_id"], name: "index_jrc_relationship_playbook_executions_on_actor_id"
  end

  create_table "jrc_relationship_playbook_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "playbook_id", null: false
    t.bigint "actor_id"
    t.integer "version", null: false
    t.jsonb "payload", null: false
    t.datetime "created_at", null: false
    t.index ["account_id"], name: "index_jrc_relationship_playbook_versions_on_account_id"
    t.index ["actor_id"], name: "index_jrc_relationship_playbook_versions_on_actor_id"
    t.index ["playbook_id", "version"], name: "rel_playbook_version", unique: true
  end

  create_table "jrc_relationship_playbooks", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.string "trigger_kind", null: false
    t.boolean "active", default: true, null: false
    t.jsonb "steps", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "conditions", default: [], null: false
    t.integer "version", default: 1, null: false
    t.index ["account_id"], name: "index_jrc_relationship_playbooks_on_account_id"
  end

  create_table "jrc_relationship_portfolio_group_assignments", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "portfolio_group_id", null: false
    t.bigint "assignment_id", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "assignment_id", "active"], name: "rel_group_customer_scope"
    t.index ["account_id", "portfolio_group_id", "assignment_id"], name: "rel_group_unique_customer", unique: true
    t.index ["account_id"], name: "rel_group_link_account"
  end

  create_table "jrc_relationship_portfolio_groups", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.text "objective", default: "", null: false
    t.bigint "owner_id", null: false
    t.bigint "team_id"
    t.bigint "business_unit_id"
    t.bigint "segment_id"
    t.string "visibility", default: "private", null: false
    t.string "status", default: "active", null: false
    t.jsonb "goals", default: [], null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "account_id, lower((name)::text)", name: "rel_group_unique_name", unique: true
    t.index ["account_id", "id"], name: "rel_group_tenant_ref", unique: true
    t.index ["account_id", "owner_id", "status"], name: "rel_group_owner"
    t.index ["account_id"], name: "rel_group_account"
    t.index ["team_id"], name: "index_jrc_relationship_portfolio_groups_on_team_id"
    t.check_constraint "jsonb_typeof(goals) = 'array'::text AND jsonb_array_length(goals) <= 50", name: "rel_group_goals"
    t.check_constraint "status::text = ANY (ARRAY['active'::character varying::text, 'archived'::character varying::text])", name: "rel_group_status"
    t.check_constraint "visibility::text <> 'team'::text OR team_id IS NOT NULL", name: "rel_group_team_visibility"
    t.check_constraint "visibility::text = ANY (ARRAY['private'::character varying::text, 'team'::character varying::text, 'account'::character varying::text])", name: "rel_group_visibility"
  end

  create_table "jrc_relationship_portfolio_history_receipts", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "portfolio_group_id", null: false
    t.bigint "audit_event_id", null: false
    t.jsonb "snapshot", null: false
    t.string "digest", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "portfolio_group_id", "id"], name: "idx_rel_portfolio_history_scope"
    t.index ["account_id"], name: "idx_on_account_id_089c2a52f6"
    t.index ["audit_event_id"], name: "idx_rel_portfolio_history_event", unique: true
    t.check_constraint "jsonb_typeof(snapshot) = 'object'::text AND digest::text ~ '^[a-f0-9]{64}$'::text", name: "rel_portfolio_history_shape"
  end

  create_table "jrc_relationship_processing_runs", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "viewer_id", null: false
    t.string "access_signature", null: false
    t.string "state", default: "running", null: false
    t.jsonb "requested_ids", default: [], null: false
    t.jsonb "outcomes", default: {}, null: false
    t.datetime "started_at", null: false
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "viewer_id", "created_at"], name: "rel_processing_viewer_history"
    t.index ["account_id"], name: "index_jrc_relationship_processing_runs_on_account_id"
    t.index ["viewer_id"], name: "index_jrc_relationship_processing_runs_on_viewer_id"
  end

  create_table "jrc_relationship_qbrs", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id", null: false
    t.bigint "owner_id"
    t.jsonb "metadata", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.string "title", null: false
    t.string "status", default: "scheduled", null: false
    t.datetime "scheduled_at", null: false
    t.text "agenda"
    t.text "summary"
    t.jsonb "participants", default: [], null: false
    t.jsonb "decisions", default: [], null: false
    t.bigint "activity_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "meeting_url"
    t.text "recording_url"
    t.string "provider", default: "external", null: false
    t.bigint "contact_id"
    t.bigint "contract_id"
    t.bigint "product_id"
    t.index ["account_id", "assignment_id"], name: "qbrs_rel_scope"
    t.index ["account_id"], name: "index_jrc_relationship_qbrs_on_account_id"
    t.index ["activity_id"], name: "index_jrc_relationship_qbrs_on_activity_id"
    t.index ["contact_id"], name: "index_jrc_relationship_qbrs_on_contact_id"
    t.index ["contract_id"], name: "index_jrc_relationship_qbrs_on_contract_id"
    t.index ["owner_id"], name: "index_jrc_relationship_qbrs_on_owner_id"
    t.index ["product_id"], name: "index_jrc_relationship_qbrs_on_product_id"
  end

  create_table "jrc_relationship_renewals", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id", null: false
    t.bigint "owner_id"
    t.jsonb "metadata", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.bigint "contract_id", null: false
    t.bigint "deal_id"
    t.date "renewal_on", null: false
    t.string "status", default: "open", null: false
    t.bigint "proposed_mrr_cents"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "assignment_id"], name: "renewals_rel_scope"
    t.index ["account_id"], name: "index_jrc_relationship_renewals_on_account_id"
    t.index ["contract_id", "renewal_on"], name: "rel_renewal_dedupe", unique: true
    t.index ["contract_id"], name: "index_jrc_relationship_renewals_on_contract_id"
    t.index ["deal_id"], name: "index_jrc_relationship_renewals_on_deal_id"
    t.index ["owner_id"], name: "index_jrc_relationship_renewals_on_owner_id"
  end

  create_table "jrc_relationship_retention_coverages", force: :cascade do |t|
    t.integer "account_id", null: false
    t.datetime "started_at", null: false
    t.index ["account_id"], name: "index_jrc_relationship_retention_coverages_on_account_id", unique: true
  end

  create_table "jrc_relationship_retention_states", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "customer_key", null: false
    t.bigint "assignment_id", null: false
    t.bigint "owner_id"
    t.bigint "team_id"
    t.bigint "business_unit_id"
    t.jsonb "facts", null: false
    t.datetime "observed_at", null: false
    t.index ["account_id", "customer_key", "observed_at", "id"], name: "rel_retention_customer_time"
    t.index ["account_id"], name: "index_jrc_relationship_retention_states_on_account_id"
    t.check_constraint "customer_key::text ~ '^(company|contact):[1-9][0-9]*$'::text AND jsonb_typeof(facts) = 'object'::text", name: "rel_retention_identity"
  end

  create_table "jrc_relationship_risk_cases", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id", null: false
    t.bigint "owner_id"
    t.jsonb "metadata", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.string "kind", default: "manual", null: false
    t.string "severity", default: "high", null: false
    t.string "status", default: "detected", null: false
    t.text "reason", null: false
    t.string "source_key", null: false
    t.datetime "due_at"
    t.text "outcome"
    t.jsonb "plan", default: {}, null: false
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "mrr_at_risk_cents"
    t.jsonb "financial_snapshot", default: {}, null: false
    t.datetime "financial_captured_at"
    t.index ["account_id", "assignment_id"], name: "risk_cases_rel_scope"
    t.index ["account_id"], name: "index_jrc_relationship_risk_cases_on_account_id"
    t.index ["assignment_id", "source_key"], name: "rel_risk_dedupe", unique: true
    t.index ["owner_id"], name: "index_jrc_relationship_risk_cases_on_owner_id"
  end

  create_table "jrc_relationship_success_plans", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id", null: false
    t.bigint "owner_id"
    t.jsonb "metadata", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.string "title", null: false
    t.string "status", default: "active", null: false
    t.date "target_on"
    t.jsonb "goals", default: [], null: false
    t.bigint "project_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "contract_id"
    t.bigint "product_id"
    t.index ["account_id", "assignment_id"], name: "success_plans_rel_scope"
    t.index ["account_id"], name: "index_jrc_relationship_success_plans_on_account_id"
    t.index ["contract_id"], name: "index_jrc_relationship_success_plans_on_contract_id"
    t.index ["owner_id"], name: "index_jrc_relationship_success_plans_on_owner_id"
    t.index ["product_id"], name: "index_jrc_relationship_success_plans_on_product_id"
    t.index ["project_id"], name: "index_jrc_relationship_success_plans_on_project_id"
  end

  create_table "jrc_relationship_survey_definitions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.string "code", null: false
    t.string "kind", null: false
    t.string "status", default: "draft", null: false
    t.integer "version", default: 1, null: false
    t.jsonb "questions", default: [], null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "code"], name: "rel_survey_definition_code", unique: true
    t.index ["account_id"], name: "index_jrc_relationship_survey_definitions_on_account_id"
  end

  create_table "jrc_relationship_survey_dispatch_decisions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "survey_id"
    t.bigint "rule_id"
    t.string "source_type", null: false
    t.bigint "source_id", null: false
    t.string "cycle_key", null: false
    t.string "evaluation_key", null: false
    t.string "state", null: false
    t.string "reason", null: false
    t.integer "rule_version"
    t.datetime "evaluated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "evaluation_key"], name: "rel_survey_decision_identity", unique: true
    t.index ["account_id"], name: "index_jrc_relationship_survey_dispatch_decisions_on_account_id"
  end

  create_table "jrc_relationship_survey_model_drafts", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "definition_id"
    t.bigint "creator_id", null: false
    t.string "code", limit: 32, null: false
    t.jsonb "payload", default: {}, null: false
    t.jsonb "published_payload", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.string "publication_key", limit: 100
    t.string "publication_digest", limit: 64
    t.datetime "published_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "code"], name: "idx_sd_survey_model_code", unique: true
    t.index ["account_id"], name: "index_jrc_relationship_survey_model_drafts_on_account_id"
    t.index ["creator_id"], name: "index_jrc_relationship_survey_model_drafts_on_creator_id"
    t.index ["definition_id"], name: "idx_sd_survey_model_definition", unique: true
  end

  create_table "jrc_relationship_survey_rules", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "definition_id", null: false
    t.bigint "execution_member_id"
    t.string "name", null: false
    t.boolean "active", default: false, null: false
    t.integer "version", default: 1, null: false
    t.integer "priority", default: 0, null: false
    t.jsonb "matchers", default: {}, null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_jrc_relationship_survey_rules_on_account_id"
  end

  create_table "jrc_relationship_survey_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "entity_type", null: false
    t.bigint "entity_id", null: false
    t.integer "version", null: false
    t.bigint "actor_id"
    t.jsonb "payload", null: false
    t.datetime "created_at", null: false
    t.index ["account_id"], name: "index_jrc_relationship_survey_versions_on_account_id"
    t.index ["actor_id"], name: "index_jrc_relationship_survey_versions_on_actor_id"
    t.index ["entity_type", "entity_id", "version"], name: "rel_survey_version_identity", unique: true
  end

  create_table "jrc_relationship_surveys", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "assignment_id"
    t.bigint "owner_id"
    t.jsonb "metadata", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.string "kind", default: "nps", null: false
    t.string "token_digest", null: false
    t.datetime "expires_at", null: false
    t.datetime "responded_at"
    t.integer "score"
    t.text "comment"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "company_id"
    t.bigint "contact_id"
    t.bigint "contract_id"
    t.bigint "product_id"
    t.bigint "definition_id"
    t.bigint "rule_id"
    t.bigint "execution_member_id"
    t.bigint "team_id"
    t.bigint "agent_id"
    t.string "source_type"
    t.bigint "source_id"
    t.string "cycle_key"
    t.integer "rule_version"
    t.integer "definition_version"
    t.jsonb "definition_snapshot", default: {}, null: false
    t.jsonb "rule_snapshot", default: {}, null: false
    t.jsonb "answers", default: {}, null: false
    t.string "classification"
    t.string "status", default: "awaiting", null: false
    t.datetime "scheduled_at"
    t.datetime "sent_at"
    t.datetime "dispatch_started_at"
    t.string "provider_id"
    t.datetime "delivered_at"
    t.datetime "failed_at"
    t.string "failure_code"
    t.string "treatment_status", default: "untreated", null: false
    t.text "treatment_cause"
    t.datetime "treated_at"
    t.integer "attempts", default: 0, null: false
    t.index ["account_id", "assignment_id"], name: "surveys_rel_scope"
    t.index ["account_id", "source_type", "source_id", "cycle_key", "rule_id", "rule_version"], name: "rel_survey_origin_cycle_rule", unique: true, where: "(source_type IS NOT NULL)"
    t.index ["account_id", "status", "scheduled_at"], name: "rel_survey_dispatch_queue"
    t.index ["account_id"], name: "index_jrc_relationship_surveys_on_account_id"
    t.index ["owner_id"], name: "index_jrc_relationship_surveys_on_owner_id"
    t.index ["token_digest"], name: "index_jrc_relationship_surveys_on_token_digest", unique: true
  end

  create_table "jrc_service_desk_automation_drafts", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "account_user_id", null: false
    t.string "kind", null: false
    t.string "code", null: false
    t.jsonb "payload", default: {}, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "account_user_id", "kind", "code"], name: "jrc_sd_draft_identity", unique: true
  end

  create_table "jrc_service_desk_automation_publications", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "published_by_membership_id", null: false
    t.string "kind", null: false
    t.string "code", null: false
    t.string "name", null: false
    t.text "description", default: "", null: false
    t.bigint "service_id"
    t.integer "version", null: false
    t.boolean "enabled", default: false, null: false
    t.jsonb "definition", null: false
    t.jsonb "native_versions", null: false
    t.string "digest", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_automation_publication_scope", unique: true
    t.index ["account_id", "unit_id", "kind", "code", "version"], name: "jrc_sd_automation_publication_version", unique: true
    t.check_constraint "(kind::text = ANY (ARRAY['lifecycle'::character varying::text, 'operational'::character varying::text])) AND version > 0", name: "jrc_sd_automation_publication_kind"
  end

  create_table "jrc_service_desk_case_links", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "incident_id", null: false
    t.bigint "ticket_id"
    t.bigint "related_incident_id"
    t.bigint "created_by_membership_id", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["incident_id", "related_incident_id"], name: "jrc_sd_case_incident_unique", unique: true, where: "(related_incident_id IS NOT NULL)"
    t.index ["incident_id", "ticket_id"], name: "jrc_sd_case_ticket_unique", unique: true, where: "(ticket_id IS NOT NULL)"
    t.index ["related_incident_id", "active"], name: "jrc_sd_case_problem_reverse"
    t.index ["ticket_id", "active"], name: "jrc_sd_case_ticket_reverse"
    t.check_constraint "(ticket_id IS NULL) <> (related_incident_id IS NULL)", name: "jrc_sd_case_link_one_target"
    t.check_constraint "related_incident_id IS NULL OR related_incident_id <> incident_id", name: "jrc_sd_case_no_self_link"
  end

  create_table "jrc_service_desk_case_resource_links", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "incident_id", null: false
    t.bigint "created_by_membership_id", null: false
    t.bigint "project_id"
    t.bigint "task_id"
    t.bigint "article_id"
    t.bigint "approval_request_id"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["incident_id", "approval_request_id"], name: "jrc_sd_case_resource_approval_request_id_unique", unique: true, where: "(approval_request_id IS NOT NULL)"
    t.index ["incident_id", "article_id"], name: "jrc_sd_case_resource_article_id_unique", unique: true, where: "(article_id IS NOT NULL)"
    t.index ["incident_id", "task_id"], name: "jrc_sd_case_resource_task_id_unique", unique: true, where: "(task_id IS NOT NULL)"
    t.check_constraint "(\nCASE\n    WHEN task_id IS NOT NULL THEN 1\n    ELSE 0\nEND +\nCASE\n    WHEN article_id IS NOT NULL THEN 1\n    ELSE 0\nEND +\nCASE\n    WHEN approval_request_id IS NOT NULL THEN 1\n    ELSE 0\nEND) = 1", name: "jrc_sd_case_resource_one_target"
    t.check_constraint "(task_id IS NULL) = (project_id IS NULL)", name: "jrc_sd_case_resource_project_task"
  end

  create_table "jrc_service_desk_categories", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.string "code", limit: 80, null: false
    t.string "name", limit: 255, null: false
    t.boolean "active", default: true, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "parent_id"
    t.jsonb "form_fields", default: [], null: false
    t.index ["account_id", "unit_id", "active"], name: "jrc_sd_categories_active"
    t.index ["account_id", "unit_id", "code"], name: "jrc_sd_categories_code", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_categories_scope_ref", unique: true
    t.check_constraint "btrim(code::text) <> ''::text AND btrim(name::text) <> ''::text", name: "jrc_sd_categories_names"
    t.check_constraint "parent_id IS NULL OR parent_id <> id", name: "jrc_sd_r3_category_not_self"
  end

  create_table "jrc_service_desk_clock_alert_deliveries", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "ticket_event_id", null: false
    t.bigint "recipient_account_user_id", null: false
    t.bigint "notification_id"
    t.string "channel", null: false
    t.string "state", default: "queued", null: false
    t.string "reason"
    t.integer "attempts", default: 0, null: false
    t.datetime "dispatch_started_at"
    t.datetime "accepted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["ticket_event_id", "recipient_account_user_id", "channel"], name: "jrc_sd_clock_alert_once", unique: true
  end

  create_table "jrc_service_desk_incident_entries", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "incident_id", null: false
    t.bigint "actor_membership_id", null: false
    t.string "event_type", limit: 60, null: false
    t.text "body"
    t.jsonb "data", default: {}, null: false
    t.string "idempotency_key", limit: 120, null: false
    t.string "request_fingerprint", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "incident_id", "actor_membership_id", "idempotency_key"], name: "jrc_sd_case_entry_request_unique", unique: true
    t.index ["incident_id", "created_at", "id"], name: "jrc_sd_case_timeline_idx"
  end

  create_table "jrc_service_desk_incidents", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "created_by_membership_id", null: false
    t.bigint "primary_ticket_id"
    t.string "title", limit: 255, null: false
    t.text "description"
    t.string "severity", null: false
    t.string "status", default: "open", null: false
    t.text "impact"
    t.text "cause"
    t.text "workaround"
    t.text "resolution"
    t.datetime "started_at", null: false
    t.datetime "resolved_at"
    t.string "idempotency_key", limit: 120, null: false
    t.string "request_fingerprint", limit: 64, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "resource_kind", default: "incident", null: false
    t.bigint "owner_membership_id"
    t.bigint "service_id"
    t.bigint "category_id"
    t.datetime "closed_at"
    t.jsonb "details", default: {}, null: false
    t.bigint "approval_issuer_company_id"
    t.bigint "approval_business_unit_id"
    t.index ["account_id", "unit_id", "created_by_membership_id", "idempotency_key"], name: "jrc_sd_incident_request_unique", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_incident_scope_ref", unique: true
    t.index ["account_id", "unit_id", "resource_kind", "status", "created_at"], name: "jrc_sd_case_board_idx"
    t.check_constraint "jsonb_typeof(details) = 'object'::text", name: "jrc_sd_case_details_object"
    t.check_constraint "resource_kind::text = ANY (ARRAY['incident'::character varying::text, 'problem'::character varying::text])", name: "jrc_sd_r3_incident_kind"
  end

  create_table "jrc_service_desk_lifecycle_pauses", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "lifecycle_policy_version_id", null: false
    t.bigint "sla_cycle_id"
    t.bigint "started_by_membership_id", null: false
    t.bigint "ended_by_membership_id"
    t.string "reason_code", limit: 80, null: false
    t.jsonb "clocks", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_lc_lifecycle_pauses_ref", unique: true
    t.index ["account_id", "unit_id", "ticket_id"], name: "jrc_sd_lc_one_pause", unique: true, where: "(ended_at IS NULL)"
    t.check_constraint "jsonb_typeof(clocks) = 'array'::text AND clocks <@ '[\"first_response\", \"attendance\", \"resolution\"]'::jsonb AND (ended_at IS NULL) = (ended_by_membership_id IS NULL) AND (ended_at IS NULL OR ended_at >= started_at)", name: "jrc_sd_lc_pause_period"
  end

  create_table "jrc_service_desk_lifecycle_policies", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "service_id"
    t.string "name", limit: 255, null: false
    t.boolean "enabled", default: false, null: false
    t.bigint "current_version_id"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_lc_lifecycle_policies_ref", unique: true
    t.index ["account_id", "unit_id", "service_id"], name: "jrc_sd_lc_service_policy", unique: true, where: "(service_id IS NOT NULL)"
    t.index ["account_id", "unit_id"], name: "jrc_sd_lc_unit_policy", unique: true, where: "(service_id IS NULL)"
  end

  create_table "jrc_service_desk_lifecycle_policy_versions", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "lifecycle_policy_id", null: false
    t.bigint "actor_membership_id", null: false
    t.integer "version", null: false
    t.jsonb "definition", null: false
    t.jsonb "status_phases", null: false
    t.jsonb "publication", null: false
    t.string "digest", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_lc_lifecycle_policy_versions_ref", unique: true
    t.index ["account_id", "unit_id", "lifecycle_policy_id", "id"], name: "jrc_sd_lc_version_parent_ref", unique: true
    t.index ["lifecycle_policy_id", "version"], name: "jrc_sd_lc_version_number", unique: true
    t.check_constraint "version > 0 AND jsonb_typeof(definition) = 'object'::text AND digest::text ~ '^[a-f0-9]{64}$'::text", name: "jrc_sd_lc_version_valid"
  end

  create_table "jrc_service_desk_lifecycle_transitions", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "lifecycle_policy_version_id", null: false
    t.bigint "actor_membership_id", null: false
    t.bigint "from_status_id", null: false
    t.bigint "to_status_id", null: false
    t.string "action", limit: 32, null: false
    t.string "rule_key", limit: 80, null: false
    t.string "request_key", limit: 120, null: false
    t.string "fingerprint", limit: 64, null: false
    t.datetime "occurred_at", null: false
    t.jsonb "payload", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "ticket_id", "actor_membership_id", "request_key"], name: "jrc_sd_lc_transition_key", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_lc_lifecycle_transitions_ref", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "occurred_at", "id"], name: "jrc_sd_lc_transition_timeline"
    t.check_constraint "(action::text = ANY (ARRAY['pause'::character varying::text, 'resume'::character varying::text, 'resolve'::character varying::text, 'close'::character varying::text, 'cancel'::character varying::text, 'reopen'::character varying::text, 'work_status'::character varying::text])) AND jsonb_typeof(payload) = 'object'::text AND fingerprint::text ~ '^[a-f0-9]{64}$'::text AND btrim(request_key::text) <> ''::text", name: "jrc_sd_lc_transition_valid"
  end

  create_table "jrc_service_desk_notification_deliveries", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "ticket_note_id"
    t.bigint "notification_policy_version_id"
    t.bigint "execution_membership_id", null: false
    t.bigint "conversation_id"
    t.bigint "message_id"
    t.string "channel", null: false
    t.string "recipient"
    t.string "state", default: "blocked", null: false
    t.string "reason"
    t.string "provider_id"
    t.string "payload_digest"
    t.datetime "dispatch_started_at"
    t.datetime "sent_at"
    t.datetime "delivered_at"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "ticket_event_id"
    t.jsonb "source_snapshot", default: {}, null: false
    t.string "source_digest"
    t.integer "attempt_number", default: 1, null: false
    t.bigint "original_delivery_id"
    t.string "request_key"
    t.string "request_fingerprint"
    t.datetime "read_at"
    t.datetime "reconciled_at"
    t.bigint "recipient_contact_id"
    t.datetime "not_before"
    t.index "ticket_event_id, channel, COALESCE(recipient, ''::character varying), attempt_number", name: "jrc_sd_event_recipient_attempt_unique", unique: true, where: "(ticket_event_id IS NOT NULL)"
    t.index "ticket_note_id, channel, COALESCE(recipient_contact_id, (0)::bigint), attempt_number", name: "jrc_sd_note_recipient_attempt_unique", unique: true, where: "(ticket_note_id IS NOT NULL)"
    t.index ["account_id", "unit_id", "execution_membership_id", "request_key"], name: "jrc_sd_delivery_manual_request_unique", unique: true, where: "(request_key IS NOT NULL)"
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_r2_delivery_scope_ref", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "notification_deliveries_scope_ref", unique: true
    t.check_constraint "(ticket_note_id IS NULL) <> (ticket_event_id IS NULL)", name: "jrc_sd_delivery_one_origin"
    t.check_constraint "attempt_number > 0", name: "jrc_sd_delivery_attempt_positive"
    t.check_constraint "original_delivery_id IS NULL OR original_delivery_id <> id", name: "jrc_sd_delivery_original_distinct"
  end

  create_table "jrc_service_desk_notification_policy_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "published_by_membership_id", null: false
    t.string "event_type", null: false
    t.string "channel", null: false
    t.integer "version", null: false
    t.boolean "enabled", default: false, null: false
    t.bigint "inbox_id"
    t.text "template", null: false
    t.string "template_version", null: false
    t.string "digest", null: false
    t.datetime "created_at", null: false
    t.bigint "ticket_type_id"
    t.bigint "service_id"
    t.string "display_name", limit: 255
    t.text "description"
    t.jsonb "settings", default: {}, null: false
    t.index "account_id, unit_id, event_type, channel, COALESCE(ticket_type_id, (0)::bigint), COALESCE(service_id, (0)::bigint), version", name: "jrc_sd_r3_notification_scoped_version", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_notification_policy_scope_ref", unique: true
  end

  create_table "jrc_service_desk_ola_clocks", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "queue_id", null: false
    t.bigint "sla_snapshot_id"
    t.integer "budget_seconds", null: false
    t.string "time_basis", null: false
    t.boolean "pause_waiting", null: false
    t.string "policy_revision", null: false
    t.string "state", default: "running", null: false
    t.datetime "started_at", null: false
    t.datetime "anchor_at", null: false
    t.datetime "due_at", null: false
    t.datetime "ended_at"
    t.float "elapsed_seconds", default: 0.0, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "escalation_snapshot", default: {}, null: false
    t.string "kind", default: "queue_residence", null: false
    t.uuid "entry_key", default: -> { "gen_random_uuid()" }, null: false
    t.bigint "queue_policy_version_id"
    t.jsonb "calendar_snapshot", default: {}, null: false
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "ola_clocks_scope_ref", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "kind"], name: "jrc_sd_ola_active_kind_unique", unique: true, where: "((state)::text = ANY (ARRAY[('running'::character varying)::text, ('paused'::character varying)::text]))"
    t.check_constraint "kind::text = ANY (ARRAY['queue_residence'::character varying::text, 'first_response'::character varying::text, 'update'::character varying::text, 'resolution'::character varying::text])", name: "jrc_sd_ola_kind"
  end

  create_table "jrc_service_desk_operational_resources", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "created_by_membership_id", null: false
    t.bigint "owner_membership_id"
    t.bigint "company_id"
    t.bigint "approval_id"
    t.string "name", null: false
    t.string "resource_kind", null: false
    t.string "state", null: false
    t.string "priority", null: false
    t.string "idempotency_key", null: false
    t.string "request_fingerprint", null: false
    t.string "code"
    t.text "description"
    t.datetime "planned_start_at"
    t.datetime "planned_end_at"
    t.jsonb "details", default: {}, null: false
    t.jsonb "history", default: [], null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "created_by_membership_id", "idempotency_key"], name: "jrc_sd_r3_resource_request", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_r3_resource_scope", unique: true
    t.index ["account_id", "unit_id", "resource_kind", "code"], name: "jrc_sd_r3_resource_code", unique: true, where: "(code IS NOT NULL)"
    t.check_constraint "(resource_kind::text = ANY (ARRAY['change'::character varying::text, 'asset'::character varying::text])) AND (priority::text = ANY (ARRAY['low'::character varying::text, 'normal'::character varying::text, 'high'::character varying::text, 'critical'::character varying::text]))", name: "jrc_sd_r3_resource_values"
    t.check_constraint "planned_end_at IS NULL OR planned_start_at IS NOT NULL AND planned_end_at > planned_start_at", name: "jrc_sd_r3_resource_window"
    t.check_constraint "resource_kind::text = 'change'::text AND (state::text = ANY (ARRAY['requested'::character varying::text, 'planned'::character varying::text, 'approved'::character varying::text, 'in_progress'::character varying::text, 'completed'::character varying::text, 'cancelled'::character varying::text])) OR resource_kind::text = 'asset'::text AND (state::text = ANY (ARRAY['active'::character varying::text, 'inactive'::character varying::text, 'retired'::character varying::text]))", name: "jrc_sd_r3_resource_state"
  end

  create_table "jrc_service_desk_operational_rule_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "published_by_membership_id", null: false
    t.string "kind", null: false
    t.integer "version", null: false
    t.boolean "enabled", default: false, null: false
    t.jsonb "definition", null: false
    t.string "digest", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_rule_scope_unique", unique: true
    t.index ["account_id", "unit_id", "kind", "version"], name: "jrc_sd_rule_version_unique", unique: true
    t.check_constraint "jsonb_typeof(definition) = 'object'::text AND digest::text ~ '^[a-f0-9]{64}$'::text", name: "jrc_sd_rule_definition"
    t.check_constraint "kind::text = ANY (ARRAY['routing'::character varying::text, 'priority_matrix'::character varying::text, 'sla_selection'::character varying::text, 'approval_deadline'::character varying::text, 'recurrence'::character varying::text])", name: "jrc_sd_rule_finite_kind"
    t.check_constraint "version > 0", name: "jrc_sd_rule_positive_version"
  end

  create_table "jrc_service_desk_operator_companies", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "code", limit: 80, null: false
    t.string "name", limit: 255, null: false
    t.boolean "active", default: true, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "code"], name: "jrc_sd_operator_code", unique: true
    t.index ["account_id", "id"], name: "jrc_sd_operator_ref", unique: true
    t.check_constraint "btrim(code::text) <> ''::text AND btrim(name::text) <> ''::text", name: "jrc_sd_operator_companies_names"
  end

  create_table "jrc_service_desk_portal_grants", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.bigint "company_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "contact_inbox_id", null: false
    t.bigint "granted_by_id", null: false
    t.boolean "active", default: false, null: false
    t.string "role", default: "requester", null: false
    t.jsonb "visible_contact_ids", default: [], null: false
    t.boolean "expose_sla", default: false, null: false
    t.datetime "expires_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "establishment_ids", default: [], null: false
    t.index ["user_id", "account_id", "company_id", "contact_inbox_id"], name: "jrc_sd_pg_identity", unique: true
    t.index ["user_id", "active"], name: "jrc_sd_pg_access"
    t.check_constraint "jsonb_typeof(establishment_ids) = 'array'::text AND jsonb_array_length(establishment_ids) <= 1000", name: "jrc_sd_grant_establishments"
    t.check_constraint "jsonb_typeof(visible_contact_ids) = 'array'::text AND jsonb_array_length(visible_contact_ids) <= 100", name: "jrc_sd_pg_visible_contacts"
    t.check_constraint "role::text = ANY (ARRAY['requester'::character varying::text, 'manager'::character varying::text, 'organization_admin'::character varying::text])", name: "jrc_sd_pg_role"
  end

  create_table "jrc_service_desk_portal_requests", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "service_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "contact_inbox_id", null: false
    t.bigint "inbox_id", null: false
    t.bigint "execution_membership_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "message_id", null: false
    t.string "request_key", limit: 120, null: false
    t.string "fingerprint", limit: 64, null: false
    t.string "service_revision", limit: 64, null: false
    t.jsonb "service_snapshot", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "contact_id", "request_key"], name: "jrc_sd_portal_request_unique", unique: true
  end

  create_table "jrc_service_desk_priorities", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.string "code", limit: 80, null: false
    t.string "name", limit: 255, null: false
    t.boolean "active", default: true, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "position", null: false
    t.index ["account_id", "unit_id", "active"], name: "jrc_sd_priorities_active"
    t.index ["account_id", "unit_id", "code"], name: "jrc_sd_priorities_code", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_priorities_scope_ref", unique: true
    t.check_constraint "\"position\" >= 0", name: "jrc_sd_priority_position"
    t.check_constraint "btrim(code::text) <> ''::text AND btrim(name::text) <> ''::text", name: "jrc_sd_priorities_names"
  end

  create_table "jrc_service_desk_queue_policy_versions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "queue_id", null: false
    t.bigint "published_by_membership_id", null: false
    t.integer "version", null: false
    t.jsonb "definition", null: false
    t.string "digest", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_queue_policy_scope", unique: true
    t.index ["queue_id", "version"], name: "jrc_sd_queue_policy_version_unique", unique: true
  end

  create_table "jrc_service_desk_queues", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.string "code", limit: 80, null: false
    t.string "name", limit: 255, null: false
    t.boolean "active", default: true, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "team_id"
    t.string "distribution_mode", default: "manual", null: false
    t.jsonb "required_skills", default: [], null: false
    t.integer "ola_budget_seconds"
    t.string "ola_time_basis"
    t.boolean "ola_pause_waiting", default: false, null: false
    t.jsonb "ola_escalation_policy", default: {}, null: false
    t.jsonb "ola_targets", default: {}, null: false
    t.jsonb "ola_calendar", default: {}, null: false
    t.bigint "current_policy_version_id"
    t.index ["account_id", "team_id"], name: "jrc_sd_queue_team"
    t.index ["account_id", "unit_id", "active"], name: "jrc_sd_queues_active"
    t.index ["account_id", "unit_id", "code"], name: "jrc_sd_queues_code", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_queues_scope_ref", unique: true
    t.check_constraint "btrim(code::text) <> ''::text AND btrim(name::text) <> ''::text", name: "jrc_sd_queues_names"
  end

  create_table "jrc_service_desk_report_exports", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "account_user_id", null: false
    t.string "format", null: false
    t.string "state", default: "queued", null: false
    t.jsonb "filters", default: {}, null: false
    t.jsonb "metadata", default: {}, null: false
    t.integer "record_count"
    t.integer "expected_count", null: false
    t.string "authorization_signature"
    t.string "error_code"
    t.datetime "observed_at"
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "account_user_id", "created_at"], name: "jrc_sd_report_exports_owner"
    t.index ["account_id"], name: "index_jrc_service_desk_report_exports_on_account_id"
    t.index ["account_user_id"], name: "index_jrc_service_desk_report_exports_on_account_user_id"
    t.index ["unit_id"], name: "index_jrc_service_desk_report_exports_on_unit_id"
  end

  create_table "jrc_service_desk_resource_ticket_links", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "operational_resource_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "linked_by_membership_id", null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "operational_resource_id", "ticket_id"], name: "jrc_sd_r3_resource_ticket_unique", unique: true
  end

  create_table "jrc_service_desk_rule_executions", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "rule_version_id", null: false
    t.string "operation_key", null: false
    t.jsonb "result", default: {}, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "operation_key"], name: "jrc_sd_rule_once", unique: true
  end

  create_table "jrc_service_desk_services", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "unit_id", null: false
    t.string "name", limit: 255, null: false
    t.string "code", limit: 80, null: false
    t.boolean "active", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.jsonb "form_fields", default: [], null: false
    t.bigint "default_priority_id"
    t.bigint "default_queue_id"
    t.boolean "approval_required", default: false, null: false
    t.boolean "portal_enabled", default: false, null: false
    t.bigint "portal_inbox_id"
    t.bigint "portal_execution_membership_id"
    t.bigint "default_category_id"
    t.bigint "default_ticket_type_id"
    t.bigint "default_assignee_membership_id"
    t.jsonb "allowed_company_ids", default: [], null: false
    t.jsonb "allowed_contract_ids", default: [], null: false
    t.integer "portal_history_days"
    t.datetime "portal_access_until"
    t.index ["account_id", "unit_id", "code"], name: "jrc_sd_lc_service_code", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_lc_services_ref", unique: true
    t.check_constraint "NOT portal_enabled OR portal_inbox_id IS NOT NULL AND portal_execution_membership_id IS NOT NULL AND default_priority_id IS NOT NULL", name: "jrc_sd_service_portal_config_check"
    t.check_constraint "btrim(name::text) <> ''::text AND btrim(code::text) <> ''::text", name: "jrc_sd_lc_service_names"
    t.check_constraint "portal_history_days IS NULL OR portal_history_days > 0", name: "jrc_sd_r3_portal_history_positive"
  end

  create_table "jrc_service_desk_sla_clocks", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "sla_cycle_id", null: false
    t.string "kind", limit: 24, null: false
    t.string "state", limit: 24, null: false
    t.bigint "budget_seconds", null: false
    t.decimal "elapsed_seconds", precision: 20, scale: 6, null: false
    t.datetime "anchor_at", null: false
    t.datetime "due_at", null: false
    t.datetime "achieved_at"
    t.string "calculator_version", limit: 100, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_lc_sla_clocks_ref", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "sla_cycle_id", "kind"], name: "jrc_sd_lc_clock_kind", unique: true
    t.check_constraint "(kind::text = ANY (ARRAY['first_response'::character varying::text, 'attendance'::character varying::text, 'resolution'::character varying::text])) AND (state::text = ANY (ARRAY['running'::character varying::text, 'paused'::character varying::text, 'completed'::character varying::text, 'stopped'::character varying::text])) AND budget_seconds > 0 AND elapsed_seconds >= 0::numeric", name: "jrc_sd_lc_clock_values"
    t.check_constraint "(state::text = 'completed'::text) = (achieved_at IS NOT NULL)", name: "jrc_sd_lc_clock_completion"
  end

  create_table "jrc_service_desk_sla_cycles", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "lifecycle_policy_version_id", null: false
    t.bigint "sla_snapshot_id", null: false
    t.integer "number", null: false
    t.datetime "started_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_lc_sla_cycles_ref", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "number"], name: "jrc_sd_lc_cycle_number", unique: true
    t.check_constraint "number > 0", name: "jrc_sd_lc_cycle_number_valid"
  end

  create_table "jrc_service_desk_sla_milestones", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "sla_snapshot_id", null: false
    t.string "kind", limit: 24, null: false
    t.datetime "due_at"
    t.datetime "calculated_at"
    t.string "calculator_version", limit: 100
    t.datetime "achieved_at"
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "due_at"], name: "jrc_sd_milestone_due"
    t.index ["account_id", "unit_id", "sla_snapshot_id", "kind"], name: "jrc_sd_milestone_unique", unique: true
    t.index ["account_id", "unit_id", "ticket_id"], name: "jrc_sd_milestone_ticket"
    t.check_constraint "due_at IS NULL AND calculated_at IS NULL AND calculator_version IS NULL OR due_at IS NOT NULL AND calculated_at IS NOT NULL AND calculator_version IS NOT NULL AND btrim(calculator_version::text) <> ''::text", name: "jrc_sd_milestone_calculation"
    t.check_constraint "kind::text = ANY (ARRAY['first_response'::character varying::text, 'resolution'::character varying::text])", name: "jrc_sd_milestone_kind"
  end

  create_table "jrc_service_desk_sla_snapshots", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.integer "version", null: false
    t.string "source_system", limit: 255, null: false
    t.string "source_reference", limit: 255, null: false
    t.string "source_version", limit: 255, null: false
    t.string "policy_key", limit: 255, null: false
    t.string "policy_version", limit: 255, null: false
    t.string "calendar_key", limit: 255, null: false
    t.string "calendar_version", limit: 255, null: false
    t.string "calendar_scope", limit: 24, null: false
    t.string "timezone", limit: 100, null: false
    t.jsonb "contract_conditions", null: false
    t.jsonb "policy_conditions", null: false
    t.jsonb "calendar_conditions", null: false
    t.datetime "captured_at", null: false
    t.datetime "applied_at", null: false
    t.string "payload_digest", limit: 64, null: false
    t.datetime "created_at", null: false
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_snapshot_ref", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "payload_digest"], name: "jrc_sd_snapshot_deduplicate", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "version"], name: "jrc_sd_snapshot_version", unique: true
    t.check_constraint "calendar_scope::text = ANY (ARRAY['account'::character varying::text, 'operator_company'::character varying::text, 'unit'::character varying::text])", name: "jrc_sd_snapshot_scope"
    t.check_constraint "jsonb_typeof(calendar_conditions) = 'object'::text", name: "jrc_sd_snapshot_calendar_conditions"
    t.check_constraint "jsonb_typeof(contract_conditions) = 'object'::text", name: "jrc_sd_snapshot_contract_conditions"
    t.check_constraint "jsonb_typeof(policy_conditions) = 'object'::text", name: "jrc_sd_snapshot_policy_conditions"
    t.check_constraint "payload_digest::text ~ '^[a-f0-9]{64}$'::text", name: "jrc_sd_snapshot_digest"
    t.check_constraint "version > 0", name: "jrc_sd_snapshot_version_positive"
  end

  create_table "jrc_service_desk_ticket_approvals", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "requested_by_membership_id", null: false
    t.bigint "approver_membership_id"
    t.string "title", limit: 255, null: false
    t.text "description"
    t.datetime "due_at", null: false
    t.string "status", default: "pending", null: false
    t.text "comment"
    t.datetime "decided_at"
    t.string "idempotency_key", limit: 120, null: false
    t.string "request_fingerprint", limit: 64, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "approver_team_id"
    t.bigint "approver_custom_role_id"
    t.bigint "decided_by_membership_id"
    t.bigint "escalated_by_membership_id"
    t.string "approver_role"
    t.jsonb "history", default: [], null: false
    t.bigint "deadline_rule_version_id"
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_r3_approval_scope", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "ticket_approvals_scope_ref", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "requested_by_membership_id", "idempotency_key"], name: "jrc_sd_approval_request_unique", unique: true
    t.index ["due_at", "id"], name: "jrc_sd_pending_deadline_scan", where: "(((status)::text = 'pending'::text) AND (deadline_rule_version_id IS NOT NULL))"
    t.check_constraint "num_nonnulls(approver_membership_id, approver_team_id, approver_role, approver_custom_role_id) = 1", name: "jrc_sd_r3_approval_one_authority"
  end

  create_table "jrc_service_desk_ticket_conversations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.integer "conversation_id", null: false
    t.bigint "linked_by_membership_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "conversation_id"], name: "jrc_sd_conversation_reverse"
    t.index ["account_id", "unit_id", "linked_by_membership_id"], name: "jrc_sd_conversation_actor"
    t.index ["account_id", "unit_id", "ticket_id", "conversation_id"], name: "jrc_sd_conversation_link_unique", unique: true
  end

  create_table "jrc_service_desk_ticket_events", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "actor_membership_id", null: false
    t.string "event_type", limit: 80, null: false
    t.jsonb "data", default: {}, null: false
    t.string "correlation_id", limit: 120
    t.datetime "created_at", null: false
    t.string "visibility", limit: 40, default: "internal", null: false
    t.bigint "audience_team_id"
    t.index ["account_id", "event_type", "created_at"], name: "jrc_sd_event_type"
    t.index ["account_id", "unit_id", "actor_membership_id", "correlation_id"], name: "jrc_sd_claim_request_unique", unique: true, where: "(((event_type)::text = 'ticket_claimed'::text) AND (correlation_id IS NOT NULL))"
    t.index ["account_id", "unit_id", "actor_membership_id"], name: "jrc_sd_event_actor"
    t.index ["account_id", "unit_id", "ticket_id", "created_at", "id"], name: "jrc_sd_events_timeline"
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_r2_event_scope_ref", unique: true
    t.check_constraint "jsonb_typeof(data) = 'object'::text AND btrim(event_type::text) <> ''::text", name: "jrc_sd_event_payload"
  end

  create_table "jrc_service_desk_ticket_notes", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "author_membership_id", null: false
    t.text "body", null: false
    t.string "visibility", limit: 40, default: "internal", null: false
    t.string "idempotency_key", limit: 120, null: false
    t.string "request_fingerprint", limit: 64, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "audience_team_id"
    t.jsonb "notification_channels", default: [], null: false
    t.string "notification_state", default: "not_requested", null: false
    t.bigint "previous_note_id"
    t.text "publication_reason"
    t.jsonb "notification_conversations", default: {}, null: false
    t.jsonb "notification_context", default: {}, null: false
    t.index ["account_id", "unit_id", "author_membership_id"], name: "jrc_sd_note_author"
    t.index ["account_id", "unit_id", "ticket_id", "author_membership_id", "idempotency_key"], name: "jrc_sd_note_idempotency", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "created_at", "id"], name: "jrc_sd_notes_timeline"
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_note_scope_ref", unique: true
    t.check_constraint "(visibility::text = 'technical_team'::text) = (audience_team_id IS NOT NULL)", name: "jrc_sd_note_team_audience"
    t.check_constraint "(visibility::text = ANY (ARRAY['internal'::character varying::text, 'technical_team'::character varying::text, 'customer'::character varying::text, 'public_without_notification'::character varying::text])) AND btrim(body) <> ''::text", name: "jrc_sd_note_visibility"
    t.check_constraint "btrim(idempotency_key::text) <> ''::text AND request_fingerprint::text ~ '^[a-f0-9]{64}$'::text", name: "jrc_sd_note_fingerprint"
    t.check_constraint "previous_note_id IS NULL OR publication_reason IS NOT NULL AND btrim(publication_reason) <> ''::text AND previous_note_id <> id", name: "jrc_sd_note_publication_reason"
    t.check_constraint "visibility::text = 'customer'::text OR notification_channels = '[]'::jsonb", name: "jrc_sd_note_notifications"
  end

  create_table "jrc_service_desk_ticket_statuses", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.string "code", limit: 80, null: false
    t.string "name", limit: 255, null: false
    t.boolean "active", default: true, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "phase", limit: 24, null: false
    t.integer "position", default: 0, null: false
    t.boolean "initial", default: false, null: false
    t.index ["account_id", "unit_id", "active"], name: "jrc_sd_ticket_statuses_active"
    t.index ["account_id", "unit_id", "code"], name: "jrc_sd_ticket_statuses_code", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_statuses_scope_ref", unique: true
    t.index ["account_id", "unit_id"], name: "jrc_sd_status_initial", unique: true, where: "(initial AND active)"
    t.check_constraint "NOT initial OR phase::text = 'open'::text", name: "jrc_sd_status_initial_phase"
    t.check_constraint "\"position\" >= 0", name: "jrc_sd_status_position"
    t.check_constraint "btrim(code::text) <> ''::text AND btrim(name::text) <> ''::text", name: "jrc_sd_ticket_statuses_names"
    t.check_constraint "phase::text = ANY (ARRAY['open'::character varying::text, 'waiting'::character varying::text, 'resolved'::character varying::text, 'closed'::character varying::text, 'cancelled'::character varying::text])", name: "jrc_sd_status_phase"
  end

  create_table "jrc_service_desk_ticket_tasks", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "ticket_id", null: false
    t.bigint "created_by_membership_id", null: false
    t.bigint "assignee_membership_id"
    t.string "title", limit: 255, null: false
    t.text "description"
    t.datetime "due_at"
    t.string "priority", default: "normal", null: false
    t.string "status", default: "open", null: false
    t.string "visibility", limit: 40, default: "internal", null: false
    t.bigint "audience_team_id"
    t.jsonb "checklist", default: [], null: false
    t.datetime "completed_at"
    t.string "idempotency_key", limit: 120, null: false
    t.string "request_fingerprint", limit: 64, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "parent_task_id"
    t.jsonb "completion_policy", default: {}, null: false
    t.string "completion_policy_digest", limit: 64
    t.index ["account_id", "unit_id", "ticket_id", "created_by_membership_id", "idempotency_key"], name: "jrc_sd_task_request_unique", unique: true
    t.index ["account_id", "unit_id", "ticket_id", "id"], name: "ticket_tasks_scope_ref", unique: true
    t.check_constraint "(visibility::text = 'technical_team'::text) = (audience_team_id IS NOT NULL)", name: "jrc_sd_task_team_audience"
    t.check_constraint "(visibility::text = ANY (ARRAY['internal'::character varying::text, 'technical_team'::character varying::text, 'customer'::character varying::text, 'public_without_notification'::character varying::text])) AND btrim(title::text) <> ''::text", name: "jrc_sd_task_visibility"
    t.check_constraint "parent_task_id IS NULL OR parent_task_id <> id", name: "jrc_sd_r3_task_not_self"
  end

  create_table "jrc_service_desk_ticket_types", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.string "name", null: false
    t.string "code", limit: 80, null: false
    t.boolean "active", default: false, null: false
    t.jsonb "form_fields", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "unit_id", "code"], name: "jrc_sd_r3_type_code", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_r3_type_scope", unique: true
  end

  create_table "jrc_service_desk_tickets", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.string "title", limit: 255, null: false
    t.text "description"
    t.integer "requester_id", null: false
    t.bigint "status_id", null: false
    t.bigint "priority_id", null: false
    t.bigint "category_id"
    t.bigint "queue_id"
    t.bigint "team_id"
    t.bigint "assignee_membership_id"
    t.bigint "created_by_membership_id", null: false
    t.string "origin_channel", limit: 80, null: false
    t.datetime "opened_at", null: false
    t.string "idempotency_key", limit: 120, null: false
    t.string "request_fingerprint", limit: 64, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "service_id"
    t.bigint "lifecycle_policy_version_id"
    t.bigint "company_id"
    t.bigint "incident_id"
    t.jsonb "service_fields", default: {}, null: false
    t.bigint "ticket_type_id"
    t.bigint "subcategory_id"
    t.bigint "contract_id"
    t.jsonb "catalogue_snapshot", default: {}, null: false
    t.string "impact_code"
    t.string "urgency_code"
    t.bigint "establishment_company_id"
    t.index ["account_id", "company_id"], name: "jrc_master_jrc_service_desk_tickets_company_idx"
    t.index ["account_id", "establishment_company_id"], name: "jrc_sd_ticket_establishment"
    t.index ["account_id", "requester_id"], name: "jrc_sd_ticket_requester"
    t.index ["account_id", "unit_id", "assignee_membership_id", "created_at"], name: "jrc_sd_ticket_assignee_membership_id"
    t.index ["account_id", "unit_id", "category_id", "created_at"], name: "jrc_sd_ticket_category_id"
    t.index ["account_id", "unit_id", "created_at", "id"], name: "jrc_sd_ticket_recent"
    t.index ["account_id", "unit_id", "created_by_membership_id", "idempotency_key"], name: "jrc_sd_ticket_idempotency", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_tickets_scope_ref", unique: true
    t.index ["account_id", "unit_id", "lifecycle_policy_version_id"], name: "jrc_sd_ticket_lc_version"
    t.index ["account_id", "unit_id", "priority_id", "created_at"], name: "jrc_sd_ticket_priority_id"
    t.index ["account_id", "unit_id", "queue_id", "created_at"], name: "jrc_sd_ticket_queue_id"
    t.index ["account_id", "unit_id", "service_id"], name: "jrc_sd_ticket_service"
    t.index ["account_id", "unit_id", "status_id", "created_at"], name: "jrc_sd_ticket_status_id"
    t.index ["account_id", "unit_id", "team_id", "created_at"], name: "jrc_sd_ticket_team_id"
    t.check_constraint "btrim(title::text) <> ''::text AND btrim(origin_channel::text) <> ''::text AND btrim(idempotency_key::text) <> ''::text", name: "jrc_sd_ticket_required_text"
    t.check_constraint "impact_code IS NULL AND urgency_code IS NULL OR impact_code IS NOT NULL AND urgency_code IS NOT NULL AND impact_code::text ~ '^[a-zA-Z0-9][a-zA-Z0-9_.-]{0,63}$'::text AND urgency_code::text ~ '^[a-zA-Z0-9][a-zA-Z0-9_.-]{0,63}$'::text", name: "jrc_sd_explicit_impact_urgency"
    t.check_constraint "request_fingerprint::text ~ '^[a-f0-9]{64}$'::text", name: "jrc_sd_ticket_fingerprint"
  end

  create_table "jrc_service_desk_unit_memberships", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "unit_id", null: false
    t.bigint "account_user_id", null: false
    t.boolean "active", default: false, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "availability", default: "unavailable", null: false
    t.integer "capacity"
    t.jsonb "skills", default: [], null: false
    t.boolean "administrative_actor", default: false, null: false
    t.boolean "manual_assignment_enabled", default: true, null: false
    t.bigint "team_id"
    t.bigint "queue_id"
    t.boolean "restricted_supervision", default: false, null: false
    t.jsonb "supervision_grants", default: [], null: false
    t.index ["account_id", "account_user_id", "active", "unit_id"], name: "jrc_sd_membership_access"
    t.index ["account_id", "unit_id", "account_user_id", "administrative_actor"], name: "jrc_sd_membership_unique", unique: true
    t.index ["account_id", "unit_id", "id"], name: "jrc_sd_unit_memberships_scope_ref", unique: true
    t.check_constraint "NOT administrative_actor OR NOT active AND availability::text = 'unavailable'::text AND capacity IS NULL AND skills = '[]'::jsonb", name: "jrc_sd_membership_audit_only"
    t.check_constraint "capacity IS NULL OR capacity > 0", name: "jrc_sd_capacity_positive"
    t.check_constraint "jsonb_typeof(supervision_grants) = 'array'::text", name: "jrc_sd_membership_supervision_array"
  end

  create_table "jrc_service_desk_units", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "operator_company_id", null: false
    t.string "code", limit: 80, null: false
    t.string "name", limit: 255, null: false
    t.boolean "active", default: true, null: false
    t.integer "lock_version", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "id"], name: "jrc_sd_unit_ref", unique: true
    t.index ["account_id", "operator_company_id", "code"], name: "jrc_sd_unit_code", unique: true
    t.check_constraint "btrim(code::text) <> ''::text AND btrim(name::text) <> ''::text", name: "jrc_sd_units_names"
  end

  create_table "labels", force: :cascade do |t|
    t.string "title"
    t.text "description"
    t.string "color", default: "#1f93ff", null: false
    t.boolean "show_on_sidebar"
    t.bigint "account_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_labels_on_account_id"
    t.index ["title", "account_id"], name: "index_labels_on_title_and_account_id", unique: true
  end

  create_table "leaves", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.date "start_date", null: false
    t.date "end_date", null: false
    t.integer "leave_type", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.text "reason"
    t.bigint "approved_by_id"
    t.datetime "approved_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "status"], name: "index_leaves_on_account_id_and_status"
    t.index ["account_id"], name: "index_leaves_on_account_id"
    t.index ["approved_by_id"], name: "index_leaves_on_approved_by_id"
    t.index ["user_id"], name: "index_leaves_on_user_id"
  end

  create_table "macros", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "name", null: false
    t.integer "visibility", default: 0
    t.bigint "created_by_id"
    t.bigint "updated_by_id"
    t.jsonb "actions", default: {}, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_macros_on_account_id"
  end

  create_table "mentions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "account_id", null: false
    t.datetime "mentioned_at", precision: nil, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_mentions_on_account_id"
    t.index ["conversation_id"], name: "index_mentions_on_conversation_id"
    t.index ["user_id", "conversation_id"], name: "index_mentions_on_user_id_and_conversation_id", unique: true
    t.index ["user_id"], name: "index_mentions_on_user_id"
  end

  create_table "messages", id: :serial, force: :cascade do |t|
    t.text "content"
    t.integer "account_id", null: false
    t.integer "inbox_id", null: false
    t.integer "conversation_id", null: false
    t.integer "message_type", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "private", default: false, null: false
    t.integer "status", default: 0
    t.text "source_id"
    t.integer "content_type", default: 0, null: false
    t.json "content_attributes", default: {}
    t.string "sender_type"
    t.bigint "sender_id"
    t.jsonb "external_source_ids", default: {}
    t.jsonb "additional_attributes", default: {}
    t.text "processed_message_content"
    t.jsonb "sentiment", default: {}
    t.index "((additional_attributes -> 'campaign_id'::text))", name: "index_messages_on_additional_attributes_campaign_id", using: :gin
    t.index ["account_id", "content_type", "created_at"], name: "idx_messages_account_content_created"
    t.index ["account_id", "conversation_id", "id"], name: "jrc_sd_v2_message_ref", unique: true
    t.index ["account_id", "created_at", "message_type"], name: "index_messages_on_account_created_type"
    t.index ["account_id", "inbox_id"], name: "index_messages_on_account_id_and_inbox_id"
    t.index ["account_id"], name: "index_messages_on_account_id"
    t.index ["content"], name: "index_messages_on_content", opclass: :gin_trgm_ops, using: :gin
    t.index ["conversation_id", "account_id", "message_type", "created_at"], name: "index_messages_on_conversation_account_type_created"
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
    t.index ["created_at"], name: "index_messages_on_created_at"
    t.index ["inbox_id"], name: "index_messages_on_inbox_id"
    t.index ["sender_type", "sender_id", "created_at"], name: "index_messages_on_sender_and_created"
    t.index ["sender_type", "sender_id"], name: "index_messages_on_sender_type_and_sender_id"
    t.index ["source_id"], name: "index_messages_on_source_id"
  end

  create_table "notes", force: :cascade do |t|
    t.text "content", null: false
    t.bigint "account_id", null: false
    t.bigint "contact_id", null: false
    t.bigint "user_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["account_id"], name: "index_notes_on_account_id"
    t.index ["contact_id"], name: "index_notes_on_contact_id"
    t.index ["user_id"], name: "index_notes_on_user_id"
  end

  create_table "notification_settings", force: :cascade do |t|
    t.integer "account_id"
    t.integer "user_id"
    t.integer "email_flags", default: 0, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "push_flags", default: 0, null: false
    t.index ["account_id", "user_id"], name: "by_account_user", unique: true
  end

  create_table "notification_subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.integer "subscription_type", null: false
    t.jsonb "subscription_attributes", default: {}, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "identifier"
    t.index ["identifier"], name: "index_notification_subscriptions_on_identifier", unique: true
    t.index ["user_id"], name: "index_notification_subscriptions_on_user_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.integer "notification_type", null: false
    t.string "primary_actor_type", null: false
    t.bigint "primary_actor_id", null: false
    t.string "secondary_actor_type"
    t.bigint "secondary_actor_id"
    t.datetime "read_at", precision: nil
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.datetime "snoozed_until"
    t.datetime "last_activity_at", default: -> { "CURRENT_TIMESTAMP" }
    t.jsonb "meta", default: {}
    t.index ["account_id"], name: "index_notifications_on_account_id"
    t.index ["last_activity_at"], name: "index_notifications_on_last_activity_at"
    t.index ["primary_actor_type", "primary_actor_id"], name: "uniq_primary_actor_per_account_notifications"
    t.index ["secondary_actor_type", "secondary_actor_id"], name: "uniq_secondary_actor_per_account_notifications"
    t.index ["user_id", "account_id", "snoozed_until", "read_at"], name: "idx_notifications_performance"
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "platform_app_permissibles", force: :cascade do |t|
    t.bigint "platform_app_id", null: false
    t.string "permissible_type", null: false
    t.bigint "permissible_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["permissible_type", "permissible_id"], name: "index_platform_app_permissibles_on_permissibles"
    t.index ["platform_app_id", "permissible_id", "permissible_type"], name: "unique_permissibles_index", unique: true
    t.index ["platform_app_id"], name: "index_platform_app_permissibles_on_platform_app_id"
  end

  create_table "platform_apps", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "platform_banners", force: :cascade do |t|
    t.text "banner_message", null: false
    t.integer "banner_type", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "portals", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.string "custom_domain"
    t.string "color"
    t.string "homepage_link"
    t.string "page_title"
    t.text "header_text"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.jsonb "config", default: {"allowed_locales" => ["en"]}
    t.boolean "archived", default: false
    t.bigint "channel_web_widget_id"
    t.jsonb "ssl_settings", default: {}, null: false
    t.index ["channel_web_widget_id"], name: "index_portals_on_channel_web_widget_id"
    t.index ["custom_domain"], name: "index_portals_on_custom_domain", unique: true
    t.index ["slug"], name: "index_portals_on_slug", unique: true
  end

  create_table "portals_members", id: false, force: :cascade do |t|
    t.bigint "portal_id", null: false
    t.bigint "user_id", null: false
    t.index ["portal_id", "user_id"], name: "index_portals_members_on_portal_id_and_user_id", unique: true
    t.index ["portal_id"], name: "index_portals_members_on_portal_id"
    t.index ["user_id"], name: "index_portals_members_on_user_id"
  end

  create_table "related_categories", force: :cascade do |t|
    t.bigint "category_id"
    t.bigint "related_category_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["category_id", "related_category_id"], name: "index_related_categories_on_category_id_and_related_category_id", unique: true
    t.index ["related_category_id", "category_id"], name: "index_related_categories_on_related_category_id_and_category_id", unique: true
  end

  create_table "reporting_events", force: :cascade do |t|
    t.string "name"
    t.float "value"
    t.integer "account_id"
    t.integer "inbox_id"
    t.integer "user_id"
    t.integer "conversation_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.float "value_in_business_hours"
    t.datetime "event_start_time", precision: nil
    t.datetime "event_end_time", precision: nil
    t.index ["account_id", "name", "created_at"], name: "reporting_events__account_id__name__created_at"
    t.index ["account_id", "name", "inbox_id", "created_at"], name: "index_reporting_events_for_response_distribution"
    t.index ["account_id"], name: "index_reporting_events_on_account_id"
    t.index ["conversation_id"], name: "index_reporting_events_on_conversation_id"
    t.index ["created_at"], name: "index_reporting_events_on_created_at"
    t.index ["inbox_id"], name: "index_reporting_events_on_inbox_id"
    t.index ["name"], name: "index_reporting_events_on_name"
    t.index ["user_id"], name: "index_reporting_events_on_user_id"
  end

  create_table "reporting_events_rollups", force: :cascade do |t|
    t.integer "account_id", null: false
    t.date "date", null: false
    t.string "dimension_type", null: false
    t.bigint "dimension_id", null: false
    t.string "metric", null: false
    t.bigint "count", default: 0, null: false
    t.float "sum_value", default: 0.0, null: false
    t.float "sum_value_business_hours", default: 0.0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "date", "dimension_type", "dimension_id", "metric"], name: "index_rollup_unique_key", unique: true
    t.index ["account_id", "dimension_type", "date"], name: "index_rollup_summary"
    t.index ["account_id", "metric", "date"], name: "index_rollup_timeseries"
  end

  create_table "sales_activities", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "sales_opportunity_id", null: false
    t.integer "contact_id", null: false
    t.integer "owner_id", null: false
    t.string "activity_type", null: false
    t.string "title", null: false
    t.datetime "scheduled_at", null: false
    t.string "status", default: "scheduled", null: false
    t.text "notes"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "owner_id"], name: "index_sales_activities_on_account_id_and_owner_id"
    t.index ["account_id", "scheduled_at"], name: "index_sales_activities_on_account_id_and_scheduled_at"
    t.index ["account_id", "status"], name: "index_sales_activities_on_account_id_and_status"
    t.index ["account_id"], name: "index_sales_activities_on_account_id"
    t.index ["contact_id"], name: "index_sales_activities_on_contact_id"
    t.index ["owner_id"], name: "index_sales_activities_on_owner_id"
    t.index ["sales_opportunity_id"], name: "index_sales_activities_on_sales_opportunity_id"
  end

  create_table "sales_loss_reasons", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "name"], name: "index_sales_loss_reasons_on_account_id_and_name", unique: true
    t.index ["account_id"], name: "index_sales_loss_reasons_on_account_id"
  end

  create_table "sales_opportunities", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "sales_pipeline_id", null: false
    t.bigint "sales_stage_id", null: false
    t.integer "contact_id", null: false
    t.integer "conversation_id"
    t.integer "inbox_id"
    t.bigint "team_id"
    t.integer "owner_id", null: false
    t.bigint "loss_reason_id"
    t.string "title", null: false
    t.string "product_name"
    t.decimal "value", precision: 15, scale: 2
    t.string "temperature", default: "warm", null: false
    t.string "source_channel"
    t.string "status", default: "open", null: false
    t.text "notes"
    t.text "loss_notes"
    t.datetime "won_at"
    t.datetime "lost_at"
    t.datetime "archived_at"
    t.string "idempotency_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "contact_id"], name: "index_sales_opportunities_on_account_id_and_contact_id"
    t.index ["account_id", "conversation_id"], name: "index_sales_opportunities_on_account_id_and_conversation_id"
    t.index ["account_id", "idempotency_key"], name: "index_sales_opportunities_on_account_id_and_idempotency_key", unique: true, where: "(idempotency_key IS NOT NULL)"
    t.index ["account_id", "owner_id"], name: "index_sales_opportunities_on_account_id_and_owner_id"
    t.index ["account_id", "sales_stage_id"], name: "index_sales_opportunities_on_account_id_and_sales_stage_id"
    t.index ["account_id", "status"], name: "index_sales_opportunities_on_account_id_and_status"
    t.index ["account_id"], name: "index_sales_opportunities_on_account_id"
    t.index ["contact_id"], name: "index_sales_opportunities_on_contact_id"
    t.index ["conversation_id"], name: "index_sales_opportunities_on_conversation_id"
    t.index ["inbox_id"], name: "index_sales_opportunities_on_inbox_id"
    t.index ["loss_reason_id"], name: "index_sales_opportunities_on_loss_reason_id"
    t.index ["owner_id"], name: "index_sales_opportunities_on_owner_id"
    t.index ["sales_pipeline_id"], name: "index_sales_opportunities_on_sales_pipeline_id"
    t.index ["sales_stage_id"], name: "index_sales_opportunities_on_sales_stage_id"
    t.index ["team_id"], name: "index_sales_opportunities_on_team_id"
  end

  create_table "sales_pipelines", force: :cascade do |t|
    t.integer "account_id", null: false
    t.string "name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "name"], name: "index_sales_pipelines_on_account_id_and_name", unique: true
    t.index ["account_id"], name: "index_sales_pipelines_on_account_id"
  end

  create_table "sales_stage_histories", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "sales_opportunity_id", null: false
    t.bigint "from_stage_id"
    t.bigint "to_stage_id", null: false
    t.integer "user_id", null: false
    t.datetime "changed_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "sales_opportunity_id"], name: "index_sales_stage_histories_on_account_and_opportunity"
    t.index ["account_id"], name: "index_sales_stage_histories_on_account_id"
    t.index ["from_stage_id"], name: "index_sales_stage_histories_on_from_stage_id"
    t.index ["sales_opportunity_id"], name: "index_sales_stage_histories_on_sales_opportunity_id"
    t.index ["to_stage_id"], name: "index_sales_stage_histories_on_to_stage_id"
    t.index ["user_id"], name: "index_sales_stage_histories_on_user_id"
  end

  create_table "sales_stages", force: :cascade do |t|
    t.integer "account_id", null: false
    t.bigint "sales_pipeline_id", null: false
    t.string "name", null: false
    t.integer "position", null: false
    t.string "color", null: false
    t.string "stage_type", default: "open", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_sales_stages_on_account_id"
    t.index ["sales_pipeline_id", "name"], name: "index_sales_stages_on_sales_pipeline_id_and_name", unique: true
    t.index ["sales_pipeline_id", "position"], name: "index_sales_stages_on_sales_pipeline_id_and_position", unique: true
    t.index ["sales_pipeline_id"], name: "index_sales_stages_on_sales_pipeline_id"
  end

  create_table "sip_credentials", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.string "wss_server", null: false
    t.string "sip_domain", null: false
    t.string "extension", null: false
    t.string "username", null: false
    t.text "password", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "call_history_extension"
    t.index ["account_id", "user_id"], name: "index_sip_credentials_on_account_id_and_user_id", unique: true
    t.index ["account_id"], name: "index_sip_credentials_on_account_id"
    t.index ["user_id"], name: "index_sip_credentials_on_user_id"
  end

  create_table "sla_events", force: :cascade do |t|
    t.bigint "applied_sla_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "account_id", null: false
    t.bigint "sla_policy_id", null: false
    t.bigint "inbox_id", null: false
    t.integer "event_type"
    t.jsonb "meta", default: {}
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_sla_events_on_account_id"
    t.index ["applied_sla_id"], name: "index_sla_events_on_applied_sla_id"
    t.index ["conversation_id"], name: "index_sla_events_on_conversation_id"
    t.index ["inbox_id"], name: "index_sla_events_on_inbox_id"
    t.index ["sla_policy_id"], name: "index_sla_events_on_sla_policy_id"
  end

  create_table "sla_policies", force: :cascade do |t|
    t.string "name", null: false
    t.float "first_response_time_threshold"
    t.float "next_response_time_threshold"
    t.boolean "only_during_business_hours", default: false
    t.bigint "account_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "description"
    t.float "resolution_time_threshold"
    t.index ["account_id"], name: "index_sla_policies_on_account_id"
  end

  create_table "taggings", id: :serial, force: :cascade do |t|
    t.integer "tag_id"
    t.string "taggable_type"
    t.integer "taggable_id"
    t.string "tagger_type"
    t.integer "tagger_id"
    t.string "context", limit: 128
    t.datetime "created_at", precision: nil
    t.index ["context"], name: "index_taggings_on_context"
    t.index ["tag_id", "taggable_id", "taggable_type", "context", "tagger_id", "tagger_type"], name: "taggings_idx", unique: true
    t.index ["tag_id"], name: "index_taggings_on_tag_id"
    t.index ["taggable_id", "taggable_type", "context"], name: "index_taggings_on_taggable_id_and_taggable_type_and_context"
    t.index ["taggable_id", "taggable_type", "tagger_id", "context"], name: "taggings_idy"
    t.index ["taggable_id"], name: "index_taggings_on_taggable_id"
    t.index ["taggable_type"], name: "index_taggings_on_taggable_type"
    t.index ["tagger_id", "tagger_type"], name: "index_taggings_on_tagger_id_and_tagger_type"
    t.index ["tagger_id"], name: "index_taggings_on_tagger_id"
  end

  create_table "tags", id: :serial, force: :cascade do |t|
    t.string "name"
    t.integer "taggings_count", default: 0
    t.index "lower((name)::text) gin_trgm_ops", name: "tags_name_trgm_idx", using: :gin
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "team_members", force: :cascade do |t|
    t.bigint "team_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["team_id", "user_id"], name: "index_team_members_on_team_id_and_user_id", unique: true
    t.index ["team_id"], name: "index_team_members_on_team_id"
    t.index ["user_id"], name: "index_team_members_on_user_id"
  end

  create_table "teams", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.boolean "allow_auto_assign", default: true
    t.bigint "account_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "icon", default: ""
    t.string "icon_color", default: ""
    t.index ["account_id", "id"], name: "jrc_sd_ref_teams", unique: true
    t.index ["account_id"], name: "index_teams_on_account_id"
    t.index ["id", "account_id"], name: "cc_access_team_account_key", unique: true
    t.index ["name", "account_id"], name: "index_teams_on_name_and_account_id", unique: true
  end

  create_table "telephony_call_records", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "provider", null: false
    t.string "external_tenant", null: false
    t.string "external_unique_id", null: false
    t.string "extension", null: false
    t.string "caller"
    t.string "callee"
    t.string "direction"
    t.string "status"
    t.datetime "started_at"
    t.integer "duration_seconds"
    t.integer "answered_seconds"
    t.boolean "has_recording", default: false, null: false
    t.string "recording_reference"
    t.datetime "synced_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id", "provider", "external_tenant", "extension", "started_at"], name: "idx_telephony_cdr_extension_history"
    t.index ["account_id", "provider", "external_tenant", "external_unique_id"], name: "idx_telephony_cdr_external_identity", unique: true
    t.index ["account_id"], name: "index_telephony_call_records_on_account_id"
  end

  create_table "telephony_integrations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.string "provider", default: "hodupbx", null: false
    t.boolean "history_enabled", default: false, null: false
    t.string "cdr_base_url", default: "https://portal-cloud.jrcpabx.com.br", null: false
    t.string "cdr_api_version", default: "v1.4", null: false
    t.text "cdr_token"
    t.string "tenant_type", default: "TENANT", null: false
    t.integer "default_period_days", default: 7, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "pabx_settings", default: {}, null: false
    t.jsonb "pabx_sync_state", default: {}, null: false
    t.text "pabx_username"
    t.text "pabx_password"
    t.index ["account_id"], name: "index_telephony_integrations_on_account_id", unique: true
  end

  create_table "user_sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "client_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.string "browser_name"
    t.string "browser_version"
    t.string "device_name"
    t.string "platform_name"
    t.string "platform_version"
    t.string "city"
    t.string "country"
    t.string "country_code"
    t.datetime "last_activity_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "client_id"], name: "index_user_sessions_on_user_id_and_client_id", unique: true
    t.index ["user_id"], name: "index_user_sessions_on_user_id"
  end

  create_table "users", id: :serial, force: :cascade do |t|
    t.string "provider", default: "email", null: false
    t.string "uid", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at", precision: nil
    t.datetime "remember_created_at", precision: nil
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at", precision: nil
    t.datetime "last_sign_in_at", precision: nil
    t.string "current_sign_in_ip"
    t.string "last_sign_in_ip"
    t.string "confirmation_token"
    t.datetime "confirmed_at", precision: nil
    t.datetime "confirmation_sent_at", precision: nil
    t.string "unconfirmed_email"
    t.string "name", null: false
    t.string "display_name"
    t.string "email"
    t.json "tokens"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "pubsub_token"
    t.integer "availability", default: 0
    t.jsonb "ui_settings", default: {}
    t.jsonb "custom_attributes", default: {}
    t.string "type"
    t.text "message_signature"
    t.string "otp_secret"
    t.integer "consumed_timestep"
    t.boolean "otp_required_for_login", default: false, null: false
    t.text "otp_backup_codes"
    t.index ["email"], name: "index_users_on_email"
    t.index ["otp_required_for_login"], name: "index_users_on_otp_required_for_login"
    t.index ["otp_secret"], name: "index_users_on_otp_secret", unique: true
    t.index ["pubsub_token"], name: "index_users_on_pubsub_token", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["uid", "provider"], name: "index_users_on_uid_and_provider", unique: true
  end

  create_table "video_conference_settings", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.bigint "user_id", null: false
    t.text "moderator_url"
    t.text "spectator_url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "moderator_password"
    t.text "spectator_password"
    t.index ["account_id", "user_id"], name: "index_video_conference_settings_on_account_id_and_user_id", unique: true
    t.index ["account_id"], name: "index_video_conference_settings_on_account_id"
    t.index ["user_id"], name: "index_video_conference_settings_on_user_id"
  end

  create_table "webhooks", force: :cascade do |t|
    t.integer "account_id"
    t.integer "inbox_id"
    t.text "url"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "webhook_type", default: 0
    t.jsonb "subscriptions", default: ["conversation_status_changed", "conversation_updated", "conversation_created", "contact_created", "contact_updated", "message_created", "message_updated", "webwidget_triggered"]
    t.string "name"
    t.string "secret"
    t.index ["account_id", "url"], name: "index_webhooks_on_account_id_and_url", unique: true
  end

  create_table "whatsapp_calling_configurations", force: :cascade do |t|
    t.bigint "account_id", null: false
    t.boolean "enabled", default: false, null: false
    t.string "waba_id"
    t.string "phone_number_id"
    t.text "access_token"
    t.string "configuration_status", default: "not_configured", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_whatsapp_calling_configurations_on_account_id", unique: true
  end

  create_table "whatsapp_retry_attempts", force: :cascade do |t|
    t.integer "account_id", null: false
    t.integer "inbox_id", null: false
    t.integer "original_message_id", null: false
    t.integer "message_id", null: false
    t.integer "actor_id"
    t.string "state", default: "queued", null: false
    t.datetime "next_attempt_at"
    t.integer "validation_failures", default: 0, null: false
    t.string "prior_error_code", null: false
    t.string "policy_version", null: false
    t.string "payload_fingerprint", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["account_id"], name: "index_whatsapp_retry_attempts_on_account_id"
    t.index ["actor_id"], name: "index_whatsapp_retry_attempts_on_actor_id"
    t.index ["inbox_id"], name: "index_whatsapp_retry_attempts_on_inbox_id"
    t.index ["message_id"], name: "index_whatsapp_retry_attempts_on_message_id", unique: true
    t.index ["original_message_id"], name: "index_whatsapp_retry_attempts_on_original_message_id", unique: true
    t.index ["state", "next_attempt_at"], name: "index_whatsapp_retry_attempts_on_state_and_next_attempt_at"
    t.index ["state", "updated_at"], name: "index_whatsapp_retry_attempts_on_state_and_updated_at"
    t.check_constraint "state::text = ANY (ARRAY['queued'::character varying::text, 'submitting'::character varying::text, 'accepted'::character varying::text, 'delivered'::character varying::text, 'read'::character varying::text, 'failed'::character varying::text, 'unknown'::character varying::text, 'cancelled'::character varying::text])", name: "whatsapp_retry_state"
  end

  create_table "whatsapp_retry_receipts", force: :cascade do |t|
    t.integer "inbox_id", null: false
    t.bigint "whatsapp_retry_attempt_id"
    t.string "source_id", null: false
    t.string "status", null: false
    t.string "error_code"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["inbox_id", "source_id", "status"], name: "whatsapp_retry_receipt_identity", unique: true
    t.index ["inbox_id"], name: "index_whatsapp_retry_receipts_on_inbox_id"
    t.index ["whatsapp_retry_attempt_id"], name: "index_whatsapp_retry_receipts_on_whatsapp_retry_attempt_id"
  end

  create_table "working_hours", force: :cascade do |t|
    t.bigint "inbox_id"
    t.bigint "account_id"
    t.integer "day_of_week", null: false
    t.boolean "closed_all_day", default: false
    t.integer "open_hour"
    t.integer "open_minutes"
    t.integer "close_hour"
    t.integer "close_minutes"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "open_all_day", default: false
    t.index ["account_id"], name: "index_working_hours_on_account_id"
    t.index ["inbox_id"], name: "index_working_hours_on_inbox_id"
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "companies", "companies", column: ["account_id", "parent_company_id"], primary_key: ["account_id", "id"], name: "jrc_master_company_parent_fk"
  add_foreign_key "companies", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "companies", "users", column: "updated_by_id", on_delete: :nullify
  add_foreign_key "company_addresses", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_master_company_addresses_company_fk"
  add_foreign_key "contact_points", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_master_contact_point_contact_fk"
  add_foreign_key "contacts", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_master_contacts_company_fk"
  add_foreign_key "inboxes", "portals"
  add_foreign_key "jrc_ai_providers", "accounts"
  add_foreign_key "jrc_ai_providers", "users", column: "created_by_id"
  add_foreign_key "jrc_ai_usage_events", "accounts"
  add_foreign_key "jrc_ai_usage_events", "jrc_ai_providers", column: "provider_id"
  add_foreign_key "jrc_ai_usage_events", "users"
  add_foreign_key "jrc_approvals_audit_events", "account_users", column: ["account_id", "actor_id"], primary_key: ["account_id", "id"], name: "jrc_ap_audit_events_actor_id_fk"
  add_foreign_key "jrc_approvals_audit_events", "accounts"
  add_foreign_key "jrc_approvals_audit_events", "jrc_approvals_decisions", column: ["account_id", "decision_id"], primary_key: ["account_id", "id"], name: "jrc_ap_audit_events_decision_id_fk"
  add_foreign_key "jrc_approvals_audit_events", "jrc_approvals_policies", column: ["account_id", "policy_id"], primary_key: ["account_id", "id"], name: "jrc_ap_audit_events_policy_id_fk"
  add_foreign_key "jrc_approvals_audit_events", "jrc_approvals_policy_versions", column: ["account_id", "policy_version_id"], primary_key: ["account_id", "id"], name: "jrc_ap_audit_events_policy_version_id_fk"
  add_foreign_key "jrc_approvals_audit_events", "jrc_approvals_requests", column: ["account_id", "request_id"], primary_key: ["account_id", "id"], name: "jrc_ap_audit_events_request_id_fk"
  add_foreign_key "jrc_approvals_decisions", "account_users", column: ["account_id", "actor_id"], primary_key: ["account_id", "id"], name: "jrc_ap_decisions_actor_id_fk"
  add_foreign_key "jrc_approvals_decisions", "account_users", column: ["account_id", "principal_id"], primary_key: ["account_id", "id"], name: "jrc_ap_decisions_principal_id_fk"
  add_foreign_key "jrc_approvals_decisions", "accounts"
  add_foreign_key "jrc_approvals_decisions", "jrc_approvals_delegations", column: ["account_id", "delegation_id"], primary_key: ["account_id", "id"], name: "jrc_ap_decisions_delegation_id_fk"
  add_foreign_key "jrc_approvals_decisions", "jrc_approvals_requests", column: ["account_id", "request_id"], primary_key: ["account_id", "id"], name: "jrc_ap_decisions_request_id_fk"
  add_foreign_key "jrc_approvals_delegations", "account_users", column: ["account_id", "delegate_id"], primary_key: ["account_id", "id"], name: "jrc_ap_delegations_delegate_id_fk"
  add_foreign_key "jrc_approvals_delegations", "account_users", column: ["account_id", "grantor_id"], primary_key: ["account_id", "id"], name: "jrc_ap_delegations_grantor_id_fk"
  add_foreign_key "jrc_approvals_delegations", "account_users", column: ["account_id", "principal_id"], primary_key: ["account_id", "id"], name: "jrc_ap_delegations_principal_id_fk"
  add_foreign_key "jrc_approvals_delegations", "accounts"
  add_foreign_key "jrc_approvals_delegations", "jrc_approvals_policy_versions", column: ["account_id", "policy_version_id"], primary_key: ["account_id", "id"], name: "jrc_ap_delegations_policy_version_id_fk"
  add_foreign_key "jrc_approvals_notification_outboxes", "accounts"
  add_foreign_key "jrc_approvals_notification_outboxes", "jrc_approvals_audit_events", column: ["account_id", "source_event_id"], primary_key: ["account_id", "id"], name: "jrc_ap_notice_source_fk"
  add_foreign_key "jrc_approvals_policies", "account_users", column: ["account_id", "author_id"], primary_key: ["account_id", "id"], name: "jrc_ap_policies_author_id_fk"
  add_foreign_key "jrc_approvals_policies", "accounts"
  add_foreign_key "jrc_approvals_policies", "companies", column: ["account_id", "issuer_company_id"], primary_key: ["account_id", "id"], name: "jrc_ap_policies_company_fk"
  add_foreign_key "jrc_approvals_policies", "jrc_approvals_policy_versions", column: ["account_id", "id", "current_version_id"], primary_key: ["account_id", "policy_id", "id"], name: "jrc_ap_policy_version_parent_fk"
  add_foreign_key "jrc_approvals_policies", "jrc_crm_business_units", column: ["account_id", "issuer_company_id", "business_unit_id"], primary_key: ["account_id", "company_id", "id"], name: "jrc_ap_policies_unit_fk"
  add_foreign_key "jrc_approvals_policy_versions", "account_users", column: ["account_id", "publisher_id"], primary_key: ["account_id", "id"], name: "jrc_ap_policy_versions_publisher_id_fk"
  add_foreign_key "jrc_approvals_policy_versions", "accounts"
  add_foreign_key "jrc_approvals_policy_versions", "jrc_approvals_policies", column: ["account_id", "policy_id"], primary_key: ["account_id", "id"], name: "jrc_ap_policy_versions_policy_id_fk"
  add_foreign_key "jrc_approvals_requests", "account_users", column: ["account_id", "requester_id"], primary_key: ["account_id", "id"], name: "jrc_ap_requests_requester_id_fk"
  add_foreign_key "jrc_approvals_requests", "accounts"
  add_foreign_key "jrc_approvals_requests", "companies", column: ["account_id", "issuer_company_id"], primary_key: ["account_id", "id"], name: "jrc_ap_requests_company_fk"
  add_foreign_key "jrc_approvals_requests", "jrc_approvals_policy_versions", column: ["account_id", "policy_version_id"], primary_key: ["account_id", "id"], name: "jrc_ap_requests_policy_version_id_fk"
  add_foreign_key "jrc_approvals_requests", "jrc_crm_business_units", column: ["account_id", "issuer_company_id", "business_unit_id"], primary_key: ["account_id", "company_id", "id"], name: "jrc_ap_requests_unit_fk"
  add_foreign_key "jrc_backoffice_authority_proposals", "accounts"
  add_foreign_key "jrc_backoffice_authority_proposals", "jrc_backoffice_contract_versions", column: "contract_version_id"
  add_foreign_key "jrc_backoffice_authority_proposals", "jrc_backoffice_contract_versions", column: ["account_id", "contract_id", "backoffice_request_id", "signer_roster_id", "contract_version_id"], primary_key: ["account_id", "contract_id", "backoffice_request_id", "signer_roster_id", "id"], name: "bo_authority_exact_version_origin"
  add_foreign_key "jrc_backoffice_authority_proposals", "jrc_backoffice_signer_rosters", column: "signer_roster_id"
  add_foreign_key "jrc_backoffice_authority_proposals", "jrc_crm_backoffice_requests", column: "backoffice_request_id"
  add_foreign_key "jrc_backoffice_authority_proposals", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_backoffice_authority_proposals", "users", column: "created_by_id"
  add_foreign_key "jrc_backoffice_completion_dossiers", "accounts"
  add_foreign_key "jrc_backoffice_completion_dossiers", "active_storage_blobs", column: "archive_blob_id"
  add_foreign_key "jrc_backoffice_completion_dossiers", "jrc_crm_backoffice_requests", column: "backoffice_request_id"
  add_foreign_key "jrc_backoffice_completion_dossiers", "users", column: "sealed_by_id"
  add_foreign_key "jrc_backoffice_contract_versions", "accounts"
  add_foreign_key "jrc_backoffice_contract_versions", "active_storage_blobs", column: "pdf_blob_id"
  add_foreign_key "jrc_backoffice_contract_versions", "jrc_backoffice_signer_rosters", column: "signer_roster_id"
  add_foreign_key "jrc_backoffice_contract_versions", "jrc_backoffice_signer_rosters", column: ["account_id", "contract_id", "backoffice_request_id", "signer_roster_id"], primary_key: ["account_id", "contract_id", "backoffice_request_id", "id"], name: "bo_version_signer_roster_origin"
  add_foreign_key "jrc_backoffice_contract_versions", "jrc_crm_backoffice_requests", column: "backoffice_request_id"
  add_foreign_key "jrc_backoffice_contract_versions", "jrc_crm_backoffice_requests", column: ["account_id", "backoffice_request_id"], primary_key: ["account_id", "id"], name: "bo_version_backoffice_request_tenant"
  add_foreign_key "jrc_backoffice_contract_versions", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_backoffice_contract_versions", "jrc_crm_contracts", column: ["account_id", "contract_id"], primary_key: ["account_id", "id"], name: "bo_version_contract_tenant"
  add_foreign_key "jrc_backoffice_contract_versions", "users", column: "created_by_id"
  add_foreign_key "jrc_backoffice_document_analyses", "jrc_backoffice_document_versions", column: "document_version_id"
  add_foreign_key "jrc_backoffice_document_decisions", "jrc_backoffice_document_versions", column: "document_version_id"
  add_foreign_key "jrc_backoffice_document_decisions", "users", column: "actor_id"
  add_foreign_key "jrc_backoffice_document_scans", "accounts"
  add_foreign_key "jrc_backoffice_document_scans", "active_storage_blobs", column: "source_blob_id"
  add_foreign_key "jrc_backoffice_document_scans", "jrc_backoffice_document_versions", column: "document_version_id"
  add_foreign_key "jrc_backoffice_document_scans", "jrc_backoffice_document_versions", column: ["account_id", "document_version_id"], primary_key: ["account_id", "id"], name: "bo_document_scan_tenant"
  add_foreign_key "jrc_backoffice_document_versions", "accounts"
  add_foreign_key "jrc_backoffice_document_versions", "jrc_crm_backoffice_requests", column: "backoffice_request_id"
  add_foreign_key "jrc_backoffice_document_versions", "jrc_crm_backoffice_requests", column: ["account_id", "backoffice_request_id"], primary_key: ["account_id", "id"], name: "bo_document_request_tenant"
  add_foreign_key "jrc_backoffice_document_versions", "users", column: "uploaded_by_id"
  add_foreign_key "jrc_backoffice_requirement_plans", "accounts"
  add_foreign_key "jrc_backoffice_requirement_plans", "jrc_crm_backoffice_requests", column: "backoffice_request_id"
  add_foreign_key "jrc_backoffice_requirement_plans", "users", column: "created_by_id"
  add_foreign_key "jrc_backoffice_requirement_responses", "accounts"
  add_foreign_key "jrc_backoffice_requirement_responses", "jrc_backoffice_requirement_plans", column: "requirement_plan_id"
  add_foreign_key "jrc_backoffice_requirement_responses", "users", column: "actor_id"
  add_foreign_key "jrc_backoffice_requirement_rules", "accounts"
  add_foreign_key "jrc_backoffice_requirement_rules", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_backoffice_requirement_rules", "jrc_crm_products", column: "product_id"
  add_foreign_key "jrc_backoffice_requirement_rules", "users", column: "created_by_id"
  add_foreign_key "jrc_backoffice_signature_acceptances", "accounts"
  add_foreign_key "jrc_backoffice_signature_acceptances", "active_storage_blobs", column: "signed_blob_id"
  add_foreign_key "jrc_backoffice_signature_acceptances", "jrc_backoffice_signature_artifact_bundles", column: "bundle_id"
  add_foreign_key "jrc_backoffice_signature_acceptances", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_backoffice_signature_acceptances", "users", column: "accepted_by_id"
  add_foreign_key "jrc_backoffice_signature_artifact_bundles", "accounts"
  add_foreign_key "jrc_backoffice_signature_artifact_bundles", "jrc_backoffice_contract_versions", column: "contract_version_id"
  add_foreign_key "jrc_backoffice_signature_artifact_bundles", "jrc_backoffice_document_versions", column: "certificate_document_id"
  add_foreign_key "jrc_backoffice_signature_artifact_bundles", "jrc_backoffice_document_versions", column: "signed_document_id"
  add_foreign_key "jrc_backoffice_signature_artifact_bundles", "jrc_backoffice_signature_deliveries", column: "delivery_id"
  add_foreign_key "jrc_backoffice_signature_artifact_bundles", "users", column: "captured_by_id"
  add_foreign_key "jrc_backoffice_signature_connections", "accounts"
  add_foreign_key "jrc_backoffice_signature_connections", "jrc_backoffice_signature_integrations", column: "integration_id"
  add_foreign_key "jrc_backoffice_signature_connections", "jrc_backoffice_signature_integrations", column: ["account_id", "integration_id"], primary_key: ["account_id", "id"], name: "bo_signature_connection_tenant"
  add_foreign_key "jrc_backoffice_signature_connections", "users", column: "created_by_id"
  add_foreign_key "jrc_backoffice_signature_deliveries", "accounts"
  add_foreign_key "jrc_backoffice_signature_deliveries", "jrc_backoffice_authority_proposals", column: "authority_proposal_id"
  add_foreign_key "jrc_backoffice_signature_deliveries", "jrc_backoffice_authority_proposals", column: ["account_id", "contract_id", "backoffice_request_id", "signer_roster_id", "contract_version_id", "authority_proposal_id"], primary_key: ["account_id", "contract_id", "backoffice_request_id", "signer_roster_id", "contract_version_id", "id"], name: "bo_delivery_exact_authority"
  add_foreign_key "jrc_backoffice_signature_deliveries", "jrc_backoffice_contract_versions", column: "contract_version_id"
  add_foreign_key "jrc_backoffice_signature_deliveries", "jrc_backoffice_signature_connections", column: "connection_id"
  add_foreign_key "jrc_backoffice_signature_deliveries", "jrc_backoffice_signature_connections", column: ["account_id", "connection_id"], primary_key: ["account_id", "id"], name: "bo_delivery_tenant_connection_fk"
  add_foreign_key "jrc_backoffice_signature_deliveries", "jrc_backoffice_signer_rosters", column: "signer_roster_id"
  add_foreign_key "jrc_backoffice_signature_deliveries", "jrc_crm_backoffice_requests", column: "backoffice_request_id"
  add_foreign_key "jrc_backoffice_signature_deliveries", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_backoffice_signature_deliveries", "users", column: "created_by_id"
  add_foreign_key "jrc_backoffice_signature_delivery_events", "accounts"
  add_foreign_key "jrc_backoffice_signature_delivery_events", "jrc_backoffice_signature_deliveries", column: "delivery_id"
  add_foreign_key "jrc_backoffice_signature_delivery_events", "jrc_backoffice_signature_deliveries", column: ["account_id", "connection_id", "delivery_id"], primary_key: ["account_id", "connection_id", "id"], name: "bo_delivery_event_exact_origin"
  add_foreign_key "jrc_backoffice_signature_integrations", "accounts"
  add_foreign_key "jrc_backoffice_signature_integrations", "users", column: "created_by_id"
  add_foreign_key "jrc_backoffice_signature_notifications", "accounts"
  add_foreign_key "jrc_backoffice_signature_notifications", "jrc_backoffice_signature_connections", column: "connection_id"
  add_foreign_key "jrc_backoffice_signature_notifications", "jrc_backoffice_signature_connections", column: ["account_id", "connection_id"], primary_key: ["account_id", "id"], name: "bo_signature_notification_connection_tenant"
  add_foreign_key "jrc_backoffice_signature_notifications", "jrc_backoffice_signature_integrations", column: "integration_id"
  add_foreign_key "jrc_backoffice_signer_rosters", "accounts"
  add_foreign_key "jrc_backoffice_signer_rosters", "jrc_crm_backoffice_requests", column: "backoffice_request_id"
  add_foreign_key "jrc_backoffice_signer_rosters", "jrc_crm_backoffice_requests", column: ["account_id", "backoffice_request_id"], primary_key: ["account_id", "id"], name: "bo_signer_roster_request_tenant"
  add_foreign_key "jrc_backoffice_signer_rosters", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_backoffice_signer_rosters", "jrc_crm_contracts", column: ["account_id", "contract_id"], primary_key: ["account_id", "id"], name: "bo_signer_roster_contract_tenant"
  add_foreign_key "jrc_backoffice_signer_rosters", "users", column: "created_by_id"
  add_foreign_key "jrc_broker_connection_events", "accounts", on_delete: :cascade
  add_foreign_key "jrc_broker_connection_events", "inboxes", on_delete: :cascade
  add_foreign_key "jrc_broker_connection_events", "users", on_delete: :nullify
  add_foreign_key "jrc_broker_history_media", "access_tokens", on_delete: :nullify
  add_foreign_key "jrc_broker_history_media", "accounts", on_delete: :cascade
  add_foreign_key "jrc_broker_history_media", "active_storage_blobs", column: "blob_id"
  add_foreign_key "jrc_broker_history_media", "inboxes", on_delete: :cascade
  add_foreign_key "jrc_broker_history_media", "jrc_broker_history_receipts", column: "receipt_id", on_delete: :cascade
  add_foreign_key "jrc_broker_history_media", "messages", on_delete: :cascade
  add_foreign_key "jrc_broker_history_media", "users", on_delete: :nullify
  add_foreign_key "jrc_broker_history_receipts", "accounts", on_delete: :cascade
  add_foreign_key "jrc_broker_history_receipts", "contacts", on_delete: :cascade
  add_foreign_key "jrc_broker_history_receipts", "conversations", on_delete: :cascade
  add_foreign_key "jrc_broker_history_receipts", "inboxes", on_delete: :cascade
  add_foreign_key "jrc_broker_history_receipts", "messages", on_delete: :cascade
  add_foreign_key "jrc_broker_history_visibilities", "accounts", on_delete: :cascade
  add_foreign_key "jrc_broker_history_visibilities", "inboxes", on_delete: :cascade
  add_foreign_key "jrc_broker_inbox_bindings", "inboxes", column: ["account_id", "inbox_id"], primary_key: ["account_id", "id"], on_delete: :cascade
  add_foreign_key "jrc_broker_inbox_bindings", "jrc_broker_integrations", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_broker_inbox_grants", "account_users", column: ["account_id", "user_id"], primary_key: ["account_id", "user_id"], on_delete: :cascade
  add_foreign_key "jrc_broker_inbox_grants", "inbox_members", column: ["inbox_id", "user_id"], primary_key: ["inbox_id", "user_id"], on_delete: :cascade
  add_foreign_key "jrc_broker_inbox_grants", "jrc_broker_inbox_bindings", column: ["account_id", "inbox_id"], primary_key: ["account_id", "inbox_id"], on_delete: :cascade
  add_foreign_key "jrc_broker_integrations", "accounts", on_delete: :cascade
  add_foreign_key "jrc_broker_webhook_obligations", "accounts", on_delete: :cascade
  add_foreign_key "jrc_broker_webhook_obligations", "messages", on_delete: :cascade
  add_foreign_key "jrc_campaign_blacklists", "accounts"
  add_foreign_key "jrc_campaign_blacklists", "users", column: "created_by_id"
  add_foreign_key "jrc_campaign_consents", "accounts"
  add_foreign_key "jrc_campaign_consents", "jrc_campaign_consents", column: "supersedes_id"
  add_foreign_key "jrc_campaign_consents", "users", column: "recorded_by_id"
  add_foreign_key "jrc_campaign_deliveries", "inboxes"
  add_foreign_key "jrc_campaign_deliveries", "jrc_campaign_recipients", column: "recipient_id"
  add_foreign_key "jrc_campaign_deliveries", "jrc_campaign_steps", column: "step_id"
  add_foreign_key "jrc_campaign_events", "jrc_campaign_executions", column: "execution_id"
  add_foreign_key "jrc_campaign_events", "jrc_campaign_recipients", column: "recipient_id"
  add_foreign_key "jrc_campaign_events", "jrc_campaigns", column: "campaign_id"
  add_foreign_key "jrc_campaign_executions", "jrc_campaigns", column: "campaign_id"
  add_foreign_key "jrc_campaign_inboxes", "inboxes"
  add_foreign_key "jrc_campaign_inboxes", "jrc_campaigns", column: "campaign_id"
  add_foreign_key "jrc_campaign_media_assets", "accounts"
  add_foreign_key "jrc_campaign_media_assets", "users", column: "created_by_id"
  add_foreign_key "jrc_campaign_recipients", "contacts"
  add_foreign_key "jrc_campaign_recipients", "conversations"
  add_foreign_key "jrc_campaign_recipients", "inboxes"
  add_foreign_key "jrc_campaign_recipients", "jrc_campaign_executions", column: "execution_id"
  add_foreign_key "jrc_campaign_recipients", "jrc_campaigns", column: "campaign_id"
  add_foreign_key "jrc_campaign_sanitized_entries", "jrc_campaign_sanitized_lists", column: "sanitized_list_id"
  add_foreign_key "jrc_campaign_sanitized_lists", "accounts"
  add_foreign_key "jrc_campaign_sanitized_lists", "users", column: "created_by_id"
  add_foreign_key "jrc_campaign_steps", "jrc_campaign_media_assets", column: "media_asset_id", on_delete: :nullify
  add_foreign_key "jrc_campaign_steps", "jrc_campaigns", column: "campaign_id"
  add_foreign_key "jrc_campaign_test_authorizations", "accounts"
  add_foreign_key "jrc_campaign_test_authorizations", "inboxes"
  add_foreign_key "jrc_campaign_test_authorizations", "jrc_campaign_test_deliveries", column: "test_delivery_id"
  add_foreign_key "jrc_campaign_test_authorizations", "users", column: "recorded_by_id"
  add_foreign_key "jrc_campaign_test_deliveries", "accounts"
  add_foreign_key "jrc_campaign_test_deliveries", "inboxes"
  add_foreign_key "jrc_campaign_test_deliveries", "users", column: "requested_by_id"
  add_foreign_key "jrc_campaigns", "accounts"
  add_foreign_key "jrc_campaigns", "inboxes"
  add_foreign_key "jrc_campaigns", "users", column: "approved_by_id"
  add_foreign_key "jrc_campaigns", "users", column: "created_by_id"
  add_foreign_key "jrc_contact_center_access_grants", "account_users", column: ["account_user_id", "account_id"], primary_key: ["id", "account_id"], on_delete: :cascade
  add_foreign_key "jrc_contact_center_access_grants", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_access_grants", "teams", column: ["team_id", "account_id"], primary_key: ["id", "account_id"], on_delete: :cascade
  add_foreign_key "jrc_contact_center_acw_form_templates", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_acw_form_versions", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_acw_form_versions", "jrc_contact_center_acw_form_templates", column: ["acw_form_template_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_acw_form_version_account_fk", on_delete: :cascade
  add_foreign_key "jrc_contact_center_agent_state_events", "account_users", column: ["account_id", "account_user_id"], primary_key: ["account_id", "id"], name: "jrc_cc_agent_state_user_fk"
  add_foreign_key "jrc_contact_center_agent_state_events", "accounts"
  add_foreign_key "jrc_contact_center_agent_state_events", "jrc_contact_center_queues", column: ["account_id", "queue_id"], primary_key: ["account_id", "id"], name: "jrc_cc_agent_state_queue_fk"
  add_foreign_key "jrc_contact_center_audio_assets", "accounts"
  add_foreign_key "jrc_contact_center_audio_assets", "jrc_contact_center_audio_folders", column: ["account_id", "unit_id", "folder_id"], primary_key: ["account_id", "unit_id", "id"], name: "cc_audio_asset_folder_fk"
  add_foreign_key "jrc_contact_center_audio_assets", "jrc_contact_center_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "cc_audio_asset_unit_fk"
  add_foreign_key "jrc_contact_center_audio_catalog_retirements", "accounts"
  add_foreign_key "jrc_contact_center_audio_catalog_retirements", "jrc_contact_center_audio_assets", column: ["account_id", "unit_id", "audio_asset_id"], primary_key: ["account_id", "unit_id", "id"], name: "cc_audio_catalog_retirement_asset_fk"
  add_foreign_key "jrc_contact_center_audio_catalog_retirements", "users", column: "created_by_id", name: "cc_audio_catalog_retirement_actor_fk"
  add_foreign_key "jrc_contact_center_audio_folders", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_audio_folders", "jrc_contact_center_audio_folders", column: ["account_id", "unit_id", "parent_id"], primary_key: ["account_id", "unit_id", "id"]
  add_foreign_key "jrc_contact_center_audio_folders", "jrc_contact_center_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"]
  add_foreign_key "jrc_contact_center_audio_inspections", "accounts"
  add_foreign_key "jrc_contact_center_audio_inspections", "active_storage_blobs", column: "source_blob_id", name: "cc_audio_inspection_blob_fk"
  add_foreign_key "jrc_contact_center_audio_inspections", "jrc_contact_center_audio_versions", column: ["account_id", "unit_id", "audio_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "cc_audio_inspection_version_fk"
  add_foreign_key "jrc_contact_center_audio_inspections", "users", column: "created_by_id", name: "cc_audio_inspection_author_fk"
  add_foreign_key "jrc_contact_center_audio_synthesis_requests", "accounts"
  add_foreign_key "jrc_contact_center_audio_synthesis_requests", "active_storage_blobs", column: "blob_id", name: "cc_synthesis_blob_fk"
  add_foreign_key "jrc_contact_center_audio_synthesis_requests", "jrc_contact_center_audio_versions", column: ["account_id", "unit_id", "saved_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "cc_synthesis_saved_fk"
  add_foreign_key "jrc_contact_center_audio_synthesis_requests", "jrc_contact_center_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "cc_synthesis_unit_fk"
  add_foreign_key "jrc_contact_center_audio_synthesis_versions", "jrc_contact_center_audio_synthesis_requests", column: ["account_id", "unit_id", "audio_synthesis_request_id"], primary_key: ["account_id", "unit_id", "id"], name: "cc_synthesis_origin_request_fk"
  add_foreign_key "jrc_contact_center_audio_synthesis_versions", "jrc_contact_center_audio_versions", column: ["account_id", "unit_id", "audio_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "cc_synthesis_audio_version_id_fk"
  add_foreign_key "jrc_contact_center_audio_synthesis_versions", "jrc_contact_center_audio_versions", column: ["account_id", "unit_id", "copied_from_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "cc_synthesis_copied_from_version_id_fk"
  add_foreign_key "jrc_contact_center_audio_versions", "accounts"
  add_foreign_key "jrc_contact_center_audio_versions", "active_storage_blobs", column: "blob_id", name: "cc_audio_version_blob_fk"
  add_foreign_key "jrc_contact_center_audio_versions", "jrc_contact_center_audio_assets", column: ["account_id", "unit_id", "audio_asset_id"], primary_key: ["account_id", "unit_id", "id"], name: "cc_audio_version_asset_fk"
  add_foreign_key "jrc_contact_center_audio_versions", "users", column: "created_by_id", name: "cc_audio_version_author_fk"
  add_foreign_key "jrc_contact_center_call_legs", "account_users", column: ["account_id", "account_user_id"], primary_key: ["account_id", "id"], name: "jrc_cc_leg_user_fk"
  add_foreign_key "jrc_contact_center_call_legs", "accounts"
  add_foreign_key "jrc_contact_center_call_legs", "jrc_contact_center_call_legs", column: ["account_id", "parent_leg_id"], primary_key: ["account_id", "id"], name: "jrc_cc_leg_parent_fk"
  add_foreign_key "jrc_contact_center_call_legs", "jrc_contact_center_call_sessions", column: ["account_id", "call_session_id"], primary_key: ["account_id", "id"], name: "jrc_cc_leg_session_fk"
  add_foreign_key "jrc_contact_center_call_legs", "jrc_contact_center_ending_action_queue_scopes", column: ["ending_action_scope_version_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_execution_leg_scope_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_call_legs", "jrc_contact_center_queues", column: ["account_id", "queue_id"], primary_key: ["account_id", "id"], name: "jrc_cc_leg_queue_fk"
  add_foreign_key "jrc_contact_center_call_observations", "accounts"
  add_foreign_key "jrc_contact_center_call_observations", "jrc_contact_center_call_sessions", column: ["account_id", "call_session_id"], primary_key: ["account_id", "id"], name: "jrc_cc_observation_session_fk"
  add_foreign_key "jrc_contact_center_call_observations", "users", column: "author_user_id", on_delete: :nullify
  add_foreign_key "jrc_contact_center_call_sessions", "accounts"
  add_foreign_key "jrc_contact_center_call_sessions", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_cc_session_company_fk"
  add_foreign_key "jrc_contact_center_call_sessions", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_cc_session_contact_fk"
  add_foreign_key "jrc_contact_center_call_sessions", "jrc_contact_center_ending_reason_versions", column: ["ending_reason_version_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_reason_call_account_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_call_sessions", "jrc_contact_center_queues", column: ["account_id", "current_queue_id"], primary_key: ["account_id", "id"], name: "jrc_cc_session_queue_fk"
  add_foreign_key "jrc_contact_center_call_sessions", "jrc_contact_center_units", column: ["account_id", "current_unit_id"], primary_key: ["account_id", "id"], name: "jrc_cc_session_unit_fk"
  add_foreign_key "jrc_contact_center_callbacks", "account_users", column: ["account_id", "owner_account_user_id"], primary_key: ["account_id", "id"], name: "jrc_cc_callback_owner_fk"
  add_foreign_key "jrc_contact_center_callbacks", "accounts"
  add_foreign_key "jrc_contact_center_callbacks", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_cc_callback_contact_fk"
  add_foreign_key "jrc_contact_center_callbacks", "jrc_contact_center_call_sessions", column: ["account_id", "call_session_id"], primary_key: ["account_id", "id"], name: "jrc_cc_callback_session_fk"
  add_foreign_key "jrc_contact_center_callbacks", "jrc_contact_center_cases", column: ["account_id", "case_id"], primary_key: ["account_id", "id"], name: "jrc_cc_callback_case_fk"
  add_foreign_key "jrc_contact_center_callbacks", "jrc_contact_center_queues", column: ["account_id", "queue_id"], primary_key: ["account_id", "id"], name: "jrc_cc_callback_queue_fk"
  add_foreign_key "jrc_contact_center_case_events", "account_users", column: ["account_id", "actor_account_user_id"], primary_key: ["account_id", "id"], name: "jrc_cc_case_event_actor_fk"
  add_foreign_key "jrc_contact_center_case_events", "accounts"
  add_foreign_key "jrc_contact_center_case_events", "jrc_contact_center_cases", column: ["account_id", "case_id"], primary_key: ["account_id", "id"], name: "jrc_cc_case_event_case_fk"
  add_foreign_key "jrc_contact_center_cases", "account_users", column: ["account_id", "owner_account_user_id"], primary_key: ["account_id", "id"], name: "jrc_cc_case_owner_fk"
  add_foreign_key "jrc_contact_center_cases", "accounts"
  add_foreign_key "jrc_contact_center_cases", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_cc_case_company_fk"
  add_foreign_key "jrc_contact_center_cases", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_cc_case_contact_fk"
  add_foreign_key "jrc_contact_center_cases", "jrc_contact_center_call_sessions", column: ["account_id", "call_session_id"], primary_key: ["account_id", "id"], name: "jrc_cc_case_session_fk"
  add_foreign_key "jrc_contact_center_cases", "jrc_contact_center_queues", column: ["account_id", "queue_id"], primary_key: ["account_id", "id"], name: "jrc_cc_case_queue_fk"
  add_foreign_key "jrc_contact_center_cases", "jrc_contact_center_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_cc_case_unit_fk"
  add_foreign_key "jrc_contact_center_commands", "account_users", column: ["account_id", "actor_account_user_id"], primary_key: ["account_id", "id"], name: "jrc_cc_command_actor_fk"
  add_foreign_key "jrc_contact_center_commands", "accounts"
  add_foreign_key "jrc_contact_center_commands", "jrc_contact_center_call_sessions", column: ["account_id", "call_session_id"], primary_key: ["account_id", "id"], name: "jrc_cc_command_session_fk"
  add_foreign_key "jrc_contact_center_daily_facts", "account_users", column: ["account_id", "account_user_id"], primary_key: ["account_id", "id"], name: "jrc_cc_fact_user_fk"
  add_foreign_key "jrc_contact_center_daily_facts", "accounts"
  add_foreign_key "jrc_contact_center_daily_facts", "jrc_contact_center_queues", column: ["account_id", "queue_id"], primary_key: ["account_id", "id"], name: "jrc_cc_fact_queue_fk"
  add_foreign_key "jrc_contact_center_daily_facts", "jrc_contact_center_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_cc_fact_unit_fk"
  add_foreign_key "jrc_contact_center_deferred_pause_requests", "account_users", column: ["account_user_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_deferred_pause_member_account_fk", on_delete: :cascade
  add_foreign_key "jrc_contact_center_deferred_pause_requests", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_action_attempt_outcomes", "jrc_contact_center_ending_action_attempts", column: ["attempt_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_outcome_attempt_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_action_attempt_outcomes", "jrc_contact_center_ending_action_executions", column: ["execution_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_outcome_execution_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_action_attempt_outcomes", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_action_attempts", "jrc_contact_center_ending_action_origins", column: ["origin_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_attempt_origin_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_action_attempts", "jrc_contact_center_ending_action_readinesses", column: ["readiness_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_attempt_readiness_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_action_attempts", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_action_completions", "jrc_contact_center_ending_action_origins", column: ["origin_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_execution_completion_origin_fk", on_delete: :cascade, deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_action_completions", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_action_executions", "jrc_contact_center_ending_action_origins", column: ["origin_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_success_origin_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_action_executions", "jrc_contact_center_ending_action_readinesses", column: ["readiness_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_success_readiness_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_action_executions", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_action_origins", "jrc_contact_center_ending_action_queue_scopes", column: ["queue_scope_version_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_execution_origin_scope_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_action_origins", "jrc_contact_center_ending_action_versions", column: ["version_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_execution_origin_version_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_action_origins", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_action_origins", "jrc_contact_center_qualifications", column: "qualification_id", on_delete: :nullify
  add_foreign_key "jrc_contact_center_ending_action_queue_scopes", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_action_queue_scopes", "jrc_contact_center_queues", column: "queue_id", on_delete: :nullify
  add_foreign_key "jrc_contact_center_ending_action_readinesses", "jrc_contact_center_ending_action_versions", column: ["version_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_readiness_version_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_action_readinesses", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_action_versions", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_destination_attempts", "jrc_contact_center_ending_action_origins", column: ["origin_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_typed_attempt_origin_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_destination_attempts", "jrc_contact_center_ending_action_readinesses", column: ["readiness_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_typed_attempt_ready_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_destination_attempts", "jrc_contact_center_ending_destination_attempts", column: ["retry_of_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_typed_attempt_retry_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_destination_attempts", "jrc_contact_center_ending_destination_consents", column: ["consent_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_typed_attempt_consent_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_destination_attempts", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_destination_consents", "jrc_contact_center_ending_action_origins", column: ["origin_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_typed_consent_origin_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_destination_consents", "jrc_contact_center_ending_action_readinesses", column: ["readiness_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_typed_consent_ready_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_destination_consents", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_destination_executions", "jrc_contact_center_ending_destination_attempts", column: ["attempt_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_typed_execution_attempt_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_destination_executions", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_destination_outcomes", "jrc_contact_center_ending_destination_attempts", column: ["attempt_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_typed_outcome_attempt_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_destination_outcomes", "jrc_contact_center_ending_destination_executions", column: ["execution_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_typed_outcome_execution_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_destination_outcomes", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_nico_invocations", "jrc_contact_center_ending_destination_attempts", column: ["attempt_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_nico_invocation_attempt_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_nico_invocations", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_nico_receipts", "jrc_contact_center_ending_nico_invocations", column: ["invocation_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_nico_receipt_invocation_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_nico_receipts", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_notification_deliveries", "jrc_contact_center_ending_destination_executions", column: ["execution_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ending_notification_execution_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ending_notification_deliveries", "jrc_contact_center_ending_scope_accounts", column: "account_id", primary_key: "account_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_reason_confirmations", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_reason_confirmations", "jrc_contact_center_ending_reason_versions", column: "catalogue_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_reason_confirmations", "jrc_contact_center_qualifications", column: "qualification_id", on_delete: :nullify
  add_foreign_key "jrc_contact_center_ending_reason_versions", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ending_scope_accounts", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_event_inboxes", "accounts"
  add_foreign_key "jrc_contact_center_fallback_events", "accounts"
  add_foreign_key "jrc_contact_center_fallback_events", "jrc_contact_center_call_sessions", column: ["account_id", "call_session_id"], primary_key: ["account_id", "id"], name: "jrc_cc_fallback_session_fk"
  add_foreign_key "jrc_contact_center_fallback_events", "jrc_contact_center_queues", column: ["account_id", "source_queue_id"], primary_key: ["account_id", "id"], name: "jrc_cc_fallback_source_queue_fk"
  add_foreign_key "jrc_contact_center_fallback_events", "jrc_contact_center_queues", column: ["account_id", "target_queue_id"], primary_key: ["account_id", "id"], name: "jrc_cc_fallback_target_queue_fk"
  add_foreign_key "jrc_contact_center_fallback_events", "jrc_contact_center_units", column: ["account_id", "source_unit_id"], primary_key: ["account_id", "id"], name: "jrc_cc_fallback_unit_fk"
  add_foreign_key "jrc_contact_center_ivr_draft_versions", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ivr_draft_versions", "jrc_contact_center_ivr_drafts", column: ["ivr_draft_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ivr_version_account_fk", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ivr_drafts", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_ivr_drafts", "jrc_contact_center_units", column: ["unit_id", "account_id"], primary_key: ["id", "account_id"], name: "cc_ivr_draft_unit_account_fk", deferrable: :deferred
  add_foreign_key "jrc_contact_center_ivr_events", "accounts"
  add_foreign_key "jrc_contact_center_ivr_events", "jrc_contact_center_call_sessions", column: ["account_id", "call_session_id"], primary_key: ["account_id", "id"], name: "jrc_cc_ivr_session_fk"
  add_foreign_key "jrc_contact_center_pause_approval_reviews", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_pause_approval_scopes", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_pause_approval_scopes", "jrc_contact_center_pause_approval_reviews", column: ["account_id", "review_id"], primary_key: ["account_id", "id"], name: "cc_pause_approval_scope_root_fk", on_delete: :cascade
  add_foreign_key "jrc_contact_center_qualification_forms", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_qualification_forms", "jrc_contact_center_qualifications", column: "qualification_id", on_delete: :cascade
  add_foreign_key "jrc_contact_center_qualifications", "account_users", column: ["account_id", "account_user_id"], primary_key: ["account_id", "id"], name: "jrc_cc_qualification_user_fk"
  add_foreign_key "jrc_contact_center_qualifications", "accounts"
  add_foreign_key "jrc_contact_center_qualifications", "conversations", column: ["account_id", "conversation_id"], primary_key: ["account_id", "id"], name: "jrc_cc_qualification_conversation_fk"
  add_foreign_key "jrc_contact_center_qualifications", "jrc_contact_center_call_sessions", column: ["account_id", "call_session_id"], primary_key: ["account_id", "id"], name: "jrc_cc_qualification_session_fk"
  add_foreign_key "jrc_contact_center_quality_review_revisions", "accounts", name: "cc_quality_review_account_fk", on_delete: :cascade
  add_foreign_key "jrc_contact_center_queue_memberships", "account_users", column: ["account_id", "account_user_id"], primary_key: ["account_id", "id"], name: "jrc_cc_membership_user_fk"
  add_foreign_key "jrc_contact_center_queue_memberships", "accounts"
  add_foreign_key "jrc_contact_center_queue_memberships", "jrc_contact_center_queues", column: ["account_id", "queue_id"], primary_key: ["account_id", "id"], name: "jrc_cc_membership_queue_fk"
  add_foreign_key "jrc_contact_center_queues", "accounts"
  add_foreign_key "jrc_contact_center_queues", "jrc_contact_center_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_cc_queue_unit_fk"
  add_foreign_key "jrc_contact_center_recording_links", "accounts"
  add_foreign_key "jrc_contact_center_recording_links", "jrc_contact_center_call_legs", column: ["account_id", "call_leg_id"], primary_key: ["account_id", "id"], name: "jrc_cc_recording_leg_fk"
  add_foreign_key "jrc_contact_center_recording_links", "jrc_contact_center_call_sessions", column: ["account_id", "call_session_id"], primary_key: ["account_id", "id"], name: "jrc_cc_recording_session_fk"
  add_foreign_key "jrc_contact_center_recording_task_links", "accounts", name: "cc_recording_task_account_fk", on_delete: :cascade
  add_foreign_key "jrc_contact_center_routing_rules", "account_users", column: ["account_id", "created_by_account_user_id"], primary_key: ["account_id", "id"], name: "jrc_cc_routing_actor_fk"
  add_foreign_key "jrc_contact_center_routing_rules", "accounts"
  add_foreign_key "jrc_contact_center_routing_rules", "jrc_contact_center_queues", column: ["account_id", "target_queue_id"], primary_key: ["account_id", "id"], name: "jrc_cc_routing_queue_fk"
  add_foreign_key "jrc_contact_center_routing_rules", "jrc_contact_center_units", column: ["account_id", "target_unit_id"], primary_key: ["account_id", "id"], name: "jrc_cc_routing_unit_fk"
  add_foreign_key "jrc_contact_center_team_queue_links", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_team_queue_links", "jrc_contact_center_queues", column: ["account_id", "queue_id"], primary_key: ["account_id", "id"]
  add_foreign_key "jrc_contact_center_team_queue_links", "teams", column: ["team_id", "account_id"], primary_key: ["id", "account_id"], on_delete: :cascade
  add_foreign_key "jrc_contact_center_team_states", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_team_states", "teams", column: ["team_id", "account_id"], primary_key: ["id", "account_id"], on_delete: :cascade
  add_foreign_key "jrc_contact_center_team_supervisions", "account_users", column: ["account_user_id", "account_id"], primary_key: ["id", "account_id"], on_delete: :cascade
  add_foreign_key "jrc_contact_center_team_supervisions", "accounts", on_delete: :cascade
  add_foreign_key "jrc_contact_center_team_supervisions", "teams", column: ["team_id", "account_id"], primary_key: ["id", "account_id"], on_delete: :cascade
  add_foreign_key "jrc_contact_center_units", "accounts"
  add_foreign_key "jrc_contact_center_units", "jrc_contact_center_units", column: ["account_id", "parent_unit_id"], primary_key: ["account_id", "id"], name: "jrc_cc_unit_parent_fk"
  add_foreign_key "jrc_crm_activities", "accounts"
  add_foreign_key "jrc_crm_activities", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_activities_company_fk"
  add_foreign_key "jrc_crm_activities", "contacts"
  add_foreign_key "jrc_crm_activities", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_activities_contact_fk"
  add_foreign_key "jrc_crm_activities", "conversations"
  add_foreign_key "jrc_crm_activities", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_activities", "jrc_crm_deals", column: "deal_id"
  add_foreign_key "jrc_crm_activities", "jrc_crm_leads", column: "lead_id"
  add_foreign_key "jrc_crm_activities", "jrc_crm_organizations", column: "organization_id"
  add_foreign_key "jrc_crm_activities", "jrc_crm_organizations", column: ["account_id", "organization_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_activities_organization_fk"
  add_foreign_key "jrc_crm_activities", "users"
  add_foreign_key "jrc_crm_audit_events", "accounts"
  add_foreign_key "jrc_crm_backoffice_requests", "accounts"
  add_foreign_key "jrc_crm_backoffice_requests", "contacts"
  add_foreign_key "jrc_crm_backoffice_requests", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_backoffice_requests_contact_fk"
  add_foreign_key "jrc_crm_backoffice_requests", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_backoffice_requests", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_crm_backoffice_requests", "jrc_crm_sales_orders", column: "sales_order_id"
  add_foreign_key "jrc_crm_backoffice_requests", "jrc_operations_queues", column: "operations_queue_id"
  add_foreign_key "jrc_crm_backoffice_requests", "jrc_operations_sla_policies", column: "operations_sla_policy_id"
  add_foreign_key "jrc_crm_backoffice_requests", "users", column: "owner_id"
  add_foreign_key "jrc_crm_backoffice_requests", "users", column: "requested_by_id"
  add_foreign_key "jrc_crm_business_units", "accounts"
  add_foreign_key "jrc_crm_business_units", "companies"
  add_foreign_key "jrc_crm_business_units", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_crm_bu_company_account_fk"
  add_foreign_key "jrc_crm_commission_programs", "accounts"
  add_foreign_key "jrc_crm_commission_programs", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_contract_items", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_crm_contract_items", "jrc_crm_products", column: "product_id"
  add_foreign_key "jrc_crm_contract_templates", "accounts"
  add_foreign_key "jrc_crm_contracts", "accounts"
  add_foreign_key "jrc_crm_contracts", "contacts"
  add_foreign_key "jrc_crm_contracts", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_contracts_contact_fk"
  add_foreign_key "jrc_crm_contracts", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_contracts", "jrc_crm_contract_templates", column: "contract_template_id"
  add_foreign_key "jrc_crm_contracts", "jrc_crm_contracts", column: "source_contract_id"
  add_foreign_key "jrc_crm_contracts", "jrc_crm_deals", column: "deal_id"
  add_foreign_key "jrc_crm_contracts", "jrc_crm_sales_orders", column: "sales_order_id"
  add_foreign_key "jrc_crm_contracts", "users", column: "owner_id"
  add_foreign_key "jrc_crm_deal_contacts", "contacts"
  add_foreign_key "jrc_crm_deal_contacts", "jrc_crm_deals", column: "deal_id"
  add_foreign_key "jrc_crm_deal_conversations", "accounts"
  add_foreign_key "jrc_crm_deal_conversations", "conversations"
  add_foreign_key "jrc_crm_deal_conversations", "jrc_crm_deals", column: "deal_id"
  add_foreign_key "jrc_crm_deal_conversations", "users", column: "created_by_id"
  add_foreign_key "jrc_crm_deal_products", "jrc_crm_deals", column: "deal_id"
  add_foreign_key "jrc_crm_deal_products", "jrc_crm_products", column: "product_id"
  add_foreign_key "jrc_crm_deals", "accounts"
  add_foreign_key "jrc_crm_deals", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_deals_company_fk"
  add_foreign_key "jrc_crm_deals", "contacts"
  add_foreign_key "jrc_crm_deals", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_deals_contact_fk"
  add_foreign_key "jrc_crm_deals", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_deals", "jrc_crm_leads", column: "lead_id"
  add_foreign_key "jrc_crm_deals", "jrc_crm_lost_reasons", column: "lost_reason_id"
  add_foreign_key "jrc_crm_deals", "jrc_crm_organizations", column: "organization_id"
  add_foreign_key "jrc_crm_deals", "jrc_crm_organizations", column: ["account_id", "organization_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_deals_organization_fk"
  add_foreign_key "jrc_crm_deals", "jrc_crm_pipelines", column: "pipeline_id"
  add_foreign_key "jrc_crm_deals", "jrc_crm_stages", column: "stage_id"
  add_foreign_key "jrc_crm_deals", "teams"
  add_foreign_key "jrc_crm_deals", "users", column: "owner_id"
  add_foreign_key "jrc_crm_follow_ups", "accounts"
  add_foreign_key "jrc_crm_follow_ups", "jrc_crm_deals", column: "deal_id"
  add_foreign_key "jrc_crm_follow_ups", "jrc_crm_leads", column: "lead_id"
  add_foreign_key "jrc_crm_follow_ups", "users"
  add_foreign_key "jrc_crm_invoices", "accounts"
  add_foreign_key "jrc_crm_invoices", "contacts"
  add_foreign_key "jrc_crm_invoices", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_invoices_contact_fk"
  add_foreign_key "jrc_crm_invoices", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_invoices", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_crm_invoices", "jrc_crm_sales_orders", column: "sales_order_id"
  add_foreign_key "jrc_crm_leads", "accounts"
  add_foreign_key "jrc_crm_leads", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_leads_company_fk"
  add_foreign_key "jrc_crm_leads", "contacts"
  add_foreign_key "jrc_crm_leads", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_leads_contact_fk"
  add_foreign_key "jrc_crm_leads", "conversations"
  add_foreign_key "jrc_crm_leads", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_leads", "teams"
  add_foreign_key "jrc_crm_leads", "users", column: "owner_id"
  add_foreign_key "jrc_crm_lost_reasons", "accounts"
  add_foreign_key "jrc_crm_order_items", "jrc_crm_products", column: "product_id"
  add_foreign_key "jrc_crm_order_items", "jrc_crm_sales_orders", column: "sales_order_id"
  add_foreign_key "jrc_crm_organizations", "accounts"
  add_foreign_key "jrc_crm_organizations", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_organizations_company_fk"
  add_foreign_key "jrc_crm_organizations", "users", column: "owner_id"
  add_foreign_key "jrc_crm_payments", "accounts"
  add_foreign_key "jrc_crm_payments", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_payments", "jrc_crm_invoices", column: "invoice_id"
  add_foreign_key "jrc_crm_pipelines", "accounts"
  add_foreign_key "jrc_crm_products", "accounts"
  add_foreign_key "jrc_crm_products", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_proposal_events", "accounts"
  add_foreign_key "jrc_crm_proposal_events", "jrc_crm_proposals", column: "proposal_id"
  add_foreign_key "jrc_crm_proposal_events", "users"
  add_foreign_key "jrc_crm_proposal_items", "jrc_crm_products", column: "product_id"
  add_foreign_key "jrc_crm_proposal_items", "jrc_crm_proposals", column: "proposal_id"
  add_foreign_key "jrc_crm_proposals", "accounts"
  add_foreign_key "jrc_crm_proposals", "companies"
  add_foreign_key "jrc_crm_proposals", "contacts"
  add_foreign_key "jrc_crm_proposals", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_proposals", "jrc_crm_deals", column: "deal_id"
  add_foreign_key "jrc_crm_proposals", "users", column: "owner_id"
  add_foreign_key "jrc_crm_sales_commissions", "accounts"
  add_foreign_key "jrc_crm_sales_commissions", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_sales_commissions", "jrc_crm_commission_programs", column: "commission_program_id"
  add_foreign_key "jrc_crm_sales_commissions", "jrc_crm_sales_orders", column: "sales_order_id"
  add_foreign_key "jrc_crm_sales_commissions", "users"
  add_foreign_key "jrc_crm_sales_goals", "accounts"
  add_foreign_key "jrc_crm_sales_goals", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_sales_goals", "jrc_crm_products", column: "product_id"
  add_foreign_key "jrc_crm_sales_goals", "users"
  add_foreign_key "jrc_crm_sales_orders", "accounts"
  add_foreign_key "jrc_crm_sales_orders", "contacts"
  add_foreign_key "jrc_crm_sales_orders", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_crm_sales_orders_contact_fk"
  add_foreign_key "jrc_crm_sales_orders", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_sales_orders", "jrc_crm_deals", column: "deal_id"
  add_foreign_key "jrc_crm_sales_orders", "jrc_crm_proposals", column: "proposal_id"
  add_foreign_key "jrc_crm_sales_orders", "users", column: "created_by_id"
  add_foreign_key "jrc_crm_sales_orders", "users", column: "owner_id"
  add_foreign_key "jrc_crm_stages", "accounts"
  add_foreign_key "jrc_crm_stages", "jrc_crm_pipelines", column: "pipeline_id"
  add_foreign_key "jrc_crm_team_scopes", "accounts"
  add_foreign_key "jrc_crm_team_scopes", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_crm_team_scope_company_account_fk"
  add_foreign_key "jrc_crm_team_scopes", "jrc_crm_business_units", column: ["account_id", "business_unit_id"], primary_key: ["account_id", "id"], name: "jrc_crm_team_scope_unit_account_fk"
  add_foreign_key "jrc_crm_team_scopes", "teams"
  add_foreign_key "jrc_crm_team_scopes", "teams", column: ["account_id", "team_id"], primary_key: ["account_id", "id"], name: "jrc_crm_team_scope_team_account_fk"
  add_foreign_key "jrc_crm_user_business_units", "accounts"
  add_foreign_key "jrc_crm_user_business_units", "companies"
  add_foreign_key "jrc_crm_user_business_units", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_crm_user_scope_company_account_fk"
  add_foreign_key "jrc_crm_user_business_units", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_crm_user_business_units", "jrc_crm_business_units", column: ["account_id", "business_unit_id"], primary_key: ["account_id", "id"], name: "jrc_crm_user_scope_unit_account_fk"
  add_foreign_key "jrc_crm_user_business_units", "teams"
  add_foreign_key "jrc_crm_user_business_units", "teams", column: ["account_id", "team_id"], primary_key: ["account_id", "id"], name: "jrc_crm_user_scope_team_account_fk"
  add_foreign_key "jrc_crm_user_business_units", "users"
  add_foreign_key "jrc_customer_economic_groups", "accounts", on_delete: :cascade
  add_foreign_key "jrc_customer_economic_groups", "companies", column: ["account_id", "principal_company_id"], primary_key: ["account_id", "id"], name: "customer_economic_group_principal_account"
  add_foreign_key "jrc_customer_segment_overrides", "accounts", on_delete: :cascade
  add_foreign_key "jrc_customer_segment_overrides", "companies", on_delete: :cascade
  add_foreign_key "jrc_customer_segment_overrides", "contacts", on_delete: :cascade
  add_foreign_key "jrc_customer_segment_overrides", "jrc_customer_taxonomies", column: "taxonomy_id", on_delete: :cascade
  add_foreign_key "jrc_customer_signing_identities", "accounts"
  add_foreign_key "jrc_customer_signing_identities", "contacts"
  add_foreign_key "jrc_customer_signing_identities", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_signing_identity_contact_tenant"
  add_foreign_key "jrc_customer_signing_identities", "users", column: "created_by_id"
  add_foreign_key "jrc_customer_taxonomies", "accounts", on_delete: :cascade
  add_foreign_key "jrc_flow_connections", "accounts"
  add_foreign_key "jrc_flow_effect_receipts", "accounts", on_delete: :cascade
  add_foreign_key "jrc_flow_effect_receipts", "conversations", on_delete: :cascade
  add_foreign_key "jrc_flow_effect_receipts", "inboxes", on_delete: :cascade
  add_foreign_key "jrc_flow_native_bindings", "inboxes", column: ["account_id", "inbox_id"], primary_key: ["account_id", "id"], on_delete: :restrict
  add_foreign_key "jrc_flow_native_bindings", "jrc_flow_native_registrations", column: ["account_id", "registration_id"], primary_key: ["account_id", "id"], on_delete: :restrict
  add_foreign_key "jrc_flow_native_configurations", "accounts", on_delete: :restrict
  add_foreign_key "jrc_flow_native_configurations", "users", column: "created_by_id", on_delete: :restrict
  add_foreign_key "jrc_flow_native_installations", "accounts", on_delete: :restrict
  add_foreign_key "jrc_flow_native_installations", "jrc_flow_native_registrations", column: "registration_id", on_delete: :restrict
  add_foreign_key "jrc_flow_native_installations", "users", column: "created_by_id", on_delete: :restrict
  add_foreign_key "jrc_flow_native_registrations", "account_users", on_delete: :nullify
  add_foreign_key "jrc_flow_native_registrations", "accounts", on_delete: :restrict
  add_foreign_key "jrc_flow_native_registrations", "users", column: "created_by_id", on_delete: :restrict
  add_foreign_key "jrc_flow_native_session_handles", "jrc_flow_native_registrations", column: ["account_id", "registration_id"], primary_key: ["account_id", "id"], on_delete: :restrict
  add_foreign_key "jrc_flow_native_session_handles", "users", on_delete: :restrict
  add_foreign_key "jrc_flow_ownership_epochs", "jrc_flow_native_registrations", column: "registration_id", on_delete: :restrict
  add_foreign_key "jrc_flow_ownership_epochs", "jrc_flow_ownership_scopes", column: "scope_id", on_delete: :restrict
  add_foreign_key "jrc_flow_remote_events", "jrc_flow_connections", column: "connection_id"
  add_foreign_key "jrc_flow_remote_sessions", "jrc_flow_connections", column: "connection_id"
  add_foreign_key "jrc_flow_remote_sessions", "jrc_flows", column: "flow_id"
  add_foreign_key "jrc_flow_runs", "accounts"
  add_foreign_key "jrc_flow_runs", "conversations", on_delete: :cascade
  add_foreign_key "jrc_flow_runs", "jrc_flows", column: "flow_id"
  add_foreign_key "jrc_flows", "accounts"
  add_foreign_key "jrc_flows", "jrc_flow_connections", column: "connection_id"
  add_foreign_key "jrc_flows", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "jrc_human_assignment_policy_events", "accounts", on_delete: :cascade
  add_foreign_key "jrc_human_assignment_policy_events", "inboxes", on_delete: :cascade
  add_foreign_key "jrc_human_assignment_policy_events", "users", on_delete: :nullify
  add_foreign_key "jrc_migration_batches", "accounts"
  add_foreign_key "jrc_migration_batches", "users", column: "accepted_by_id"
  add_foreign_key "jrc_migration_batches", "users", column: "created_by_id"
  add_foreign_key "jrc_migration_events", "accounts", on_delete: :cascade
  add_foreign_key "jrc_migration_events", "jrc_migration_batches", column: ["account_id", "batch_id"], primary_key: ["account_id", "id"], on_delete: :cascade
  add_foreign_key "jrc_migration_events", "users", on_delete: :nullify
  add_foreign_key "jrc_migration_items", "accounts"
  add_foreign_key "jrc_migration_items", "jrc_migration_batches", column: ["account_id", "batch_id"], primary_key: ["account_id", "id"]
  add_foreign_key "jrc_migration_mappings", "accounts"
  add_foreign_key "jrc_migration_mappings", "jrc_migration_batches", column: ["account_id", "batch_id"], primary_key: ["account_id", "id"]
  add_foreign_key "jrc_migration_mappings", "users", column: "accepted_by_id"
  add_foreign_key "jrc_migration_media_objects", "accounts"
  add_foreign_key "jrc_migration_media_objects", "active_storage_blobs", column: "blob_id", on_delete: :nullify
  add_foreign_key "jrc_migration_media_objects", "jrc_migration_items", column: ["account_id", "batch_id", "item_id"], primary_key: ["account_id", "batch_id", "id"], on_delete: :cascade
  add_foreign_key "jrc_nico_broker_send_operations", "accounts", on_delete: :cascade
  add_foreign_key "jrc_nico_broker_send_operations", "conversations", on_delete: :cascade
  add_foreign_key "jrc_nico_broker_send_operations", "inboxes", on_delete: :cascade
  add_foreign_key "jrc_nico_broker_send_operations", "jrc_nico_commands", column: "command_id", on_delete: :nullify
  add_foreign_key "jrc_nico_broker_send_operations", "messages", on_delete: :nullify
  add_foreign_key "jrc_nico_broker_send_operations", "users", on_delete: :nullify
  add_foreign_key "jrc_nico_commands", "jrc_nico_notices", column: "source_notice_id", on_delete: :nullify
  add_foreign_key "jrc_nico_commands", "jrc_nico_sessions", column: "session_id", on_delete: :cascade
  add_foreign_key "jrc_nico_delegations", "accounts", on_delete: :cascade
  add_foreign_key "jrc_nico_delegations", "agent_bots"
  add_foreign_key "jrc_nico_delegations", "conversations", on_delete: :cascade
  add_foreign_key "jrc_nico_delegations", "users", on_delete: :cascade
  add_foreign_key "jrc_nico_erp_bindings", "accounts"
  add_foreign_key "jrc_nico_erp_bindings", "contacts"
  add_foreign_key "jrc_nico_erp_bindings", "users", column: "verified_by_id"
  add_foreign_key "jrc_nico_erp_settings", "accounts"
  add_foreign_key "jrc_nico_helpdesk_approvals", "account_users", column: "approver_id"
  add_foreign_key "jrc_nico_helpdesk_approvals", "accounts"
  add_foreign_key "jrc_nico_helpdesk_approvals", "jrc_nico_commands", column: "command_id"
  add_foreign_key "jrc_nico_helpdesk_approvals", "jrc_nico_helpdesk_events", column: "event_id"
  add_foreign_key "jrc_nico_helpdesk_control_events", "account_users", column: "actor_id"
  add_foreign_key "jrc_nico_helpdesk_control_events", "accounts"
  add_foreign_key "jrc_nico_helpdesk_control_events", "jrc_nico_helpdesk_policy_versions", column: "policy_version_id"
  add_foreign_key "jrc_nico_helpdesk_daily_reports", "account_users", column: "recipient_id"
  add_foreign_key "jrc_nico_helpdesk_daily_reports", "accounts"
  add_foreign_key "jrc_nico_helpdesk_daily_reports", "jrc_nico_helpdesk_policy_versions", column: "policy_version_id"
  add_foreign_key "jrc_nico_helpdesk_delivery_receipts", "account_users", column: "recipient_id"
  add_foreign_key "jrc_nico_helpdesk_delivery_receipts", "accounts"
  add_foreign_key "jrc_nico_helpdesk_dispatch_intents", "accounts", on_delete: :cascade
  add_foreign_key "jrc_nico_helpdesk_dispatch_intents", "jrc_nico_helpdesk_events", column: ["account_id", "event_id"], primary_key: ["account_id", "id"], name: "nico_hd_dispatch_event_scope", on_delete: :cascade
  add_foreign_key "jrc_nico_helpdesk_events", "account_users", column: "actor_id"
  add_foreign_key "jrc_nico_helpdesk_events", "accounts"
  add_foreign_key "jrc_nico_helpdesk_events", "jrc_nico_helpdesk_policy_versions", column: "policy_version_id"
  add_foreign_key "jrc_nico_helpdesk_events", "jrc_service_desk_tickets", column: "ticket_id"
  add_foreign_key "jrc_nico_helpdesk_policy_controls", "accounts"
  add_foreign_key "jrc_nico_helpdesk_policy_controls", "jrc_nico_helpdesk_policy_versions", column: "policy_version_id"
  add_foreign_key "jrc_nico_helpdesk_policy_versions", "account_users", column: "author_id"
  add_foreign_key "jrc_nico_helpdesk_policy_versions", "accounts"
  add_foreign_key "jrc_nico_helpdesk_ticket_profiles", "accounts"
  add_foreign_key "jrc_nico_helpdesk_ticket_profiles", "companies"
  add_foreign_key "jrc_nico_helpdesk_ticket_profiles", "jrc_service_desk_tickets", column: "ticket_id"
  add_foreign_key "jrc_nico_helpdesk_ticket_profiles", "jrc_service_desk_units", column: "unit_id"
  add_foreign_key "jrc_nico_inferences", "accounts", on_delete: :cascade
  add_foreign_key "jrc_nico_inferences", "users", on_delete: :cascade
  add_foreign_key "jrc_nico_knowledge_documents", "accounts", on_delete: :cascade
  add_foreign_key "jrc_nico_knowledge_documents", "users", column: "approved_by_id", on_delete: :cascade
  add_foreign_key "jrc_nico_knowledge_documents", "users", column: "author_id", on_delete: :cascade
  add_foreign_key "jrc_nico_notices", "accounts", on_delete: :cascade
  add_foreign_key "jrc_nico_notices", "conversations", on_delete: :cascade
  add_foreign_key "jrc_nico_notices", "users", on_delete: :cascade
  add_foreign_key "jrc_nico_proposals", "accounts", on_delete: :cascade
  add_foreign_key "jrc_nico_proposals", "jrc_crm_activities", column: "activity_id", on_delete: :nullify
  add_foreign_key "jrc_nico_proposals", "jrc_nico_runs", column: "run_id", on_delete: :cascade
  add_foreign_key "jrc_nico_proposals", "users", on_delete: :cascade
  add_foreign_key "jrc_nico_runs", "accounts", on_delete: :cascade
  add_foreign_key "jrc_nico_runs", "conversations", on_delete: :cascade
  add_foreign_key "jrc_nico_runs", "users", on_delete: :cascade
  add_foreign_key "jrc_nico_sessions", "accounts", on_delete: :cascade
  add_foreign_key "jrc_nico_sessions", "users", on_delete: :cascade
  add_foreign_key "jrc_nico_turns", "jrc_nico_delegations", column: "delegation_id", on_delete: :cascade
  add_foreign_key "jrc_operations_links", "accounts"
  add_foreign_key "jrc_operations_links", "conversations"
  add_foreign_key "jrc_operations_links", "jrc_crm_deals", column: "crm_deal_id"
  add_foreign_key "jrc_operations_links", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_operations_links", "jrc_projects_projects", column: ["account_id", "project_id"], primary_key: ["account_id", "id"], name: "fk_project_links_account"
  add_foreign_key "jrc_operations_links", "jrc_projects_tasks", column: "task_id"
  add_foreign_key "jrc_operations_links", "jrc_projects_tasks", column: ["account_id", "project_id", "task_id"], primary_key: ["account_id", "project_id", "id"], name: "fk_project_links_task_scope"
  add_foreign_key "jrc_operations_links", "jrc_service_desk_tickets", column: "ticket_id"
  add_foreign_key "jrc_operations_links", "jrc_service_desk_tickets", column: ["account_id", "ticket_unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "fk_project_links_r2_unit"
  add_foreign_key "jrc_operations_links", "users", column: "created_by_id"
  add_foreign_key "jrc_operations_queues", "accounts"
  add_foreign_key "jrc_operations_queues", "companies", column: "operating_company_id"
  add_foreign_key "jrc_operations_queues", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_operations_queues", "teams"
  add_foreign_key "jrc_operations_sla_policies", "accounts"
  add_foreign_key "jrc_operations_sla_policies", "jrc_operations_queues", column: "operations_queue_id"
  add_foreign_key "jrc_operator_bindings", "accounts"
  add_foreign_key "jrc_operator_bindings", "companies"
  add_foreign_key "jrc_operator_bindings", "contacts"
  add_foreign_key "jrc_operator_bindings", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_operator_operations", "conversations"
  add_foreign_key "jrc_operator_operations", "jrc_operator_bindings", column: "binding_id"
  add_foreign_key "jrc_operator_operations", "jrc_operator_operations", column: "prepared_operation_id"
  add_foreign_key "jrc_operator_operations", "messages"
  add_foreign_key "jrc_operator_operations", "users"
  add_foreign_key "jrc_projects_audit_events", "accounts"
  add_foreign_key "jrc_projects_audit_events", "users", column: "actor_id"
  add_foreign_key "jrc_projects_automation_rules", "accounts"
  add_foreign_key "jrc_projects_automation_rules", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_board_columns", "accounts"
  add_foreign_key "jrc_projects_board_columns", "jrc_projects_boards", column: "board_id"
  add_foreign_key "jrc_projects_boards", "accounts"
  add_foreign_key "jrc_projects_boards", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_budgets", "accounts"
  add_foreign_key "jrc_projects_budgets", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_capacities", "accounts"
  add_foreign_key "jrc_projects_capacities", "users"
  add_foreign_key "jrc_projects_checklist_items", "accounts"
  add_foreign_key "jrc_projects_checklist_items", "jrc_projects_tasks", column: "task_id"
  add_foreign_key "jrc_projects_custom_field_definitions", "accounts"
  add_foreign_key "jrc_projects_custom_field_definitions", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_decisions", "accounts"
  add_foreign_key "jrc_projects_decisions", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_decisions", "users", column: "owner_id"
  add_foreign_key "jrc_projects_issues", "accounts"
  add_foreign_key "jrc_projects_issues", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_issues", "users", column: "owner_id"
  add_foreign_key "jrc_projects_milestones", "accounts"
  add_foreign_key "jrc_projects_milestones", "jrc_projects_phases", column: "phase_id"
  add_foreign_key "jrc_projects_milestones", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_outbox_events", "accounts"
  add_foreign_key "jrc_projects_phases", "accounts"
  add_foreign_key "jrc_projects_phases", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_project_members", "accounts"
  add_foreign_key "jrc_projects_project_members", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_project_members", "users"
  add_foreign_key "jrc_projects_project_templates", "accounts"
  add_foreign_key "jrc_projects_projects", "accounts"
  add_foreign_key "jrc_projects_projects", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_projects_projects_company_fk"
  add_foreign_key "jrc_projects_projects", "contacts"
  add_foreign_key "jrc_projects_projects", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_projects_projects_contact_fk"
  add_foreign_key "jrc_projects_projects", "users", column: "accepted_by_id"
  add_foreign_key "jrc_projects_projects", "users", column: "owner_id"
  add_foreign_key "jrc_projects_recurrences", "accounts"
  add_foreign_key "jrc_projects_recurrences", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_risks", "accounts"
  add_foreign_key "jrc_projects_risks", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_risks", "users", column: "owner_id"
  add_foreign_key "jrc_projects_sprints", "accounts"
  add_foreign_key "jrc_projects_sprints", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_task_comments", "accounts"
  add_foreign_key "jrc_projects_task_comments", "jrc_projects_tasks", column: "task_id"
  add_foreign_key "jrc_projects_task_comments", "users"
  add_foreign_key "jrc_projects_task_dependencies", "accounts"
  add_foreign_key "jrc_projects_task_dependencies", "jrc_projects_tasks", column: "predecessor_id"
  add_foreign_key "jrc_projects_task_dependencies", "jrc_projects_tasks", column: "successor_id"
  add_foreign_key "jrc_projects_tasks", "accounts"
  add_foreign_key "jrc_projects_tasks", "jrc_projects_board_columns", column: "board_column_id"
  add_foreign_key "jrc_projects_tasks", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_tasks", "jrc_projects_tasks", column: "parent_id"
  add_foreign_key "jrc_projects_tasks", "users", column: "assignee_id"
  add_foreign_key "jrc_projects_tasks", "users", column: "created_by_id"
  add_foreign_key "jrc_projects_time_entries", "accounts"
  add_foreign_key "jrc_projects_time_entries", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_projects_time_entries", "jrc_projects_tasks", column: "task_id"
  add_foreign_key "jrc_projects_time_entries", "users"
  add_foreign_key "jrc_relationship_actions", "accounts"
  add_foreign_key "jrc_relationship_actions", "jrc_crm_activities", column: "activity_id"
  add_foreign_key "jrc_relationship_actions", "jrc_operations_queues", column: "operations_queue_id"
  add_foreign_key "jrc_relationship_actions", "jrc_operations_sla_policies", column: "operations_sla_policy_id"
  add_foreign_key "jrc_relationship_actions", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_actions", "users", column: "completed_by_id"
  add_foreign_key "jrc_relationship_actions", "users", column: "customer_confirmed_by_id"
  add_foreign_key "jrc_relationship_actions", "users", column: "owner_id"
  add_foreign_key "jrc_relationship_assignments", "accounts"
  add_foreign_key "jrc_relationship_assignments", "companies"
  add_foreign_key "jrc_relationship_assignments", "contacts"
  add_foreign_key "jrc_relationship_assignments", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_relationship_assignments", "teams"
  add_foreign_key "jrc_relationship_assignments", "users", column: "owner_id"
  add_foreign_key "jrc_relationship_batch_items", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "rel_batch_master_tenant"
  add_foreign_key "jrc_relationship_batch_items", "jrc_relationship_assignments", column: ["account_id", "assignment_id"], primary_key: ["account_id", "id"], name: "rel_batch_item_customer", on_delete: :cascade
  add_foreign_key "jrc_relationship_batch_items", "jrc_relationship_batch_reviews", column: ["account_id", "batch_review_id"], primary_key: ["account_id", "id"], name: "rel_batch_item_tenant", on_delete: :cascade
  add_foreign_key "jrc_relationship_batch_reviews", "accounts", on_delete: :cascade
  add_foreign_key "jrc_relationship_cadence_enrollments", "accounts", on_delete: :cascade
  add_foreign_key "jrc_relationship_cadence_enrollments", "jrc_relationship_assignments", column: ["account_id", "assignment_id"], primary_key: ["account_id", "id"], name: "rel_cadence_customer", on_delete: :cascade
  add_foreign_key "jrc_relationship_cadence_enrollments", "jrc_relationship_batch_reviews", column: ["account_id", "batch_review_id"], primary_key: ["account_id", "id"], name: "rel_cadence_review", on_delete: :cascade
  add_foreign_key "jrc_relationship_cadence_steps", "jrc_relationship_cadence_enrollments", column: ["account_id", "cadence_enrollment_id"], primary_key: ["account_id", "id"], name: "rel_cadence_step_tenant", on_delete: :cascade
  add_foreign_key "jrc_relationship_configuration_versions", "accounts"
  add_foreign_key "jrc_relationship_configuration_versions", "jrc_relationship_configurations", column: "configuration_id"
  add_foreign_key "jrc_relationship_configuration_versions", "users", column: "actor_id"
  add_foreign_key "jrc_relationship_configurations", "accounts"
  add_foreign_key "jrc_relationship_customer_documents", "accounts"
  add_foreign_key "jrc_relationship_customer_documents", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_customer_documents", "jrc_relationship_assignments", column: ["account_id", "assignment_id"], primary_key: ["account_id", "id"], name: "rel_document_assignment_tenant"
  add_foreign_key "jrc_relationship_customer_documents", "users", column: "responsible_id"
  add_foreign_key "jrc_relationship_document_versions", "accounts"
  add_foreign_key "jrc_relationship_document_versions", "jrc_relationship_customer_documents", column: "document_id"
  add_foreign_key "jrc_relationship_document_versions", "jrc_relationship_customer_documents", column: ["account_id", "document_id"], primary_key: ["account_id", "id"], name: "rel_document_version_tenant"
  add_foreign_key "jrc_relationship_document_versions", "users", column: "uploaded_by_id"
  add_foreign_key "jrc_relationship_expansion_signals", "accounts"
  add_foreign_key "jrc_relationship_expansion_signals", "jrc_crm_contracts", column: "source_contract_id"
  add_foreign_key "jrc_relationship_expansion_signals", "jrc_crm_deals", column: "deal_id"
  add_foreign_key "jrc_relationship_expansion_signals", "jrc_crm_products", column: "product_id"
  add_foreign_key "jrc_relationship_expansion_signals", "jrc_crm_products", column: "source_product_id"
  add_foreign_key "jrc_relationship_expansion_signals", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_expansion_signals", "users", column: "owner_id"
  add_foreign_key "jrc_relationship_handoff_cases", "accounts"
  add_foreign_key "jrc_relationship_handoff_cases", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_handoff_cases", "users", column: "decided_by_id"
  add_foreign_key "jrc_relationship_health_snapshots", "accounts"
  add_foreign_key "jrc_relationship_health_snapshots", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_health_snapshots", "users", column: "viewer_id"
  add_foreign_key "jrc_relationship_management_requests", "accounts", on_delete: :cascade
  add_foreign_key "jrc_relationship_management_requests", "jrc_crm_audit_events", column: "resolution_event_id"
  add_foreign_key "jrc_relationship_management_requests", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_management_requests", "jrc_relationship_batch_reviews", column: "batch_review_id"
  add_foreign_key "jrc_relationship_management_requests", "users", column: "analyst_id"
  add_foreign_key "jrc_relationship_management_requests", "users", column: "requester_id"
  add_foreign_key "jrc_relationship_playbook_executions", "accounts"
  add_foreign_key "jrc_relationship_playbook_executions", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_playbook_executions", "jrc_relationship_playbooks", column: "playbook_id"
  add_foreign_key "jrc_relationship_playbook_executions", "users", column: "actor_id"
  add_foreign_key "jrc_relationship_playbook_versions", "accounts"
  add_foreign_key "jrc_relationship_playbook_versions", "jrc_relationship_playbooks", column: "playbook_id"
  add_foreign_key "jrc_relationship_playbook_versions", "users", column: "actor_id"
  add_foreign_key "jrc_relationship_playbooks", "accounts"
  add_foreign_key "jrc_relationship_portfolio_group_assignments", "accounts"
  add_foreign_key "jrc_relationship_portfolio_group_assignments", "jrc_relationship_assignments", column: ["account_id", "assignment_id"], primary_key: ["account_id", "id"], name: "rel_group_customer_tenant"
  add_foreign_key "jrc_relationship_portfolio_group_assignments", "jrc_relationship_portfolio_groups", column: ["account_id", "portfolio_group_id"], primary_key: ["account_id", "id"], name: "rel_group_link_tenant"
  add_foreign_key "jrc_relationship_portfolio_groups", "account_users", column: ["account_id", "owner_id"], primary_key: ["account_id", "user_id"], name: "rel_group_owner_tenant"
  add_foreign_key "jrc_relationship_portfolio_groups", "accounts"
  add_foreign_key "jrc_relationship_portfolio_groups", "jrc_crm_business_units", column: "business_unit_id"
  add_foreign_key "jrc_relationship_portfolio_groups", "jrc_customer_taxonomies", column: "segment_id"
  add_foreign_key "jrc_relationship_portfolio_groups", "teams"
  add_foreign_key "jrc_relationship_portfolio_history_receipts", "accounts", on_delete: :cascade
  add_foreign_key "jrc_relationship_portfolio_history_receipts", "jrc_crm_audit_events", column: "audit_event_id", on_delete: :cascade
  add_foreign_key "jrc_relationship_portfolio_history_receipts", "jrc_relationship_portfolio_groups", column: "portfolio_group_id", on_delete: :restrict
  add_foreign_key "jrc_relationship_processing_runs", "accounts"
  add_foreign_key "jrc_relationship_processing_runs", "users", column: "viewer_id"
  add_foreign_key "jrc_relationship_qbrs", "accounts"
  add_foreign_key "jrc_relationship_qbrs", "contacts"
  add_foreign_key "jrc_relationship_qbrs", "jrc_crm_activities", column: "activity_id"
  add_foreign_key "jrc_relationship_qbrs", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_relationship_qbrs", "jrc_crm_products", column: "product_id"
  add_foreign_key "jrc_relationship_qbrs", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_qbrs", "users", column: "owner_id"
  add_foreign_key "jrc_relationship_renewals", "accounts"
  add_foreign_key "jrc_relationship_renewals", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_relationship_renewals", "jrc_crm_deals", column: "deal_id"
  add_foreign_key "jrc_relationship_renewals", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_renewals", "users", column: "owner_id"
  add_foreign_key "jrc_relationship_retention_coverages", "accounts", on_delete: :cascade
  add_foreign_key "jrc_relationship_retention_states", "accounts", on_delete: :cascade
  add_foreign_key "jrc_relationship_risk_cases", "accounts"
  add_foreign_key "jrc_relationship_risk_cases", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_risk_cases", "users", column: "owner_id"
  add_foreign_key "jrc_relationship_success_plans", "accounts"
  add_foreign_key "jrc_relationship_success_plans", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_relationship_success_plans", "jrc_crm_products", column: "product_id"
  add_foreign_key "jrc_relationship_success_plans", "jrc_projects_projects", column: "project_id"
  add_foreign_key "jrc_relationship_success_plans", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_success_plans", "users", column: "owner_id"
  add_foreign_key "jrc_relationship_survey_definitions", "accounts"
  add_foreign_key "jrc_relationship_survey_dispatch_decisions", "accounts"
  add_foreign_key "jrc_relationship_survey_dispatch_decisions", "jrc_relationship_survey_rules", column: "rule_id"
  add_foreign_key "jrc_relationship_survey_dispatch_decisions", "jrc_relationship_surveys", column: "survey_id"
  add_foreign_key "jrc_relationship_survey_model_drafts", "accounts"
  add_foreign_key "jrc_relationship_survey_model_drafts", "jrc_relationship_survey_definitions", column: "definition_id"
  add_foreign_key "jrc_relationship_survey_model_drafts", "jrc_service_desk_units", column: "unit_id"
  add_foreign_key "jrc_relationship_survey_model_drafts", "users", column: "creator_id"
  add_foreign_key "jrc_relationship_survey_rules", "account_users", column: "execution_member_id", on_delete: :nullify
  add_foreign_key "jrc_relationship_survey_rules", "accounts"
  add_foreign_key "jrc_relationship_survey_rules", "jrc_relationship_survey_definitions", column: "definition_id"
  add_foreign_key "jrc_relationship_survey_versions", "accounts"
  add_foreign_key "jrc_relationship_survey_versions", "users", column: "actor_id"
  add_foreign_key "jrc_relationship_surveys", "account_users", column: "execution_member_id", on_delete: :nullify
  add_foreign_key "jrc_relationship_surveys", "accounts"
  add_foreign_key "jrc_relationship_surveys", "companies"
  add_foreign_key "jrc_relationship_surveys", "contacts"
  add_foreign_key "jrc_relationship_surveys", "jrc_crm_contracts", column: "contract_id"
  add_foreign_key "jrc_relationship_surveys", "jrc_crm_products", column: "product_id"
  add_foreign_key "jrc_relationship_surveys", "jrc_relationship_assignments", column: "assignment_id"
  add_foreign_key "jrc_relationship_surveys", "jrc_relationship_survey_definitions", column: "definition_id"
  add_foreign_key "jrc_relationship_surveys", "jrc_relationship_survey_rules", column: "rule_id"
  add_foreign_key "jrc_relationship_surveys", "teams"
  add_foreign_key "jrc_relationship_surveys", "users", column: "agent_id"
  add_foreign_key "jrc_relationship_surveys", "users", column: "owner_id"
  add_foreign_key "jrc_service_desk_automation_drafts", "account_users", column: ["account_id", "account_user_id"], primary_key: ["account_id", "id"], name: "jrc_sd_draft_member"
  add_foreign_key "jrc_service_desk_automation_drafts", "accounts"
  add_foreign_key "jrc_service_desk_automation_drafts", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_draft_unit"
  add_foreign_key "jrc_service_desk_automation_publications", "jrc_service_desk_services", column: ["account_id", "unit_id", "service_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ap_service"
  add_foreign_key "jrc_service_desk_automation_publications", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "published_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ap_publisher"
  add_foreign_key "jrc_service_desk_automation_publications", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_ap_unit"
  add_foreign_key "jrc_service_desk_case_links", "jrc_service_desk_incidents", column: ["account_id", "unit_id", "incident_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_case_link_source_fk"
  add_foreign_key "jrc_service_desk_case_links", "jrc_service_desk_incidents", column: ["account_id", "unit_id", "related_incident_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_case_link_target_fk"
  add_foreign_key "jrc_service_desk_case_links", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_case_link_ticket_fk"
  add_foreign_key "jrc_service_desk_case_links", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "created_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_case_link_actor_fk"
  add_foreign_key "jrc_service_desk_case_resource_links", "articles", column: ["account_id", "article_id"], primary_key: ["account_id", "id"], name: "jrc_sd_case_resource_article", on_delete: :cascade
  add_foreign_key "jrc_service_desk_case_resource_links", "jrc_approvals_requests", column: ["account_id", "approval_request_id"], primary_key: ["account_id", "id"], name: "jrc_sd_case_resource_approval"
  add_foreign_key "jrc_service_desk_case_resource_links", "jrc_projects_tasks", column: ["account_id", "project_id", "task_id"], primary_key: ["account_id", "project_id", "id"], name: "jrc_sd_case_resource_task", on_delete: :cascade
  add_foreign_key "jrc_service_desk_case_resource_links", "jrc_service_desk_incidents", column: ["account_id", "unit_id", "incident_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_case_resource_case"
  add_foreign_key "jrc_service_desk_case_resource_links", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "created_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_case_resource_actor"
  add_foreign_key "jrc_service_desk_categories", "accounts", name: "jrc_sd_categories_account_fk"
  add_foreign_key "jrc_service_desk_categories", "jrc_service_desk_categories", column: ["account_id", "unit_id", "parent_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_category_parent_fk"
  add_foreign_key "jrc_service_desk_categories", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_categories_unit_fk"
  add_foreign_key "jrc_service_desk_clock_alert_deliveries", "account_users", column: ["account_id", "recipient_account_user_id"], primary_key: ["account_id", "id"], name: "jrc_sd_clock_alert_recipient"
  add_foreign_key "jrc_service_desk_clock_alert_deliveries", "jrc_service_desk_ticket_events", column: ["account_id", "unit_id", "ticket_id", "ticket_event_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_clock_alert_origin"
  add_foreign_key "jrc_service_desk_clock_alert_deliveries", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_clock_alert_ticket"
  add_foreign_key "jrc_service_desk_clock_alert_deliveries", "notifications", on_delete: :nullify
  add_foreign_key "jrc_service_desk_incident_entries", "jrc_service_desk_incidents", column: ["account_id", "unit_id", "incident_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_case_entry_incident_fk"
  add_foreign_key "jrc_service_desk_incident_entries", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "actor_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_case_entry_actor_fk"
  add_foreign_key "jrc_service_desk_incidents", "companies", column: ["account_id", "approval_issuer_company_id"], primary_key: ["account_id", "id"], name: "jrc_sd_problem_issuer_fk"
  add_foreign_key "jrc_service_desk_incidents", "jrc_crm_business_units", column: ["account_id", "approval_issuer_company_id", "approval_business_unit_id"], primary_key: ["account_id", "company_id", "id"], name: "jrc_sd_problem_business_unit_fk"
  add_foreign_key "jrc_service_desk_incidents", "jrc_service_desk_categories", column: ["account_id", "unit_id", "category_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_case_category_fk"
  add_foreign_key "jrc_service_desk_incidents", "jrc_service_desk_services", column: ["account_id", "unit_id", "service_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_case_service_fk"
  add_foreign_key "jrc_service_desk_incidents", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "primary_ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_incident_primary_fk"
  add_foreign_key "jrc_service_desk_incidents", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "created_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "incidents_created_by_fk"
  add_foreign_key "jrc_service_desk_incidents", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "owner_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_incident_owner_fk"
  add_foreign_key "jrc_service_desk_incidents", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_incident_unit_fk"
  add_foreign_key "jrc_service_desk_lifecycle_pauses", "accounts"
  add_foreign_key "jrc_service_desk_lifecycle_pauses", "jrc_service_desk_lifecycle_policy_versions", column: ["account_id", "unit_id", "lifecycle_policy_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_ff94180ace6ba8957c3c_fk"
  add_foreign_key "jrc_service_desk_lifecycle_pauses", "jrc_service_desk_sla_cycles", column: ["account_id", "unit_id", "ticket_id", "sla_cycle_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_lc_2eed46e90db61ccb1a49_fk"
  add_foreign_key "jrc_service_desk_lifecycle_pauses", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_244ef841e81d2d71d0c1_fk"
  add_foreign_key "jrc_service_desk_lifecycle_pauses", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "ended_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_a0322dd34d8501041c7e_fk"
  add_foreign_key "jrc_service_desk_lifecycle_pauses", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "started_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_4abfeb5e9c1e55ad9272_fk"
  add_foreign_key "jrc_service_desk_lifecycle_pauses", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_lc_e5cde32ed282f4f277d6_fk"
  add_foreign_key "jrc_service_desk_lifecycle_policies", "accounts"
  add_foreign_key "jrc_service_desk_lifecycle_policies", "jrc_service_desk_lifecycle_policy_versions", column: ["account_id", "unit_id", "id", "current_version_id"], primary_key: ["account_id", "unit_id", "lifecycle_policy_id", "id"], name: "jrc_sd_lc_current_version_fk"
  add_foreign_key "jrc_service_desk_lifecycle_policies", "jrc_service_desk_services", column: ["account_id", "unit_id", "service_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_9583cbc86336d1b68f5e_fk"
  add_foreign_key "jrc_service_desk_lifecycle_policies", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_lc_5d4b2ae138d6dcd2d563_fk"
  add_foreign_key "jrc_service_desk_lifecycle_policy_versions", "accounts"
  add_foreign_key "jrc_service_desk_lifecycle_policy_versions", "jrc_service_desk_lifecycle_policies", column: ["account_id", "unit_id", "lifecycle_policy_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_82a0f9e91538d7ad5e44_fk"
  add_foreign_key "jrc_service_desk_lifecycle_policy_versions", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "actor_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_783f21fc0d62b0dcda5d_fk"
  add_foreign_key "jrc_service_desk_lifecycle_policy_versions", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_lc_6700244cad9d84f9270b_fk"
  add_foreign_key "jrc_service_desk_lifecycle_transitions", "accounts"
  add_foreign_key "jrc_service_desk_lifecycle_transitions", "jrc_service_desk_lifecycle_policy_versions", column: ["account_id", "unit_id", "lifecycle_policy_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_1cb64e7b5fdba16b37ef_fk"
  add_foreign_key "jrc_service_desk_lifecycle_transitions", "jrc_service_desk_ticket_statuses", column: ["account_id", "unit_id", "from_status_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_6d97861e11981c6a6095_fk"
  add_foreign_key "jrc_service_desk_lifecycle_transitions", "jrc_service_desk_ticket_statuses", column: ["account_id", "unit_id", "to_status_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_d0b7f293ace9b0865991_fk"
  add_foreign_key "jrc_service_desk_lifecycle_transitions", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_cf77431d460edbc54836_fk"
  add_foreign_key "jrc_service_desk_lifecycle_transitions", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "actor_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_2975db347397ce297cec_fk"
  add_foreign_key "jrc_service_desk_lifecycle_transitions", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_lc_93886a9d959a412d8ee6_fk"
  add_foreign_key "jrc_service_desk_notification_deliveries", "contacts", column: ["account_id", "recipient_contact_id"], primary_key: ["account_id", "id"], name: "jrc_sd_notification_contact_fk"
  add_foreign_key "jrc_service_desk_notification_deliveries", "conversations", column: ["account_id", "conversation_id"], primary_key: ["account_id", "id"], name: "jrc_sd_notification_delivery_conversation_fk"
  add_foreign_key "jrc_service_desk_notification_deliveries", "jrc_service_desk_notification_deliveries", column: ["account_id", "unit_id", "ticket_id", "original_delivery_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_delivery_original_scope_fk"
  add_foreign_key "jrc_service_desk_notification_deliveries", "jrc_service_desk_notification_policy_versions", column: ["account_id", "unit_id", "notification_policy_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_notification_delivery_policy_fk"
  add_foreign_key "jrc_service_desk_notification_deliveries", "jrc_service_desk_ticket_events", column: ["account_id", "unit_id", "ticket_id", "ticket_event_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_delivery_event_scope_fk"
  add_foreign_key "jrc_service_desk_notification_deliveries", "jrc_service_desk_ticket_notes", column: ["account_id", "unit_id", "ticket_id", "ticket_note_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_notification_delivery_note_fk"
  add_foreign_key "jrc_service_desk_notification_deliveries", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "notification_deliveries_ticket_fk"
  add_foreign_key "jrc_service_desk_notification_deliveries", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "execution_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "notification_deliveries_execution_fk"
  add_foreign_key "jrc_service_desk_notification_deliveries", "messages", column: ["account_id", "conversation_id", "message_id"], primary_key: ["account_id", "conversation_id", "id"], name: "jrc_sd_notification_delivery_message_fk"
  add_foreign_key "jrc_service_desk_notification_policy_versions", "inboxes", column: ["account_id", "inbox_id"], primary_key: ["account_id", "id"], name: "jrc_sd_notification_policy_inbox_fk"
  add_foreign_key "jrc_service_desk_notification_policy_versions", "jrc_service_desk_services", column: ["account_id", "unit_id", "service_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_notification_service_fk"
  add_foreign_key "jrc_service_desk_notification_policy_versions", "jrc_service_desk_ticket_types", column: ["account_id", "unit_id", "ticket_type_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_notification_type_fk"
  add_foreign_key "jrc_service_desk_notification_policy_versions", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "published_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "notification_policy_versions_published_by_fk"
  add_foreign_key "jrc_service_desk_notification_policy_versions", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_notification_policy_unit_fk"
  add_foreign_key "jrc_service_desk_ola_clocks", "jrc_service_desk_queue_policy_versions", column: ["account_id", "unit_id", "queue_policy_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_qpv_clock_version_fk"
  add_foreign_key "jrc_service_desk_ola_clocks", "jrc_service_desk_queues", column: ["account_id", "unit_id", "queue_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ola_queue_fk"
  add_foreign_key "jrc_service_desk_ola_clocks", "jrc_service_desk_sla_snapshots", column: ["account_id", "unit_id", "ticket_id", "sla_snapshot_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_ola_snapshot_fk"
  add_foreign_key "jrc_service_desk_ola_clocks", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "ola_clocks_ticket_fk"
  add_foreign_key "jrc_service_desk_operational_resources", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_sd_r3_resource_company_fk"
  add_foreign_key "jrc_service_desk_operational_resources", "jrc_service_desk_ticket_approvals", column: ["account_id", "unit_id", "approval_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_resource_approval_fk"
  add_foreign_key "jrc_service_desk_operational_resources", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "created_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_resource_created_by_membership_id_fk"
  add_foreign_key "jrc_service_desk_operational_resources", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "owner_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_resource_owner_membership_id_fk"
  add_foreign_key "jrc_service_desk_operational_resources", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_r3_resource_unit_fk"
  add_foreign_key "jrc_service_desk_operational_rule_versions", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "published_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_rule_publisher_fk"
  add_foreign_key "jrc_service_desk_operational_rule_versions", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_rule_unit_fk"
  add_foreign_key "jrc_service_desk_operator_companies", "accounts", name: "jrc_sd_operator_companies_account_fk"
  add_foreign_key "jrc_service_desk_portal_grants", "accounts"
  add_foreign_key "jrc_service_desk_portal_grants", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_sd_pg_companies"
  add_foreign_key "jrc_service_desk_portal_grants", "contact_inboxes", column: ["contact_id", "inbox_id", "contact_inbox_id"], primary_key: ["contact_id", "inbox_id", "id"], name: "jrc_sd_pg_native_identity"
  add_foreign_key "jrc_service_desk_portal_grants", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_sd_pg_contacts"
  add_foreign_key "jrc_service_desk_portal_grants", "inboxes", column: ["account_id", "inbox_id"], primary_key: ["account_id", "id"], name: "jrc_sd_pg_inboxes"
  add_foreign_key "jrc_service_desk_portal_grants", "users"
  add_foreign_key "jrc_service_desk_portal_grants", "users", column: "granted_by_id"
  add_foreign_key "jrc_service_desk_portal_requests", "contact_inboxes", column: ["contact_id", "inbox_id", "contact_inbox_id"], primary_key: ["contact_id", "inbox_id", "id"], name: "jrc_sd_portal_identity_fk"
  add_foreign_key "jrc_service_desk_portal_requests", "contacts", column: ["account_id", "contact_id"], primary_key: ["account_id", "id"], name: "jrc_sd_portal_contact_fk"
  add_foreign_key "jrc_service_desk_portal_requests", "inboxes", column: ["account_id", "inbox_id"], primary_key: ["account_id", "id"], name: "jrc_sd_portal_inbox_fk"
  add_foreign_key "jrc_service_desk_portal_requests", "jrc_service_desk_services", column: ["account_id", "unit_id", "service_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_portal_service_fk"
  add_foreign_key "jrc_service_desk_portal_requests", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_portal_ticket_fk"
  add_foreign_key "jrc_service_desk_portal_requests", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "execution_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_portal_execution_membership_fk"
  add_foreign_key "jrc_service_desk_portal_requests", "messages", column: ["account_id", "conversation_id", "message_id"], primary_key: ["account_id", "conversation_id", "id"], name: "jrc_sd_portal_message_fk"
  add_foreign_key "jrc_service_desk_priorities", "accounts", name: "jrc_sd_priorities_account_fk"
  add_foreign_key "jrc_service_desk_priorities", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_priorities_unit_fk"
  add_foreign_key "jrc_service_desk_queue_policy_versions", "jrc_service_desk_queues", column: ["account_id", "unit_id", "queue_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_qpv_queue_fk"
  add_foreign_key "jrc_service_desk_queue_policy_versions", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "published_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_qpv_publisher_fk"
  add_foreign_key "jrc_service_desk_queues", "accounts", name: "jrc_sd_queues_account_fk"
  add_foreign_key "jrc_service_desk_queues", "jrc_service_desk_queue_policy_versions", column: ["account_id", "unit_id", "current_policy_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_qpv_current_fk"
  add_foreign_key "jrc_service_desk_queues", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_queues_unit_fk"
  add_foreign_key "jrc_service_desk_queues", "teams", column: ["account_id", "team_id"], primary_key: ["account_id", "id"], name: "jrc_sd_queue_team_fk"
  add_foreign_key "jrc_service_desk_report_exports", "account_users"
  add_foreign_key "jrc_service_desk_report_exports", "accounts"
  add_foreign_key "jrc_service_desk_report_exports", "jrc_service_desk_units", column: "unit_id"
  add_foreign_key "jrc_service_desk_resource_ticket_links", "jrc_service_desk_operational_resources", column: ["account_id", "unit_id", "operational_resource_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_resource_link_fk"
  add_foreign_key "jrc_service_desk_resource_ticket_links", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_resource_ticket_fk"
  add_foreign_key "jrc_service_desk_resource_ticket_links", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "linked_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_resource_link_actor_fk"
  add_foreign_key "jrc_service_desk_rule_executions", "jrc_service_desk_operational_rule_versions", column: ["account_id", "unit_id", "rule_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_execution_rule_fk"
  add_foreign_key "jrc_service_desk_rule_executions", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_rule_ticket_fk"
  add_foreign_key "jrc_service_desk_services", "accounts"
  add_foreign_key "jrc_service_desk_services", "inboxes", column: ["account_id", "portal_inbox_id"], primary_key: ["account_id", "id"], name: "jrc_sd_service_portal_inbox_fk"
  add_foreign_key "jrc_service_desk_services", "jrc_service_desk_categories", column: ["account_id", "unit_id", "default_category_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_service_category_fk"
  add_foreign_key "jrc_service_desk_services", "jrc_service_desk_priorities", column: ["account_id", "unit_id", "default_priority_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_service_default_priority_fk"
  add_foreign_key "jrc_service_desk_services", "jrc_service_desk_queues", column: ["account_id", "unit_id", "default_queue_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_service_default_queue_fk"
  add_foreign_key "jrc_service_desk_services", "jrc_service_desk_ticket_types", column: ["account_id", "unit_id", "default_ticket_type_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_service_type_fk"
  add_foreign_key "jrc_service_desk_services", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "default_assignee_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_service_assignee_fk"
  add_foreign_key "jrc_service_desk_services", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "portal_execution_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_service_portal_executor_fk"
  add_foreign_key "jrc_service_desk_services", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_lc_8c1eac17a78786f3d5fd_fk"
  add_foreign_key "jrc_service_desk_sla_clocks", "accounts"
  add_foreign_key "jrc_service_desk_sla_clocks", "jrc_service_desk_sla_cycles", column: ["account_id", "unit_id", "ticket_id", "sla_cycle_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_lc_6785476a9d1ed7010fcd_fk"
  add_foreign_key "jrc_service_desk_sla_clocks", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_lc_53e89155e366e94dc6ea_fk"
  add_foreign_key "jrc_service_desk_sla_cycles", "accounts"
  add_foreign_key "jrc_service_desk_sla_cycles", "jrc_service_desk_lifecycle_policy_versions", column: ["account_id", "unit_id", "lifecycle_policy_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_be09fbe5e539aae7890e_fk"
  add_foreign_key "jrc_service_desk_sla_cycles", "jrc_service_desk_sla_snapshots", column: ["account_id", "unit_id", "ticket_id", "sla_snapshot_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_lc_57795d1c18d31cc851cc_fk"
  add_foreign_key "jrc_service_desk_sla_cycles", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_ece94b547cf313d03248_fk"
  add_foreign_key "jrc_service_desk_sla_cycles", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_lc_86dbb9b833bafac0ff2c_fk"
  add_foreign_key "jrc_service_desk_sla_milestones", "accounts", name: "jrc_sd_sla_milestones_account_fk"
  add_foreign_key "jrc_service_desk_sla_milestones", "jrc_service_desk_sla_snapshots", column: ["account_id", "unit_id", "ticket_id", "sla_snapshot_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_milestone_snapshot_fk"
  add_foreign_key "jrc_service_desk_sla_milestones", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_sla_milestones_ticket_fk"
  add_foreign_key "jrc_service_desk_sla_milestones", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_sla_milestones_unit_fk"
  add_foreign_key "jrc_service_desk_sla_snapshots", "accounts", name: "jrc_sd_sla_snapshots_account_fk"
  add_foreign_key "jrc_service_desk_sla_snapshots", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_sla_snapshots_ticket_fk"
  add_foreign_key "jrc_service_desk_sla_snapshots", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_sla_snapshots_unit_fk"
  add_foreign_key "jrc_service_desk_ticket_approvals", "custom_roles", column: ["account_id", "approver_custom_role_id"], primary_key: ["account_id", "id"], name: "jrc_sd_r3_approval_custom_role_fk"
  add_foreign_key "jrc_service_desk_ticket_approvals", "jrc_service_desk_operational_rule_versions", column: ["account_id", "unit_id", "deadline_rule_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_approval_deadline_rule_fk"
  add_foreign_key "jrc_service_desk_ticket_approvals", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "ticket_approvals_ticket_fk"
  add_foreign_key "jrc_service_desk_ticket_approvals", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "approver_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "ticket_approvals_approver_fk"
  add_foreign_key "jrc_service_desk_ticket_approvals", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "decided_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_approval_decided_by_membership_id_fk"
  add_foreign_key "jrc_service_desk_ticket_approvals", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "escalated_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_approval_escalated_by_membership_id_fk"
  add_foreign_key "jrc_service_desk_ticket_approvals", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "requested_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "ticket_approvals_requested_by_fk"
  add_foreign_key "jrc_service_desk_ticket_approvals", "teams", column: ["account_id", "approver_team_id"], primary_key: ["account_id", "id"], name: "jrc_sd_r3_approval_team_fk"
  add_foreign_key "jrc_service_desk_ticket_conversations", "accounts", name: "jrc_sd_ticket_conversations_account_fk"
  add_foreign_key "jrc_service_desk_ticket_conversations", "conversations", column: ["account_id", "conversation_id"], primary_key: ["account_id", "id"], name: "jrc_sd_link_conversation_fk"
  add_foreign_key "jrc_service_desk_ticket_conversations", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_conversations_ticket_fk"
  add_foreign_key "jrc_service_desk_ticket_conversations", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "linked_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_conversation_actor_fk"
  add_foreign_key "jrc_service_desk_ticket_conversations", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_ticket_conversations_unit_fk"
  add_foreign_key "jrc_service_desk_ticket_events", "accounts", name: "jrc_sd_ticket_events_account_fk"
  add_foreign_key "jrc_service_desk_ticket_events", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_events_ticket_fk"
  add_foreign_key "jrc_service_desk_ticket_events", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "actor_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_event_actor_fk"
  add_foreign_key "jrc_service_desk_ticket_events", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_ticket_events_unit_fk"
  add_foreign_key "jrc_service_desk_ticket_events", "teams", column: ["account_id", "audience_team_id"], primary_key: ["account_id", "id"], name: "ticket_events_audience_team_fk"
  add_foreign_key "jrc_service_desk_ticket_notes", "accounts", name: "jrc_sd_ticket_notes_account_fk"
  add_foreign_key "jrc_service_desk_ticket_notes", "jrc_service_desk_ticket_notes", column: ["account_id", "unit_id", "ticket_id", "previous_note_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_note_previous_fk"
  add_foreign_key "jrc_service_desk_ticket_notes", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_notes_ticket_fk"
  add_foreign_key "jrc_service_desk_ticket_notes", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "author_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_note_author_fk"
  add_foreign_key "jrc_service_desk_ticket_notes", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_ticket_notes_unit_fk"
  add_foreign_key "jrc_service_desk_ticket_notes", "teams", column: ["account_id", "audience_team_id"], primary_key: ["account_id", "id"], name: "ticket_notes_audience_team_fk"
  add_foreign_key "jrc_service_desk_ticket_statuses", "accounts", name: "jrc_sd_ticket_statuses_account_fk"
  add_foreign_key "jrc_service_desk_ticket_statuses", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_ticket_statuses_unit_fk"
  add_foreign_key "jrc_service_desk_ticket_tasks", "jrc_service_desk_ticket_tasks", column: ["account_id", "unit_id", "ticket_id", "parent_task_id"], primary_key: ["account_id", "unit_id", "ticket_id", "id"], name: "jrc_sd_r3_task_parent_fk"
  add_foreign_key "jrc_service_desk_ticket_tasks", "jrc_service_desk_tickets", column: ["account_id", "unit_id", "ticket_id"], primary_key: ["account_id", "unit_id", "id"], name: "ticket_tasks_ticket_fk"
  add_foreign_key "jrc_service_desk_ticket_tasks", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "assignee_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "ticket_tasks_assignee_fk"
  add_foreign_key "jrc_service_desk_ticket_tasks", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "created_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "ticket_tasks_created_by_fk"
  add_foreign_key "jrc_service_desk_ticket_tasks", "teams", column: ["account_id", "audience_team_id"], primary_key: ["account_id", "id"], name: "ticket_tasks_audience_team_fk"
  add_foreign_key "jrc_service_desk_ticket_types", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_r3_type_unit_fk"
  add_foreign_key "jrc_service_desk_tickets", "accounts", name: "jrc_sd_tickets_account_fk"
  add_foreign_key "jrc_service_desk_tickets", "companies", column: ["account_id", "company_id"], primary_key: ["account_id", "id"], name: "jrc_master_jrc_service_desk_tickets_company_fk"
  add_foreign_key "jrc_service_desk_tickets", "companies", column: ["account_id", "establishment_company_id"], primary_key: ["account_id", "id"], name: "jrc_sd_establishment_account_fk"
  add_foreign_key "jrc_service_desk_tickets", "contacts", column: ["account_id", "requester_id"], primary_key: ["account_id", "id"], name: "jrc_sd_ticket_requester_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_crm_contracts", column: ["account_id", "contract_id"], primary_key: ["account_id", "id"], name: "jrc_sd_r3_ticket_contract_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_categories", column: ["account_id", "unit_id", "category_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_category_id_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_categories", column: ["account_id", "unit_id", "subcategory_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_ticket_subcategory_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_incidents", column: ["account_id", "unit_id", "incident_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_incident_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_lifecycle_policy_versions", column: ["account_id", "unit_id", "lifecycle_policy_version_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_8474edf85fdbbeae3b72_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_priorities", column: ["account_id", "unit_id", "priority_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_priority_id_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_queues", column: ["account_id", "unit_id", "queue_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_queue_id_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_services", column: ["account_id", "unit_id", "service_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_lc_494d58616d7e06366570_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_ticket_statuses", column: ["account_id", "unit_id", "status_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_status_id_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_ticket_types", column: ["account_id", "unit_id", "ticket_type_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_r3_ticket_type_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "assignee_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_assignee_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_unit_memberships", column: ["account_id", "unit_id", "created_by_membership_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_ticket_creator_fk"
  add_foreign_key "jrc_service_desk_tickets", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_tickets_unit_fk"
  add_foreign_key "jrc_service_desk_tickets", "teams", column: ["account_id", "team_id"], primary_key: ["account_id", "id"], name: "jrc_sd_ticket_team_fk"
  add_foreign_key "jrc_service_desk_unit_memberships", "account_users", column: ["account_id", "account_user_id"], primary_key: ["account_id", "id"], name: "jrc_sd_membership_account_user_fk"
  add_foreign_key "jrc_service_desk_unit_memberships", "accounts", name: "jrc_sd_unit_memberships_account_fk"
  add_foreign_key "jrc_service_desk_unit_memberships", "jrc_service_desk_queues", column: ["account_id", "unit_id", "queue_id"], primary_key: ["account_id", "unit_id", "id"], name: "jrc_sd_membership_queue_fk"
  add_foreign_key "jrc_service_desk_unit_memberships", "jrc_service_desk_units", column: ["account_id", "unit_id"], primary_key: ["account_id", "id"], name: "jrc_sd_unit_memberships_unit_fk"
  add_foreign_key "jrc_service_desk_unit_memberships", "teams", column: ["account_id", "team_id"], primary_key: ["account_id", "id"], name: "jrc_sd_membership_team_fk"
  add_foreign_key "jrc_service_desk_units", "accounts", name: "jrc_sd_units_account_fk"
  add_foreign_key "jrc_service_desk_units", "jrc_service_desk_operator_companies", column: ["account_id", "operator_company_id"], primary_key: ["account_id", "id"], name: "jrc_sd_unit_operator_fk"
  add_foreign_key "sales_activities", "accounts"
  add_foreign_key "sales_activities", "contacts"
  add_foreign_key "sales_activities", "sales_opportunities"
  add_foreign_key "sales_activities", "users", column: "owner_id"
  add_foreign_key "sales_loss_reasons", "accounts"
  add_foreign_key "sales_opportunities", "accounts"
  add_foreign_key "sales_opportunities", "contacts"
  add_foreign_key "sales_opportunities", "conversations"
  add_foreign_key "sales_opportunities", "inboxes"
  add_foreign_key "sales_opportunities", "sales_loss_reasons", column: "loss_reason_id"
  add_foreign_key "sales_opportunities", "sales_pipelines"
  add_foreign_key "sales_opportunities", "sales_stages"
  add_foreign_key "sales_opportunities", "teams"
  add_foreign_key "sales_opportunities", "users", column: "owner_id"
  add_foreign_key "sales_pipelines", "accounts"
  add_foreign_key "sales_stage_histories", "accounts"
  add_foreign_key "sales_stage_histories", "sales_opportunities"
  add_foreign_key "sales_stage_histories", "sales_stages", column: "from_stage_id"
  add_foreign_key "sales_stage_histories", "sales_stages", column: "to_stage_id"
  add_foreign_key "sales_stage_histories", "users"
  add_foreign_key "sales_stages", "accounts"
  add_foreign_key "sales_stages", "sales_pipelines"
  add_foreign_key "sip_credentials", "accounts"
  add_foreign_key "sip_credentials", "users"
  add_foreign_key "telephony_call_records", "accounts"
  add_foreign_key "telephony_integrations", "accounts"
  add_foreign_key "user_sessions", "users"
  add_foreign_key "video_conference_settings", "accounts"
  add_foreign_key "video_conference_settings", "users"
  add_foreign_key "whatsapp_calling_configurations", "accounts"
  add_foreign_key "whatsapp_retry_attempts", "accounts", on_delete: :cascade
  add_foreign_key "whatsapp_retry_attempts", "inboxes", on_delete: :cascade
  add_foreign_key "whatsapp_retry_attempts", "messages", column: "original_message_id", on_delete: :cascade
  add_foreign_key "whatsapp_retry_attempts", "messages", on_delete: :cascade
  add_foreign_key "whatsapp_retry_attempts", "users", column: "actor_id", on_delete: :nullify
  add_foreign_key "whatsapp_retry_receipts", "inboxes", on_delete: :cascade
  add_foreign_key "whatsapp_retry_receipts", "whatsapp_retry_attempts", on_delete: :cascade
  execute <<~'JRC_SCHEMA_SQL_c5f6ae8b90d9'
    ALTER TABLE "account_users" DROP CONSTRAINT "account_users_relationship_eligibility_nonnegative";
  JRC_SCHEMA_SQL_c5f6ae8b90d9

  execute <<~'JRC_SCHEMA_SQL_4e5fdcebe715'
    ALTER TABLE "account_users" ADD CONSTRAINT "account_users_relationship_eligibility_nonnegative" CHECK ((jrc_relationship_eligibility_version >= 0));
  JRC_SCHEMA_SQL_4e5fdcebe715

  execute <<~'JRC_SCHEMA_SQL_85ef22bbb014'
    ALTER TABLE "account_users" DROP CONSTRAINT "jrc_project_permissions_object";
  JRC_SCHEMA_SQL_85ef22bbb014

  execute <<~'JRC_SCHEMA_SQL_6139036a1b3d'
    ALTER TABLE "account_users" ADD CONSTRAINT "jrc_project_permissions_object" CHECK ((jsonb_typeof(jrc_projects_permissions) = 'object'::text));
  JRC_SCHEMA_SQL_6139036a1b3d

  execute <<~'JRC_SCHEMA_SQL_8d59563fc72a'
    ALTER TABLE "companies" DROP CONSTRAINT "jrc_master_not_own_parent";
  JRC_SCHEMA_SQL_8d59563fc72a

  execute <<~'JRC_SCHEMA_SQL_f9e7d8989873'
    ALTER TABLE "companies" ADD CONSTRAINT "jrc_master_not_own_parent" CHECK (((parent_company_id IS NULL) OR (parent_company_id <> id)));
  JRC_SCHEMA_SQL_f9e7d8989873

  execute <<~'JRC_SCHEMA_SQL_666128e0657c'
    ALTER TABLE "companies" DROP CONSTRAINT "jrc_master_person_kind";
  JRC_SCHEMA_SQL_666128e0657c

  execute <<~'JRC_SCHEMA_SQL_d0df6ff277f4'
    ALTER TABLE "companies" ADD CONSTRAINT "jrc_master_person_kind" CHECK (((person_kind)::text = ANY (ARRAY[('organization'::character varying)::text, ('individual'::character varying)::text])));
  JRC_SCHEMA_SQL_d0df6ff277f4

  execute <<~'JRC_SCHEMA_SQL_7de98660fdd7'
    ALTER TABLE "companies" DROP CONSTRAINT "jrc_master_relationship_type";
  JRC_SCHEMA_SQL_7de98660fdd7

  execute <<~'JRC_SCHEMA_SQL_741007a15927'
    ALTER TABLE "companies" ADD CONSTRAINT "jrc_master_relationship_type" CHECK (((relationship_type)::text = ANY (ARRAY[('prospect'::character varying)::text, ('lead'::character varying)::text, ('customer'::character varying)::text, ('former_customer'::character varying)::text, ('partner'::character varying)::text, ('supplier'::character varying)::text, ('internal'::character varying)::text, ('other'::character varying)::text])));
  JRC_SCHEMA_SQL_741007a15927

  execute <<~'JRC_SCHEMA_SQL_5dc3bdeffbe2'
    ALTER TABLE "company_addresses" DROP CONSTRAINT "jrc_master_address_type";
  JRC_SCHEMA_SQL_5dc3bdeffbe2

  execute <<~'JRC_SCHEMA_SQL_73d986a367e1'
    ALTER TABLE "company_addresses" ADD CONSTRAINT "jrc_master_address_type" CHECK (((address_type)::text = ANY (ARRAY[('tax'::character varying)::text, ('billing'::character varying)::text, ('business'::character varying)::text, ('installation'::character varying)::text, ('branch'::character varying)::text, ('other'::character varying)::text])));
  JRC_SCHEMA_SQL_73d986a367e1

  execute <<~'JRC_SCHEMA_SQL_25b276542905'
    ALTER TABLE "contact_points" DROP CONSTRAINT "jrc_master_contact_point_kind";
  JRC_SCHEMA_SQL_25b276542905

  execute <<~'JRC_SCHEMA_SQL_c0ee8209a368'
    ALTER TABLE "contact_points" ADD CONSTRAINT "jrc_master_contact_point_kind" CHECK (((kind)::text = ANY (ARRAY[('mobile'::character varying)::text, ('phone'::character varying)::text, ('whatsapp'::character varying)::text, ('whatsapp_business'::character varying)::text, ('extension'::character varying)::text, ('email'::character varying)::text, ('corporate_email'::character varying)::text, ('alternate_email'::character varying)::text])));
  JRC_SCHEMA_SQL_c0ee8209a368

  execute <<~'JRC_SCHEMA_SQL_b5176badee7c'
    ALTER TABLE "contacts" DROP CONSTRAINT "contacts_company_primary_requires_active_link";
  JRC_SCHEMA_SQL_b5176badee7c

  execute <<~'JRC_SCHEMA_SQL_c9521fedbe94'
    ALTER TABLE "contacts" ADD CONSTRAINT "contacts_company_primary_requires_active_link" CHECK (((NOT company_primary) OR ((company_id IS NOT NULL) AND ((company_contact_status)::text = 'active'::text))));
  JRC_SCHEMA_SQL_c9521fedbe94

  execute <<~'JRC_SCHEMA_SQL_7f6a3a01fb1c'
    ALTER TABLE "contacts" DROP CONSTRAINT "jrc_master_registration_status";
  JRC_SCHEMA_SQL_7f6a3a01fb1c

  execute <<~'JRC_SCHEMA_SQL_8e846e2a36c1'
    ALTER TABLE "contacts" ADD CONSTRAINT "jrc_master_registration_status" CHECK (((registration_status)::text = ANY (ARRAY[('provisional'::character varying)::text, ('registered'::character varying)::text])));
  JRC_SCHEMA_SQL_8e846e2a36c1

  execute <<~'JRC_SCHEMA_SQL_99f00d0b8425'
    ALTER TABLE "jrc_approvals_decisions" DROP CONSTRAINT "jrc_ap_decision_reason";
  JRC_SCHEMA_SQL_99f00d0b8425

  execute <<~'JRC_SCHEMA_SQL_d05dd218f5ff'
    ALTER TABLE "jrc_approvals_decisions" ADD CONSTRAINT "jrc_ap_decision_reason" CHECK ((length(TRIM(BOTH FROM reason)) > 0));
  JRC_SCHEMA_SQL_d05dd218f5ff

  execute <<~'JRC_SCHEMA_SQL_35176e4f5077'
    ALTER TABLE "jrc_approvals_decisions" DROP CONSTRAINT "jrc_ap_decision_state";
  JRC_SCHEMA_SQL_35176e4f5077

  execute <<~'JRC_SCHEMA_SQL_79d1566e6113'
    ALTER TABLE "jrc_approvals_decisions" ADD CONSTRAINT "jrc_ap_decision_state" CHECK ((((decision)::text = ANY (ARRAY[('approved'::character varying)::text, ('rejected'::character varying)::text, ('returned'::character varying)::text, ('escalated'::character varying)::text])) AND (cycle > 0)));
  JRC_SCHEMA_SQL_79d1566e6113

  execute <<~'JRC_SCHEMA_SQL_e4e6b2d88ed3'
    ALTER TABLE "jrc_approvals_delegations" DROP CONSTRAINT "jrc_ap_delegation_window";
  JRC_SCHEMA_SQL_e4e6b2d88ed3

  execute <<~'JRC_SCHEMA_SQL_7bbf75380dba'
    ALTER TABLE "jrc_approvals_delegations" ADD CONSTRAINT "jrc_ap_delegation_window" CHECK (((ends_at > starts_at) AND (principal_id <> delegate_id)));
  JRC_SCHEMA_SQL_7bbf75380dba

  execute <<~'JRC_SCHEMA_SQL_903fc349dcf5'
    ALTER TABLE "jrc_approvals_policies" DROP CONSTRAINT "jrc_ap_policies_scope";
  JRC_SCHEMA_SQL_903fc349dcf5

  execute <<~'JRC_SCHEMA_SQL_ec0cbf66a242'
    ALTER TABLE "jrc_approvals_policies" ADD CONSTRAINT "jrc_ap_policies_scope" CHECK (((business_unit_id IS NULL) OR (issuer_company_id IS NOT NULL)));
  JRC_SCHEMA_SQL_ec0cbf66a242

  execute <<~'JRC_SCHEMA_SQL_53e028d0122f'
    ALTER TABLE "jrc_approvals_policies" DROP CONSTRAINT "jrc_ap_policy_state";
  JRC_SCHEMA_SQL_53e028d0122f

  execute <<~'JRC_SCHEMA_SQL_22aa15f5b94d'
    ALTER TABLE "jrc_approvals_policies" ADD CONSTRAINT "jrc_ap_policy_state" CHECK (((state)::text = ANY (ARRAY[('draft'::character varying)::text, ('validated'::character varying)::text, ('published'::character varying)::text, ('retired'::character varying)::text])));
  JRC_SCHEMA_SQL_22aa15f5b94d

  execute <<~'JRC_SCHEMA_SQL_2161a33bf6f1'
    ALTER TABLE "jrc_approvals_policy_versions" DROP CONSTRAINT "jrc_ap_version_positive";
  JRC_SCHEMA_SQL_2161a33bf6f1

  execute <<~'JRC_SCHEMA_SQL_7a2e877796f6'
    ALTER TABLE "jrc_approvals_policy_versions" ADD CONSTRAINT "jrc_ap_version_positive" CHECK ((version > 0));
  JRC_SCHEMA_SQL_7a2e877796f6

  execute <<~'JRC_SCHEMA_SQL_47f747d7eeb8'
    ALTER TABLE "jrc_approvals_requests" DROP CONSTRAINT "jrc_ap_request_state";
  JRC_SCHEMA_SQL_47f747d7eeb8

  execute <<~'JRC_SCHEMA_SQL_39a6220d6743'
    ALTER TABLE "jrc_approvals_requests" ADD CONSTRAINT "jrc_ap_request_state" CHECK ((((state)::text = ANY (ARRAY[('pending'::character varying)::text, ('approved'::character varying)::text, ('rejected'::character varying)::text, ('returned'::character varying)::text, ('escalated'::character varying)::text, ('expired'::character varying)::text, ('canceled'::character varying)::text, ('stale'::character varying)::text])) AND (cycle > 0)));
  JRC_SCHEMA_SQL_39a6220d6743

  execute <<~'JRC_SCHEMA_SQL_1ab010717e6e'
    ALTER TABLE "jrc_approvals_requests" DROP CONSTRAINT "jrc_ap_requests_scope";
  JRC_SCHEMA_SQL_1ab010717e6e

  execute <<~'JRC_SCHEMA_SQL_a15b3c0529f6'
    ALTER TABLE "jrc_approvals_requests" ADD CONSTRAINT "jrc_ap_requests_scope" CHECK (((business_unit_id IS NULL) OR (issuer_company_id IS NOT NULL)));
  JRC_SCHEMA_SQL_a15b3c0529f6

  execute <<~'JRC_SCHEMA_SQL_4eabfd4d2b6a'
    ALTER TABLE "jrc_backoffice_authority_proposals" DROP CONSTRAINT "bo_authority_proposal_positive";
  JRC_SCHEMA_SQL_4eabfd4d2b6a

  execute <<~'JRC_SCHEMA_SQL_540b1b5c80a1'
    ALTER TABLE "jrc_backoffice_authority_proposals" ADD CONSTRAINT "bo_authority_proposal_positive" CHECK ((revision > 0));
  JRC_SCHEMA_SQL_540b1b5c80a1

  execute <<~'JRC_SCHEMA_SQL_982754c39de7'
    ALTER TABLE "jrc_backoffice_contract_versions" DROP CONSTRAINT "bo_contract_version_positive";
  JRC_SCHEMA_SQL_982754c39de7

  execute <<~'JRC_SCHEMA_SQL_e9913913177f'
    ALTER TABLE "jrc_backoffice_contract_versions" ADD CONSTRAINT "bo_contract_version_positive" CHECK (((number > 0) AND (source_format_version > 0)));
  JRC_SCHEMA_SQL_e9913913177f

  execute <<~'JRC_SCHEMA_SQL_47fc5968e50d'
    ALTER TABLE "jrc_backoffice_document_decisions" DROP CONSTRAINT "bo_document_validity_pair";
  JRC_SCHEMA_SQL_47fc5968e50d

  execute <<~'JRC_SCHEMA_SQL_6f6c28ffe440'
    ALTER TABLE "jrc_backoffice_document_decisions" ADD CONSTRAINT "bo_document_validity_pair" CHECK ((((expires_on IS NULL) AND (validity_timezone IS NULL)) OR ((expires_on IS NOT NULL) AND ((expires_on >= '0001-01-01'::date) AND (expires_on <= '9999-12-31'::date)) AND (validity_timezone IS NOT NULL) AND ((char_length((validity_timezone)::text) >= 1) AND (char_length((validity_timezone)::text) <= 100)))));
  JRC_SCHEMA_SQL_6f6c28ffe440

  execute <<~'JRC_SCHEMA_SQL_1239956ec2c7'
    ALTER TABLE "jrc_backoffice_document_scans" DROP CONSTRAINT "bo_document_scan_clean";
  JRC_SCHEMA_SQL_1239956ec2c7

  execute <<~'JRC_SCHEMA_SQL_6a75a5d5cc94'
    ALTER TABLE "jrc_backoffice_document_scans" ADD CONSTRAINT "bo_document_scan_clean" CHECK ((((state)::text <> 'clean'::text) OR ((observed_sha256 IS NOT NULL) AND ((observed_sha256)::text = (expected_sha256)::text))));
  JRC_SCHEMA_SQL_6a75a5d5cc94

  execute <<~'JRC_SCHEMA_SQL_64b110cfa8f2'
    ALTER TABLE "jrc_backoffice_document_scans" DROP CONSTRAINT "bo_document_scan_state";
  JRC_SCHEMA_SQL_64b110cfa8f2

  execute <<~'JRC_SCHEMA_SQL_14047c12f0cf'
    ALTER TABLE "jrc_backoffice_document_scans" ADD CONSTRAINT "bo_document_scan_state" CHECK (((attempt > 0) AND ((state)::text = ANY (ARRAY[('clean'::character varying)::text, ('infected'::character varying)::text, ('unavailable'::character varying)::text, ('checksum_mismatch'::character varying)::text]))));
  JRC_SCHEMA_SQL_14047c12f0cf

  execute <<~'JRC_SCHEMA_SQL_89266eca31eb'
    ALTER TABLE "jrc_backoffice_document_versions" DROP CONSTRAINT "backoffice_document_positive_version";
  JRC_SCHEMA_SQL_89266eca31eb

  execute <<~'JRC_SCHEMA_SQL_4e8f64428c52'
    ALTER TABLE "jrc_backoffice_document_versions" ADD CONSTRAINT "backoffice_document_positive_version" CHECK ((version > 0));
  JRC_SCHEMA_SQL_4e8f64428c52

  execute <<~'JRC_SCHEMA_SQL_d0ce3edb0c33'
    ALTER TABLE "jrc_backoffice_requirement_plans" DROP CONSTRAINT "bo_req_plan_shape";
  JRC_SCHEMA_SQL_d0ce3edb0c33

  execute <<~'JRC_SCHEMA_SQL_8c81131a718a'
    ALTER TABLE "jrc_backoffice_requirement_plans" ADD CONSTRAINT "bo_req_plan_shape" CHECK (((version > 0) AND (jsonb_typeof(entries) = 'array'::text) AND (jsonb_array_length(entries) <= 100) AND (jsonb_typeof(source_facts) = 'object'::text)));
  JRC_SCHEMA_SQL_8c81131a718a

  execute <<~'JRC_SCHEMA_SQL_36a4080c017d'
    ALTER TABLE "jrc_backoffice_requirement_responses" DROP CONSTRAINT "bo_req_response_shape";
  JRC_SCHEMA_SQL_36a4080c017d

  execute <<~'JRC_SCHEMA_SQL_008414cddea2'
    ALTER TABLE "jrc_backoffice_requirement_responses" ADD CONSTRAINT "bo_req_response_shape" CHECK (((revision > 0) AND (jsonb_typeof(payload) = 'object'::text)));
  JRC_SCHEMA_SQL_008414cddea2

  execute <<~'JRC_SCHEMA_SQL_bc0915ebdfb9'
    ALTER TABLE "jrc_backoffice_requirement_rules" DROP CONSTRAINT "bo_req_rule_object";
  JRC_SCHEMA_SQL_bc0915ebdfb9

  execute <<~'JRC_SCHEMA_SQL_a2e61223ddb3'
    ALTER TABLE "jrc_backoffice_requirement_rules" ADD CONSTRAINT "bo_req_rule_object" CHECK ((jsonb_typeof(definition) = 'object'::text));
  JRC_SCHEMA_SQL_a2e61223ddb3

  execute <<~'JRC_SCHEMA_SQL_efbf722e4000'
    ALTER TABLE "jrc_backoffice_requirement_rules" DROP CONSTRAINT "bo_req_rule_state";
  JRC_SCHEMA_SQL_efbf722e4000

  execute <<~'JRC_SCHEMA_SQL_28706137d83d'
    ALTER TABLE "jrc_backoffice_requirement_rules" ADD CONSTRAINT "bo_req_rule_state" CHECK (((version > 0) AND ((state)::text = ANY (ARRAY[('active'::character varying)::text, ('archived'::character varying)::text]))));
  JRC_SCHEMA_SQL_28706137d83d

  execute <<~'JRC_SCHEMA_SQL_98bb439c227c'
    ALTER TABLE "jrc_backoffice_signature_delivery_events" DROP CONSTRAINT "bo_delivery_confirmed_requires_envelope";
  JRC_SCHEMA_SQL_98bb439c227c

  execute <<~'JRC_SCHEMA_SQL_5c8e4b7aa43e'
    ALTER TABLE "jrc_backoffice_signature_delivery_events" ADD CONSTRAINT "bo_delivery_confirmed_requires_envelope" CHECK ((((kind)::text = 'send_confirmed'::text) = (external_id IS NOT NULL)));
  JRC_SCHEMA_SQL_5c8e4b7aa43e

  execute <<~'JRC_SCHEMA_SQL_ebaa74f22ff1'
    ALTER TABLE "jrc_backoffice_signature_delivery_events" DROP CONSTRAINT "bo_delivery_event_kind";
  JRC_SCHEMA_SQL_ebaa74f22ff1

  execute <<~'JRC_SCHEMA_SQL_8d340f139a99'
    ALTER TABLE "jrc_backoffice_signature_delivery_events" ADD CONSTRAINT "bo_delivery_event_kind" CHECK (((kind)::text = ANY (ARRAY[('prepared'::character varying)::text, ('dispatch_started'::character varying)::text, ('send_confirmed'::character varying)::text, ('send_uncertain'::character varying)::text, ('send_rejected'::character varying)::text, ('sender_blocked'::character varying)::text, ('canceled_before_send'::character varying)::text, ('completion_reported'::character varying)::text, ('envelope_canceled'::character varying)::text, ('envelope_declined'::character varying)::text, ('reconciliation_started'::character varying)::text, ('reconciliation_finished'::character varying)::text])));
  JRC_SCHEMA_SQL_8d340f139a99

  execute <<~'JRC_SCHEMA_SQL_a4a02a10a547'
    ALTER TABLE "jrc_backoffice_signature_integrations" DROP CONSTRAINT "bo_signature_environment";
  JRC_SCHEMA_SQL_a4a02a10a547

  execute <<~'JRC_SCHEMA_SQL_3b9b01b97800'
    ALTER TABLE "jrc_backoffice_signature_integrations" ADD CONSTRAINT "bo_signature_environment" CHECK (((environment)::text = ANY (ARRAY[('demo'::character varying)::text, ('production'::character varying)::text])));
  JRC_SCHEMA_SQL_3b9b01b97800

  execute <<~'JRC_SCHEMA_SQL_9d344639b094'
    ALTER TABLE "jrc_backoffice_signature_integrations" DROP CONSTRAINT "bo_signature_revision";
  JRC_SCHEMA_SQL_9d344639b094

  execute <<~'JRC_SCHEMA_SQL_b01201355423'
    ALTER TABLE "jrc_backoffice_signature_integrations" ADD CONSTRAINT "bo_signature_revision" CHECK ((revision > 0));
  JRC_SCHEMA_SQL_b01201355423

  execute <<~'JRC_SCHEMA_SQL_aa0bf3120d05'
    ALTER TABLE "jrc_backoffice_signature_notifications" DROP CONSTRAINT "bo_signature_notification_state";
  JRC_SCHEMA_SQL_aa0bf3120d05

  execute <<~'JRC_SCHEMA_SQL_26f69448874c'
    ALTER TABLE "jrc_backoffice_signature_notifications" ADD CONSTRAINT "bo_signature_notification_state" CHECK (((state)::text = ANY (ARRAY[('received'::character varying)::text, ('processed'::character varying)::text, ('ignored'::character varying)::text, ('failed'::character varying)::text])));
  JRC_SCHEMA_SQL_26f69448874c

  execute <<~'JRC_SCHEMA_SQL_6a62fd96317d'
    ALTER TABLE "jrc_backoffice_signer_rosters" DROP CONSTRAINT "bo_signer_roster_modes";
  JRC_SCHEMA_SQL_6a62fd96317d

  execute <<~'JRC_SCHEMA_SQL_b9c965db841d'
    ALTER TABLE "jrc_backoffice_signer_rosters" ADD CONSTRAINT "bo_signer_roster_modes" CHECK (((revision > 0) AND ((customer_mode)::text = ANY (ARRAY[('single'::character varying)::text, ('joint'::character varying)::text])) AND ((issuer_mode)::text = ANY (ARRAY[('single'::character varying)::text, ('joint'::character varying)::text]))));
  JRC_SCHEMA_SQL_b9c965db841d

  execute <<~'JRC_SCHEMA_SQL_e1bdc55800f5'
    ALTER TABLE "jrc_broker_history_media" DROP CONSTRAINT "jrc_history_media_attachment";
  JRC_SCHEMA_SQL_e1bdc55800f5

  execute <<~'JRC_SCHEMA_SQL_977332105567'
    ALTER TABLE "jrc_broker_history_media" ADD CONSTRAINT "jrc_history_media_attachment" CHECK (((((state)::text = ANY (ARRAY[('RESERVED'::character varying)::text, ('STORED'::character varying)::text])) AND (message_id IS NULL) AND (receipt_id IS NULL)) OR (((state)::text = ANY (ARRAY[('ATTACH_PENDING'::character varying)::text, ('READY'::character varying)::text])) AND (message_id IS NOT NULL) AND (receipt_id IS NOT NULL))));
  JRC_SCHEMA_SQL_977332105567

  execute <<~'JRC_SCHEMA_SQL_4fa2916d9850'
    ALTER TABLE "jrc_broker_history_media" DROP CONSTRAINT "jrc_history_media_descriptor";
  JRC_SCHEMA_SQL_4fa2916d9850

  execute <<~'JRC_SCHEMA_SQL_cffbea35a69d'
    ALTER TABLE "jrc_broker_history_media" ADD CONSTRAINT "jrc_history_media_descriptor" CHECK ((((descriptor_hash)::text ~ '^[a-f0-9]{64}$'::text) AND (destination_revision > 0) AND (attempts >= 0)));
  JRC_SCHEMA_SQL_cffbea35a69d

  execute <<~'JRC_SCHEMA_SQL_775c7b1cc61a'
    ALTER TABLE "jrc_broker_history_media" DROP CONSTRAINT "jrc_history_media_state";
  JRC_SCHEMA_SQL_775c7b1cc61a

  execute <<~'JRC_SCHEMA_SQL_caeb91269f8c'
    ALTER TABLE "jrc_broker_history_media" ADD CONSTRAINT "jrc_history_media_state" CHECK (((state)::text = ANY (ARRAY[('RESERVED'::character varying)::text, ('STORED'::character varying)::text, ('ATTACH_PENDING'::character varying)::text, ('READY'::character varying)::text])));
  JRC_SCHEMA_SQL_caeb91269f8c

  execute <<~'JRC_SCHEMA_SQL_0a7b6c2a9be8'
    ALTER TABLE "jrc_broker_history_media" DROP CONSTRAINT "jrc_history_media_token_fence";
  JRC_SCHEMA_SQL_0a7b6c2a9be8

  execute <<~'JRC_SCHEMA_SQL_4de66d55bcda'
    ALTER TABLE "jrc_broker_history_media" ADD CONSTRAINT "jrc_history_media_token_fence" CHECK (((access_token_sha256)::text ~ '^[a-f0-9]{64}$'::text));
  JRC_SCHEMA_SQL_4de66d55bcda

  execute <<~'JRC_SCHEMA_SQL_c08448f780b8'
    ALTER TABLE "jrc_broker_history_receipts" DROP CONSTRAINT "jrc_broker_history_hash";
  JRC_SCHEMA_SQL_c08448f780b8

  execute <<~'JRC_SCHEMA_SQL_ab1010c650eb'
    ALTER TABLE "jrc_broker_history_receipts" ADD CONSTRAINT "jrc_broker_history_hash" CHECK (((request_hash)::text ~ '^[a-f0-9]{64}$'::text));
  JRC_SCHEMA_SQL_ab1010c650eb

  execute <<~'JRC_SCHEMA_SQL_ac857d03d1bb'
    ALTER TABLE "jrc_broker_history_receipts" DROP CONSTRAINT "jrc_broker_history_receipt_kind";
  JRC_SCHEMA_SQL_ac857d03d1bb

  execute <<~'JRC_SCHEMA_SQL_6b79a4b9ea7f'
    ALTER TABLE "jrc_broker_history_receipts" ADD CONSTRAINT "jrc_broker_history_receipt_kind" CHECK (((((record_kind)::text = 'CHAT'::text) AND (message_id IS NULL)) OR (((record_kind)::text = 'MESSAGE'::text) AND (message_id IS NOT NULL))));
  JRC_SCHEMA_SQL_6b79a4b9ea7f

  execute <<~'JRC_SCHEMA_SQL_1bd69d0a93ee'
    ALTER TABLE "jrc_broker_integrations" DROP CONSTRAINT "jrc_broker_revision_positive";
  JRC_SCHEMA_SQL_1bd69d0a93ee

  execute <<~'JRC_SCHEMA_SQL_a730acfcff45'
    ALTER TABLE "jrc_broker_integrations" ADD CONSTRAINT "jrc_broker_revision_positive" CHECK ((destination_revision > 0));
  JRC_SCHEMA_SQL_a730acfcff45

  execute <<~'JRC_SCHEMA_SQL_40346926996a'
    ALTER TABLE "jrc_broker_webhook_obligations" DROP CONSTRAINT "jrc_broker_obligation_state";
  JRC_SCHEMA_SQL_40346926996a

  execute <<~'JRC_SCHEMA_SQL_b3b7632ca0da'
    ALTER TABLE "jrc_broker_webhook_obligations" ADD CONSTRAINT "jrc_broker_obligation_state" CHECK ((((state)::text = ANY (ARRAY[('pending'::character varying)::text, ('running'::character varying)::text, ('delivered'::character varying)::text, ('rejected'::character varying)::text, ('failed'::character varying)::text])) AND (attempts >= 0)));
  JRC_SCHEMA_SQL_b3b7632ca0da

  execute <<~'JRC_SCHEMA_SQL_c7bab35b6b32'
    ALTER TABLE "jrc_contact_center_access_grants" DROP CONSTRAINT "cc_access_allowed_known";
  JRC_SCHEMA_SQL_c7bab35b6b32

  execute <<~'JRC_SCHEMA_SQL_ddd4715187c7'
    ALTER TABLE "jrc_contact_center_access_grants" ADD CONSTRAINT "cc_access_allowed_known" CHECK ((allowed <@ ARRAY['jrc_contact_center_view'::text, 'jrc_contact_center_operate'::text, 'jrc_contact_center_supervise'::text, 'jrc_contact_center_configure'::text, 'jrc_contact_center_reports'::text, 'jrc_contact_center_administer'::text, 'jrc_contact_center_monitor'::text, 'jrc_contact_center_recordings_view'::text, 'jrc_contact_center_recordings_listen'::text, 'jrc_contact_center_recordings_download'::text, 'jrc_contact_center_publish'::text, 'jrc_contact_center_approve'::text, 'jrc_contact_center_audit'::text, 'jrc_contact_center_quality_review'::text, 'jrc_contact_center_recordings_share'::text]));
  JRC_SCHEMA_SQL_ddd4715187c7

  execute <<~'JRC_SCHEMA_SQL_80e5f68b880f'
    ALTER TABLE "jrc_contact_center_access_grants" DROP CONSTRAINT "cc_access_denied_known";
  JRC_SCHEMA_SQL_80e5f68b880f

  execute <<~'JRC_SCHEMA_SQL_9f784dfc476c'
    ALTER TABLE "jrc_contact_center_access_grants" ADD CONSTRAINT "cc_access_denied_known" CHECK ((denied <@ ARRAY['jrc_contact_center_view'::text, 'jrc_contact_center_operate'::text, 'jrc_contact_center_supervise'::text, 'jrc_contact_center_configure'::text, 'jrc_contact_center_reports'::text, 'jrc_contact_center_administer'::text, 'jrc_contact_center_monitor'::text, 'jrc_contact_center_recordings_view'::text, 'jrc_contact_center_recordings_listen'::text, 'jrc_contact_center_recordings_download'::text, 'jrc_contact_center_publish'::text, 'jrc_contact_center_approve'::text, 'jrc_contact_center_audit'::text, 'jrc_contact_center_quality_review'::text, 'jrc_contact_center_recordings_share'::text]));
  JRC_SCHEMA_SQL_9f784dfc476c

  execute <<~'JRC_SCHEMA_SQL_11edd8a2592c'
    ALTER TABLE "jrc_contact_center_access_grants" DROP CONSTRAINT "cc_access_one_subject";
  JRC_SCHEMA_SQL_11edd8a2592c

  execute <<~'JRC_SCHEMA_SQL_2fc7845a1577'
    ALTER TABLE "jrc_contact_center_access_grants" ADD CONSTRAINT "cc_access_one_subject" CHECK (((account_user_id IS NULL) <> (team_id IS NULL)));
  JRC_SCHEMA_SQL_2fc7845a1577

  execute <<~'JRC_SCHEMA_SQL_76f4b4969922'
    ALTER TABLE "jrc_contact_center_access_grants" DROP CONSTRAINT "cc_access_team_allow_only";
  JRC_SCHEMA_SQL_76f4b4969922

  execute <<~'JRC_SCHEMA_SQL_4ef4e66c7ede'
    ALTER TABLE "jrc_contact_center_access_grants" ADD CONSTRAINT "cc_access_team_allow_only" CHECK (((team_id IS NULL) OR ((NOT eligible) AND (denied = '{}'::text[]))));
  JRC_SCHEMA_SQL_4ef4e66c7ede

  execute <<~'JRC_SCHEMA_SQL_ad665d040901'
    ALTER TABLE "jrc_contact_center_acw_form_templates" DROP CONSTRAINT "cc_acw_form_scope_object";
  JRC_SCHEMA_SQL_ad665d040901

  execute <<~'JRC_SCHEMA_SQL_2bc2deee456a'
    ALTER TABLE "jrc_contact_center_acw_form_templates" ADD CONSTRAINT "cc_acw_form_scope_object" CHECK ((jsonb_typeof(scope_snapshot) = 'object'::text));
  JRC_SCHEMA_SQL_2bc2deee456a

  execute <<~'JRC_SCHEMA_SQL_e420ed7e2785'
    ALTER TABLE "jrc_contact_center_acw_form_versions" DROP CONSTRAINT "cc_acw_form_definition_object";
  JRC_SCHEMA_SQL_e420ed7e2785

  execute <<~'JRC_SCHEMA_SQL_529e11be66d4'
    ALTER TABLE "jrc_contact_center_acw_form_versions" ADD CONSTRAINT "cc_acw_form_definition_object" CHECK (((jsonb_typeof(definition) = 'object'::text) AND (octet_length((definition)::text) <= 270336) AND (definition ? 'fields'::text) AND (jsonb_typeof((definition -> 'fields'::text)) = 'array'::text) AND ((jsonb_array_length((definition -> 'fields'::text)) >= 1) AND (jsonb_array_length((definition -> 'fields'::text)) <= 50)) AND ((definition - 'fields'::text) = '{}'::jsonb)));
  JRC_SCHEMA_SQL_529e11be66d4

  execute <<~'JRC_SCHEMA_SQL_d5aaeb424b47'
    ALTER TABLE "jrc_contact_center_acw_form_versions" DROP CONSTRAINT "cc_acw_form_version_digest";
  JRC_SCHEMA_SQL_d5aaeb424b47

  execute <<~'JRC_SCHEMA_SQL_1c8c816367b0'
    ALTER TABLE "jrc_contact_center_acw_form_versions" ADD CONSTRAINT "cc_acw_form_version_digest" CHECK (((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text));
  JRC_SCHEMA_SQL_1c8c816367b0

  execute <<~'JRC_SCHEMA_SQL_37ce8bb45c28'
    ALTER TABLE "jrc_contact_center_acw_form_versions" DROP CONSTRAINT "cc_acw_form_version_state";
  JRC_SCHEMA_SQL_37ce8bb45c28

  execute <<~'JRC_SCHEMA_SQL_b5ca75cbd171'
    ALTER TABLE "jrc_contact_center_acw_form_versions" ADD CONSTRAINT "cc_acw_form_version_state" CHECK (((revision > 0) AND (btrim((name)::text) <> ''::text) AND ((status)::text = ANY (ARRAY['active'::text, 'archived'::text]))));
  JRC_SCHEMA_SQL_b5ca75cbd171

  execute <<~'JRC_SCHEMA_SQL_7d8e7fc7adb6'
    ALTER TABLE "jrc_contact_center_agent_state_events" DROP CONSTRAINT "jrc_cc_agent_state";
  JRC_SCHEMA_SQL_7d8e7fc7adb6

  execute <<~'JRC_SCHEMA_SQL_8f8e06390a0d'
    ALTER TABLE "jrc_contact_center_agent_state_events" ADD CONSTRAINT "jrc_cc_agent_state" CHECK (((state)::text = ANY (ARRAY[('offline'::character varying)::text, ('available'::character varying)::text, ('busy'::character varying)::text, ('ringing'::character varying)::text, ('in_call'::character varying)::text, ('acw'::character varying)::text, ('paused'::character varying)::text, ('unavailable'::character varying)::text])));
  JRC_SCHEMA_SQL_8f8e06390a0d

  execute <<~'JRC_SCHEMA_SQL_dabad85f083f'
    ALTER TABLE "jrc_contact_center_audio_assets" DROP CONSTRAINT "cc_audio_asset_description";
  JRC_SCHEMA_SQL_dabad85f083f

  execute <<~'JRC_SCHEMA_SQL_90e8cd2669f2'
    ALTER TABLE "jrc_contact_center_audio_assets" ADD CONSTRAINT "cc_audio_asset_description" CHECK (((description IS NULL) OR (length(description) <= 1000)));
  JRC_SCHEMA_SQL_90e8cd2669f2

  execute <<~'JRC_SCHEMA_SQL_28e828edb87b'
    ALTER TABLE "jrc_contact_center_audio_assets" DROP CONSTRAINT "cc_audio_asset_name";
  JRC_SCHEMA_SQL_28e828edb87b

  execute <<~'JRC_SCHEMA_SQL_301074ff7b40'
    ALTER TABLE "jrc_contact_center_audio_assets" ADD CONSTRAINT "cc_audio_asset_name" CHECK (((length(btrim((name)::text)) > 0) AND ((name)::text = btrim((name)::text))));
  JRC_SCHEMA_SQL_301074ff7b40

  execute <<~'JRC_SCHEMA_SQL_06b767551ac6'
    ALTER TABLE "jrc_contact_center_audio_assets" DROP CONSTRAINT "cc_audio_asset_revision";
  JRC_SCHEMA_SQL_06b767551ac6

  execute <<~'JRC_SCHEMA_SQL_3037c51e0fc9'
    ALTER TABLE "jrc_contact_center_audio_assets" ADD CONSTRAINT "cc_audio_asset_revision" CHECK ((lock_version >= 0));
  JRC_SCHEMA_SQL_3037c51e0fc9

  execute <<~'JRC_SCHEMA_SQL_714b5beee482'
    ALTER TABLE "jrc_contact_center_audio_folders" DROP CONSTRAINT "cc_audio_folder_name";
  JRC_SCHEMA_SQL_714b5beee482

  execute <<~'JRC_SCHEMA_SQL_7f413ce93f02'
    ALTER TABLE "jrc_contact_center_audio_folders" ADD CONSTRAINT "cc_audio_folder_name" CHECK (((length(btrim((name)::text)) > 0) AND ((name)::text = btrim((name)::text))));
  JRC_SCHEMA_SQL_7f413ce93f02

  execute <<~'JRC_SCHEMA_SQL_d587321ed331'
    ALTER TABLE "jrc_contact_center_audio_folders" DROP CONSTRAINT "cc_audio_folder_not_self";
  JRC_SCHEMA_SQL_d587321ed331

  execute <<~'JRC_SCHEMA_SQL_8c746c774994'
    ALTER TABLE "jrc_contact_center_audio_folders" ADD CONSTRAINT "cc_audio_folder_not_self" CHECK (((parent_id IS NULL) OR (parent_id <> id)));
  JRC_SCHEMA_SQL_8c746c774994

  execute <<~'JRC_SCHEMA_SQL_ac94e3038d6a'
    ALTER TABLE "jrc_contact_center_audio_folders" DROP CONSTRAINT "cc_audio_folder_revision";
  JRC_SCHEMA_SQL_ac94e3038d6a

  execute <<~'JRC_SCHEMA_SQL_f68d5f0096e6'
    ALTER TABLE "jrc_contact_center_audio_folders" ADD CONSTRAINT "cc_audio_folder_revision" CHECK ((lock_version >= 0));
  JRC_SCHEMA_SQL_f68d5f0096e6

  execute <<~'JRC_SCHEMA_SQL_cc703978e3e0'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_adapter";
  JRC_SCHEMA_SQL_cc703978e3e0

  execute <<~'JRC_SCHEMA_SQL_7ae2ae2bbc0d'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_adapter" CHECK (((scanner_adapter)::text = 'clamav-instream-v1'::text));
  JRC_SCHEMA_SQL_7ae2ae2bbc0d

  execute <<~'JRC_SCHEMA_SQL_c5f77106ad05'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_attempt";
  JRC_SCHEMA_SQL_c5f77106ad05

  execute <<~'JRC_SCHEMA_SQL_3c6927aa9492'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_attempt" CHECK ((attempt > 0));
  JRC_SCHEMA_SQL_3c6927aa9492

  execute <<~'JRC_SCHEMA_SQL_d3393c0ccb4b'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_clean_sha";
  JRC_SCHEMA_SQL_d3393c0ccb4b

  execute <<~'JRC_SCHEMA_SQL_6b90859b1508'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_clean_sha" CHECK ((((state)::text <> 'clean'::text) OR ((observed_sha256 IS NOT NULL) AND ((observed_sha256)::text = (expected_sha256)::text))));
  JRC_SCHEMA_SQL_6b90859b1508

  execute <<~'JRC_SCHEMA_SQL_fc683ab37a9c'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_idempotency";
  JRC_SCHEMA_SQL_fc683ab37a9c

  execute <<~'JRC_SCHEMA_SQL_69347a202dae'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_idempotency" CHECK (((idempotency_key)::text ~ '^[A-Za-z0-9_-]{16,100}$'::text));
  JRC_SCHEMA_SQL_69347a202dae

  execute <<~'JRC_SCHEMA_SQL_f5c4db135690'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_metadata_object";
  JRC_SCHEMA_SQL_f5c4db135690

  execute <<~'JRC_SCHEMA_SQL_2fb68b47eead'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_metadata_object" CHECK ((jsonb_typeof(metadata) = 'object'::text));
  JRC_SCHEMA_SQL_2fb68b47eead

  execute <<~'JRC_SCHEMA_SQL_5d87de9fec72'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_metadata_state";
  JRC_SCHEMA_SQL_5d87de9fec72

  execute <<~'JRC_SCHEMA_SQL_2952cadb513a'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_metadata_state" CHECK ((((probe_state)::text = 'valid'::text) OR ((metadata = '{}'::jsonb) AND (decoder_version IS NULL))));
  JRC_SCHEMA_SQL_2952cadb513a

  execute <<~'JRC_SCHEMA_SQL_4fdbbb0972dd'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_observed_sha";
  JRC_SCHEMA_SQL_4fdbbb0972dd

  execute <<~'JRC_SCHEMA_SQL_245fdfaf7ac3'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_observed_sha" CHECK (((observed_sha256 IS NULL) OR ((observed_sha256)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_245fdfaf7ac3

  execute <<~'JRC_SCHEMA_SQL_5c11c1d417eb'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_probe_requires_scan";
  JRC_SCHEMA_SQL_5c11c1d417eb

  execute <<~'JRC_SCHEMA_SQL_362864e093b9'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_probe_requires_scan" CHECK ((((probe_state)::text = 'not_run'::text) OR ((state)::text = 'clean'::text)));
  JRC_SCHEMA_SQL_362864e093b9

  execute <<~'JRC_SCHEMA_SQL_2f81914c8856'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_probe_state";
  JRC_SCHEMA_SQL_2f81914c8856

  execute <<~'JRC_SCHEMA_SQL_32cc5664977c'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_probe_state" CHECK (((probe_state)::text = ANY (ARRAY['not_run'::text, 'valid'::text, 'invalid'::text, 'unavailable'::text])));
  JRC_SCHEMA_SQL_32cc5664977c

  execute <<~'JRC_SCHEMA_SQL_9f4211c77205'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_sha";
  JRC_SCHEMA_SQL_9f4211c77205

  execute <<~'JRC_SCHEMA_SQL_139d7a85e6c8'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_sha" CHECK ((((expected_sha256)::text ~ '^[0-9a-f]{64}$'::text) AND ((input_digest)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_139d7a85e6c8

  execute <<~'JRC_SCHEMA_SQL_b555dd02e3f9'
    ALTER TABLE "jrc_contact_center_audio_inspections" DROP CONSTRAINT "cc_audio_inspection_state";
  JRC_SCHEMA_SQL_b555dd02e3f9

  execute <<~'JRC_SCHEMA_SQL_160629d3ee37'
    ALTER TABLE "jrc_contact_center_audio_inspections" ADD CONSTRAINT "cc_audio_inspection_state" CHECK (((state)::text = ANY (ARRAY['clean'::text, 'infected'::text, 'unavailable'::text, 'checksum_mismatch'::text])));
  JRC_SCHEMA_SQL_160629d3ee37

  execute <<~'JRC_SCHEMA_SQL_45b3e830833c'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" DROP CONSTRAINT "cc_synthesis_corporate_origin";
  JRC_SCHEMA_SQL_45b3e830833c

  execute <<~'JRC_SCHEMA_SQL_77d72ddd1f05'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" ADD CONSTRAINT "cc_synthesis_corporate_origin" CHECK (COALESCE((((scope_snapshot ->> 'account_id'::text) = (account_id)::text) AND ((scope_snapshot ->> 'unit_id'::text) = (unit_id)::text)), false));
  JRC_SCHEMA_SQL_77d72ddd1f05

  execute <<~'JRC_SCHEMA_SQL_7d776b796614'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" DROP CONSTRAINT "cc_synthesis_input_sha";
  JRC_SCHEMA_SQL_7d776b796614

  execute <<~'JRC_SCHEMA_SQL_2f60db5790da'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" ADD CONSTRAINT "cc_synthesis_input_sha" CHECK ((((input_digest)::text ~ '^[0-9a-f]{64}$'::text) AND ((configuration_fingerprint)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_2f60db5790da

  execute <<~'JRC_SCHEMA_SQL_7b8ffedb8b34'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" DROP CONSTRAINT "cc_synthesis_objects";
  JRC_SCHEMA_SQL_7b8ffedb8b34

  execute <<~'JRC_SCHEMA_SQL_eab31a58f6b5'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" ADD CONSTRAINT "cc_synthesis_objects" CHECK (((jsonb_typeof(input_parameters) = 'object'::text) AND (jsonb_typeof(configuration) = 'object'::text) AND (jsonb_typeof(scope_snapshot) = 'object'::text) AND (jsonb_typeof(provenance) = 'object'::text) AND (jsonb_typeof(observation) = 'object'::text)));
  JRC_SCHEMA_SQL_eab31a58f6b5

  execute <<~'JRC_SCHEMA_SQL_f831cdfa182e'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" DROP CONSTRAINT "cc_synthesis_output";
  JRC_SCHEMA_SQL_f831cdfa182e

  execute <<~'JRC_SCHEMA_SQL_ed20f35afb95'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" ADD CONSTRAINT "cc_synthesis_output" CHECK ((((state)::text <> ALL (ARRAY['ready'::text, 'saved'::text])) OR ((byte_size > 0) AND ((output_sha256)::text ~ '^[0-9a-f]{64}$'::text))));
  JRC_SCHEMA_SQL_ed20f35afb95

  execute <<~'JRC_SCHEMA_SQL_30f123fa9b77'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" DROP CONSTRAINT "cc_synthesis_request_key";
  JRC_SCHEMA_SQL_30f123fa9b77

  execute <<~'JRC_SCHEMA_SQL_ec44f6b683c2'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" ADD CONSTRAINT "cc_synthesis_request_key" CHECK ((((idempotency_key)::text ~ '^[A-Za-z0-9_-]{16,100}$'::text) AND (lock_version >= 0)));
  JRC_SCHEMA_SQL_ec44f6b683c2

  execute <<~'JRC_SCHEMA_SQL_d5eadafd212f'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" DROP CONSTRAINT "cc_synthesis_state";
  JRC_SCHEMA_SQL_d5eadafd212f

  execute <<~'JRC_SCHEMA_SQL_dc80309ded2d'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" ADD CONSTRAINT "cc_synthesis_state" CHECK (((state)::text = ANY (ARRAY['processing'::text, 'ready'::text, 'saved'::text, 'failed'::text, 'uncertain'::text, 'cancelled'::text])));
  JRC_SCHEMA_SQL_dc80309ded2d

  execute <<~'JRC_SCHEMA_SQL_4a26bd94ab17'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" DROP CONSTRAINT "cc_synthesis_state_references";
  JRC_SCHEMA_SQL_4a26bd94ab17

  execute <<~'JRC_SCHEMA_SQL_0ea0e3a70390'
    ALTER TABLE "jrc_contact_center_audio_synthesis_requests" ADD CONSTRAINT "cc_synthesis_state_references" CHECK (((((state)::text <> 'ready'::text) OR (blob_id IS NOT NULL)) AND (((state)::text = 'ready'::text) OR (blob_id IS NULL)) AND (((state)::text <> 'saved'::text) OR (saved_version_id IS NOT NULL)) AND (((state)::text = 'saved'::text) OR (saved_version_id IS NULL))));
  JRC_SCHEMA_SQL_0ea0e3a70390

  execute <<~'JRC_SCHEMA_SQL_0eb649d42283'
    ALTER TABLE "jrc_contact_center_audio_versions" DROP CONSTRAINT "cc_audio_version_filename";
  JRC_SCHEMA_SQL_0eb649d42283

  execute <<~'JRC_SCHEMA_SQL_f5828d6b349c'
    ALTER TABLE "jrc_contact_center_audio_versions" ADD CONSTRAINT "cc_audio_version_filename" CHECK (((length((file_name)::text) > 0) AND (POSITION((chr(13)) IN (file_name)) = 0) AND (POSITION((chr(10)) IN (file_name)) = 0)));
  JRC_SCHEMA_SQL_f5828d6b349c

  execute <<~'JRC_SCHEMA_SQL_20d14e0aed2a'
    ALTER TABLE "jrc_contact_center_audio_versions" DROP CONSTRAINT "cc_audio_version_idempotency";
  JRC_SCHEMA_SQL_20d14e0aed2a

  execute <<~'JRC_SCHEMA_SQL_75b4fb304d15'
    ALTER TABLE "jrc_contact_center_audio_versions" ADD CONSTRAINT "cc_audio_version_idempotency" CHECK (((idempotency_key)::text ~ '^[A-Za-z0-9_-]{16,100}$'::text));
  JRC_SCHEMA_SQL_75b4fb304d15

  execute <<~'JRC_SCHEMA_SQL_19f0fefa1c5c'
    ALTER TABLE "jrc_contact_center_audio_versions" DROP CONSTRAINT "cc_audio_version_number";
  JRC_SCHEMA_SQL_19f0fefa1c5c

  execute <<~'JRC_SCHEMA_SQL_3d7fe30dabe4'
    ALTER TABLE "jrc_contact_center_audio_versions" ADD CONSTRAINT "cc_audio_version_number" CHECK ((number > 0));
  JRC_SCHEMA_SQL_3d7fe30dabe4

  execute <<~'JRC_SCHEMA_SQL_d073dc0fe807'
    ALTER TABLE "jrc_contact_center_audio_versions" DROP CONSTRAINT "cc_audio_version_sha";
  JRC_SCHEMA_SQL_d073dc0fe807

  execute <<~'JRC_SCHEMA_SQL_fbc08468ef0f'
    ALTER TABLE "jrc_contact_center_audio_versions" ADD CONSTRAINT "cc_audio_version_sha" CHECK ((((sha256)::text ~ '^[0-9a-f]{64}$'::text) AND ((input_digest)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_fbc08468ef0f

  execute <<~'JRC_SCHEMA_SQL_68cd7c47eea0'
    ALTER TABLE "jrc_contact_center_audio_versions" DROP CONSTRAINT "cc_audio_version_size";
  JRC_SCHEMA_SQL_68cd7c47eea0

  execute <<~'JRC_SCHEMA_SQL_1dfe564eb228'
    ALTER TABLE "jrc_contact_center_audio_versions" ADD CONSTRAINT "cc_audio_version_size" CHECK ((byte_size > 0));
  JRC_SCHEMA_SQL_1dfe564eb228

  execute <<~'JRC_SCHEMA_SQL_8c04751bc75f'
    ALTER TABLE "jrc_contact_center_audio_versions" DROP CONSTRAINT "cc_audio_version_type";
  JRC_SCHEMA_SQL_8c04751bc75f

  execute <<~'JRC_SCHEMA_SQL_c13165066aad'
    ALTER TABLE "jrc_contact_center_audio_versions" ADD CONSTRAINT "cc_audio_version_type" CHECK ((((source_kind)::text = ANY (ARRAY['user_upload'::text, 'browser_capture'::text, 'nico_synthesis'::text])) AND ((content_type)::text = ANY (ARRAY['audio/mpeg'::text, 'audio/wav'::text, 'audio/ogg'::text, 'audio/mp4'::text, 'audio/webm'::text]))));
  JRC_SCHEMA_SQL_c13165066aad

  execute <<~'JRC_SCHEMA_SQL_b2fa99fb0498'
    ALTER TABLE "jrc_contact_center_call_legs" DROP CONSTRAINT "cc_ending_execution_leg_capture";
  JRC_SCHEMA_SQL_b2fa99fb0498

  execute <<~'JRC_SCHEMA_SQL_be342f158aac'
    ALTER TABLE "jrc_contact_center_call_legs" ADD CONSTRAINT "cc_ending_execution_leg_capture" CHECK ((((ending_action_scope_version_id IS NULL) AND (ending_action_captured_started_at IS NULL)) OR ((ending_action_scope_version_id IS NOT NULL) AND (ending_action_captured_started_at IS NOT NULL))));
  JRC_SCHEMA_SQL_be342f158aac

  execute <<~'JRC_SCHEMA_SQL_c62a5c85a918'
    ALTER TABLE "jrc_contact_center_call_legs" DROP CONSTRAINT "jrc_cc_leg_direction";
  JRC_SCHEMA_SQL_c62a5c85a918

  execute <<~'JRC_SCHEMA_SQL_5c91f1d7d038'
    ALTER TABLE "jrc_contact_center_call_legs" ADD CONSTRAINT "jrc_cc_leg_direction" CHECK (((direction)::text = ANY (ARRAY[('inbound'::character varying)::text, ('outbound'::character varying)::text, ('internal'::character varying)::text])));
  JRC_SCHEMA_SQL_5c91f1d7d038

  execute <<~'JRC_SCHEMA_SQL_1c1a146c4702'
    ALTER TABLE "jrc_contact_center_call_legs" DROP CONSTRAINT "jrc_cc_leg_status";
  JRC_SCHEMA_SQL_1c1a146c4702

  execute <<~'JRC_SCHEMA_SQL_591783d0b18e'
    ALTER TABLE "jrc_contact_center_call_legs" ADD CONSTRAINT "jrc_cc_leg_status" CHECK (((status)::text = ANY (ARRAY[('created'::character varying)::text, ('ringing'::character varying)::text, ('queued'::character varying)::text, ('connected'::character varying)::text, ('held'::character varying)::text, ('transferred'::character varying)::text, ('ended'::character varying)::text, ('failed'::character varying)::text])));
  JRC_SCHEMA_SQL_591783d0b18e

  execute <<~'JRC_SCHEMA_SQL_e837e8050c3b'
    ALTER TABLE "jrc_contact_center_call_observations" DROP CONSTRAINT "jrc_cc_observation_length";
  JRC_SCHEMA_SQL_e837e8050c3b

  execute <<~'JRC_SCHEMA_SQL_d464ee9bd766'
    ALTER TABLE "jrc_contact_center_call_observations" ADD CONSTRAINT "jrc_cc_observation_length" CHECK ((char_length(text) <= 1000));
  JRC_SCHEMA_SQL_d464ee9bd766

  execute <<~'JRC_SCHEMA_SQL_f999887a4138'
    ALTER TABLE "jrc_contact_center_call_observations" DROP CONSTRAINT "jrc_cc_observation_version";
  JRC_SCHEMA_SQL_f999887a4138

  execute <<~'JRC_SCHEMA_SQL_f59ad903b116'
    ALTER TABLE "jrc_contact_center_call_observations" ADD CONSTRAINT "jrc_cc_observation_version" CHECK ((call_version >= 0));
  JRC_SCHEMA_SQL_f59ad903b116

  execute <<~'JRC_SCHEMA_SQL_53b171758325'
    ALTER TABLE "jrc_contact_center_call_sessions" DROP CONSTRAINT "cc_ending_reason_call_capture";
  JRC_SCHEMA_SQL_53b171758325

  execute <<~'JRC_SCHEMA_SQL_becc2134e149'
    ALTER TABLE "jrc_contact_center_call_sessions" ADD CONSTRAINT "cc_ending_reason_call_capture" CHECK ((((ending_reason_version_id IS NULL) AND (ending_reason_captured_started_at IS NULL)) OR ((ending_reason_version_id IS NOT NULL) AND (ending_reason_captured_started_at IS NOT NULL))));
  JRC_SCHEMA_SQL_becc2134e149

  execute <<~'JRC_SCHEMA_SQL_4e09531b72bf'
    ALTER TABLE "jrc_contact_center_call_sessions" DROP CONSTRAINT "jrc_cc_session_direction";
  JRC_SCHEMA_SQL_4e09531b72bf

  execute <<~'JRC_SCHEMA_SQL_933c04d35f5e'
    ALTER TABLE "jrc_contact_center_call_sessions" ADD CONSTRAINT "jrc_cc_session_direction" CHECK (((direction)::text = ANY (ARRAY[('inbound'::character varying)::text, ('outbound'::character varying)::text])));
  JRC_SCHEMA_SQL_933c04d35f5e

  execute <<~'JRC_SCHEMA_SQL_85f9d93636c8'
    ALTER TABLE "jrc_contact_center_call_sessions" DROP CONSTRAINT "jrc_cc_session_status";
  JRC_SCHEMA_SQL_85f9d93636c8

  execute <<~'JRC_SCHEMA_SQL_0042ab0e4c09'
    ALTER TABLE "jrc_contact_center_call_sessions" ADD CONSTRAINT "jrc_cc_session_status" CHECK (((status)::text = ANY (ARRAY[('created'::character varying)::text, ('ringing'::character varying)::text, ('queued'::character varying)::text, ('connected'::character varying)::text, ('held'::character varying)::text, ('transferring'::character varying)::text, ('ended'::character varying)::text, ('failed'::character varying)::text])));
  JRC_SCHEMA_SQL_0042ab0e4c09

  execute <<~'JRC_SCHEMA_SQL_a77ee3fdb4d3'
    ALTER TABLE "jrc_contact_center_callbacks" DROP CONSTRAINT "jrc_cc_callback_state";
  JRC_SCHEMA_SQL_a77ee3fdb4d3

  execute <<~'JRC_SCHEMA_SQL_dbf9bc92ed65'
    ALTER TABLE "jrc_contact_center_callbacks" ADD CONSTRAINT "jrc_cc_callback_state" CHECK (((state)::text = ANY (ARRAY[('scheduled'::character varying)::text, ('in_progress'::character varying)::text, ('completed'::character varying)::text, ('failed'::character varying)::text, ('canceled'::character varying)::text])));
  JRC_SCHEMA_SQL_dbf9bc92ed65

  execute <<~'JRC_SCHEMA_SQL_07185d7fae43'
    ALTER TABLE "jrc_contact_center_callbacks" DROP CONSTRAINT "jrc_cc_callback_target";
  JRC_SCHEMA_SQL_07185d7fae43

  execute <<~'JRC_SCHEMA_SQL_f973f05a08e3'
    ALTER TABLE "jrc_contact_center_callbacks" ADD CONSTRAINT "jrc_cc_callback_target" CHECK (((contact_id IS NOT NULL) OR (target_phone IS NOT NULL)));
  JRC_SCHEMA_SQL_f973f05a08e3

  execute <<~'JRC_SCHEMA_SQL_36324bc0b0e1'
    ALTER TABLE "jrc_contact_center_cases" DROP CONSTRAINT "jrc_cc_case_priority";
  JRC_SCHEMA_SQL_36324bc0b0e1

  execute <<~'JRC_SCHEMA_SQL_e1d03c128fc7'
    ALTER TABLE "jrc_contact_center_cases" ADD CONSTRAINT "jrc_cc_case_priority" CHECK (((priority)::text = ANY (ARRAY[('low'::character varying)::text, ('normal'::character varying)::text, ('high'::character varying)::text, ('urgent'::character varying)::text])));
  JRC_SCHEMA_SQL_e1d03c128fc7

  execute <<~'JRC_SCHEMA_SQL_5eac10afeaf8'
    ALTER TABLE "jrc_contact_center_cases" DROP CONSTRAINT "jrc_cc_case_status";
  JRC_SCHEMA_SQL_5eac10afeaf8

  execute <<~'JRC_SCHEMA_SQL_c51a659cbab1'
    ALTER TABLE "jrc_contact_center_cases" ADD CONSTRAINT "jrc_cc_case_status" CHECK (((status)::text = ANY (ARRAY[('open'::character varying)::text, ('in_progress'::character varying)::text, ('waiting'::character varying)::text, ('resolved'::character varying)::text, ('closed'::character varying)::text, ('canceled'::character varying)::text])));
  JRC_SCHEMA_SQL_c51a659cbab1

  execute <<~'JRC_SCHEMA_SQL_b42d4ff68c30'
    ALTER TABLE "jrc_contact_center_commands" DROP CONSTRAINT "jrc_cc_command_status";
  JRC_SCHEMA_SQL_b42d4ff68c30

  execute <<~'JRC_SCHEMA_SQL_8944a6041a8e'
    ALTER TABLE "jrc_contact_center_commands" ADD CONSTRAINT "jrc_cc_command_status" CHECK (((status)::text = ANY (ARRAY[('requested'::character varying)::text, ('accepted_by_gateway'::character varying)::text, ('confirmed_by_pabx'::character varying)::text, ('rejected'::character varying)::text, ('unknown'::character varying)::text])));
  JRC_SCHEMA_SQL_8944a6041a8e

  execute <<~'JRC_SCHEMA_SQL_cb9620b79f94'
    ALTER TABLE "jrc_contact_center_daily_facts" DROP CONSTRAINT "jrc_cc_daily_fact_counts";
  JRC_SCHEMA_SQL_cb9620b79f94

  execute <<~'JRC_SCHEMA_SQL_a06e164d1017'
    ALTER TABLE "jrc_contact_center_daily_facts" ADD CONSTRAINT "jrc_cc_daily_fact_counts" CHECK (((offered_count >= 0) AND (answered_count >= 0) AND (abandoned_count >= 0) AND (transferred_count >= 0) AND (fallback_count >= 0)));
  JRC_SCHEMA_SQL_a06e164d1017

  execute <<~'JRC_SCHEMA_SQL_f99ca6b86eb1'
    ALTER TABLE "jrc_contact_center_daily_facts" DROP CONSTRAINT "jrc_cc_daily_fact_direction";
  JRC_SCHEMA_SQL_f99ca6b86eb1

  execute <<~'JRC_SCHEMA_SQL_b48fe24cb573'
    ALTER TABLE "jrc_contact_center_daily_facts" ADD CONSTRAINT "jrc_cc_daily_fact_direction" CHECK (((direction)::text = ANY (ARRAY[('inbound'::character varying)::text, ('outbound'::character varying)::text, ('mixed'::character varying)::text])));
  JRC_SCHEMA_SQL_b48fe24cb573

  execute <<~'JRC_SCHEMA_SQL_7050b5282e9b'
    ALTER TABLE "jrc_contact_center_deferred_pause_requests" DROP CONSTRAINT "cc_deferred_pause_failure";
  JRC_SCHEMA_SQL_7050b5282e9b

  execute <<~'JRC_SCHEMA_SQL_9165238dca90'
    ALTER TABLE "jrc_contact_center_deferred_pause_requests" ADD CONSTRAINT "cc_deferred_pause_failure" CHECK (((failure_code IS NULL) OR ((failure_code)::text = ANY (ARRAY['access_revoked'::text, 'pause_catalog_changed'::text, 'queue_membership_missing'::text, 'pause_request_review_required'::text]))));
  JRC_SCHEMA_SQL_9165238dca90

  execute <<~'JRC_SCHEMA_SQL_2d1c7f5c15f3'
    ALTER TABLE "jrc_contact_center_deferred_pause_requests" DROP CONSTRAINT "cc_deferred_pause_identity";
  JRC_SCHEMA_SQL_2d1c7f5c15f3

  execute <<~'JRC_SCHEMA_SQL_d47ca8522361'
    ALTER TABLE "jrc_contact_center_deferred_pause_requests" ADD CONSTRAINT "cc_deferred_pause_identity" CHECK ((((request_digest)::text ~ '^[0-9a-f]{64}$'::text) AND ((catalog_revision)::text ~ '^[0-9a-f]{64}$'::text) AND (btrim((reason_code)::text) <> ''::text) AND (btrim((reason_label)::text) <> ''::text)));
  JRC_SCHEMA_SQL_d47ca8522361

  execute <<~'JRC_SCHEMA_SQL_8b75967d0b6c'
    ALTER TABLE "jrc_contact_center_deferred_pause_requests" DROP CONSTRAINT "cc_deferred_pause_state";
  JRC_SCHEMA_SQL_8b75967d0b6c

  execute <<~'JRC_SCHEMA_SQL_02eade86c937'
    ALTER TABLE "jrc_contact_center_deferred_pause_requests" ADD CONSTRAINT "cc_deferred_pause_state" CHECK (((state)::text = ANY (ARRAY['pending'::text, 'blocked'::text, 'applied'::text, 'cancelled'::text])));
  JRC_SCHEMA_SQL_02eade86c937

  execute <<~'JRC_SCHEMA_SQL_4101ab64437d'
    ALTER TABLE "jrc_contact_center_deferred_pause_requests" DROP CONSTRAINT "cc_deferred_pause_terminal";
  JRC_SCHEMA_SQL_4101ab64437d

  execute <<~'JRC_SCHEMA_SQL_286c9cc933c8'
    ALTER TABLE "jrc_contact_center_deferred_pause_requests" ADD CONSTRAINT "cc_deferred_pause_terminal" CHECK (((((state)::text = ANY (ARRAY['pending'::text, 'blocked'::text])) = (finished_at IS NULL)) AND (((state)::text = 'blocked'::text) = (failure_code IS NOT NULL))));
  JRC_SCHEMA_SQL_286c9cc933c8

  execute <<~'JRC_SCHEMA_SQL_39181c21ccad'
    ALTER TABLE "jrc_contact_center_ending_action_attempt_outcomes" DROP CONSTRAINT "cc_ending_outcome_digest";
  JRC_SCHEMA_SQL_39181c21ccad

  execute <<~'JRC_SCHEMA_SQL_274858c7d413'
    ALTER TABLE "jrc_contact_center_ending_action_attempt_outcomes" ADD CONSTRAINT "cc_ending_outcome_digest" CHECK (((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text));
  JRC_SCHEMA_SQL_274858c7d413

  execute <<~'JRC_SCHEMA_SQL_8e87d5146778'
    ALTER TABLE "jrc_contact_center_ending_action_attempt_outcomes" DROP CONSTRAINT "cc_ending_outcome_identity";
  JRC_SCHEMA_SQL_8e87d5146778

  execute <<~'JRC_SCHEMA_SQL_9291c144a28b'
    ALTER TABLE "jrc_contact_center_ending_action_attempt_outcomes" ADD CONSTRAINT "cc_ending_outcome_identity" CHECK (((account_id > 0) AND (attempt_id > 0)));
  JRC_SCHEMA_SQL_9291c144a28b

  execute <<~'JRC_SCHEMA_SQL_7f6dec6af714'
    ALTER TABLE "jrc_contact_center_ending_action_attempt_outcomes" DROP CONSTRAINT "cc_ending_outcome_result";
  JRC_SCHEMA_SQL_7f6dec6af714

  execute <<~'JRC_SCHEMA_SQL_98a6b16196a9'
    ALTER TABLE "jrc_contact_center_ending_action_attempt_outcomes" ADD CONSTRAINT "cc_ending_outcome_result" CHECK (((((outcome)::text = 'succeeded'::text) AND ((result_code)::text = 'completed'::text) AND (execution_id IS NOT NULL) AND (execution_id > 0)) OR (((outcome)::text = 'blocked'::text) AND ((result_code)::text = ANY (ARRAY['authorization_denied'::text, 'reference_unavailable'::text, 'deactivated'::text, 'confirmation_required'::text, 'trigger_pending'::text, 'operation_unavailable'::text])) AND (execution_id IS NULL)) OR (((outcome)::text = 'failed'::text) AND ((result_code)::text = 'destination_failure'::text) AND (execution_id IS NULL))));
  JRC_SCHEMA_SQL_98a6b16196a9

  execute <<~'JRC_SCHEMA_SQL_d1dca4d67240'
    ALTER TABLE "jrc_contact_center_ending_action_attempts" DROP CONSTRAINT "cc_ending_attempt_digest";
  JRC_SCHEMA_SQL_d1dca4d67240

  execute <<~'JRC_SCHEMA_SQL_9598f5dff28c'
    ALTER TABLE "jrc_contact_center_ending_action_attempts" ADD CONSTRAINT "cc_ending_attempt_digest" CHECK (((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text));
  JRC_SCHEMA_SQL_9598f5dff28c

  execute <<~'JRC_SCHEMA_SQL_f841e9620168'
    ALTER TABLE "jrc_contact_center_ending_action_attempts" DROP CONSTRAINT "cc_ending_attempt_identity";
  JRC_SCHEMA_SQL_f841e9620168

  execute <<~'JRC_SCHEMA_SQL_85f351f0f971'
    ALTER TABLE "jrc_contact_center_ending_action_attempts" ADD CONSTRAINT "cc_ending_attempt_identity" CHECK (((account_id > 0) AND (origin_id > 0) AND (readiness_id > 0) AND (version_id > 0) AND (actor_account_user_id > 0) AND (actor_user_id > 0)));
  JRC_SCHEMA_SQL_85f351f0f971

  execute <<~'JRC_SCHEMA_SQL_98feda42aae9'
    ALTER TABLE "jrc_contact_center_ending_action_attempts" DROP CONSTRAINT "cc_ending_attempt_kind";
  JRC_SCHEMA_SQL_98feda42aae9

  execute <<~'JRC_SCHEMA_SQL_f97cc956f28f'
    ALTER TABLE "jrc_contact_center_ending_action_attempts" ADD CONSTRAINT "cc_ending_attempt_kind" CHECK ((((destination_kind)::text = 'project_task'::text) AND (btrim((rule_code)::text) <> ''::text)));
  JRC_SCHEMA_SQL_f97cc956f28f

  execute <<~'JRC_SCHEMA_SQL_5d1bf56ae402'
    ALTER TABLE "jrc_contact_center_ending_action_completions" DROP CONSTRAINT "cc_ending_execution_completion_evidence";
  JRC_SCHEMA_SQL_5d1bf56ae402

  execute <<~'JRC_SCHEMA_SQL_bb9b56cd331c'
    ALTER TABLE "jrc_contact_center_ending_action_completions" ADD CONSTRAINT "cc_ending_execution_completion_evidence" CHECK (((jsonb_typeof(private_completion_evidence) = 'object'::text) AND (octet_length((private_completion_evidence)::text) <= 16384)));
  JRC_SCHEMA_SQL_bb9b56cd331c

  execute <<~'JRC_SCHEMA_SQL_362939eb1013'
    ALTER TABLE "jrc_contact_center_ending_action_completions" DROP CONSTRAINT "cc_ending_execution_completion_identity";
  JRC_SCHEMA_SQL_362939eb1013

  execute <<~'JRC_SCHEMA_SQL_3cd0d70506be'
    ALTER TABLE "jrc_contact_center_ending_action_completions" ADD CONSTRAINT "cc_ending_execution_completion_identity" CHECK (((origin_id > 0) AND (source_qualification_id > 0)));
  JRC_SCHEMA_SQL_3cd0d70506be

  execute <<~'JRC_SCHEMA_SQL_af2f433f463a'
    ALTER TABLE "jrc_contact_center_ending_action_completions" DROP CONSTRAINT "cc_ending_execution_completion_reason";
  JRC_SCHEMA_SQL_af2f433f463a

  execute <<~'JRC_SCHEMA_SQL_76c30652c667'
    ALTER TABLE "jrc_contact_center_ending_action_completions" ADD CONSTRAINT "cc_ending_execution_completion_reason" CHECK (((btrim((reason_code)::text) <> ''::text) AND (btrim((outcome_code)::text) <> ''::text)));
  JRC_SCHEMA_SQL_76c30652c667

  execute <<~'JRC_SCHEMA_SQL_9a7c1f865482'
    ALTER TABLE "jrc_contact_center_ending_action_completions" DROP CONSTRAINT "jrc_contact_center_ending_action_completions_digest";
  JRC_SCHEMA_SQL_9a7c1f865482

  execute <<~'JRC_SCHEMA_SQL_6d93305eb8da'
    ALTER TABLE "jrc_contact_center_ending_action_completions" ADD CONSTRAINT "jrc_contact_center_ending_action_completions_digest" CHECK (((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text));
  JRC_SCHEMA_SQL_6d93305eb8da

  execute <<~'JRC_SCHEMA_SQL_0f0e9af63ab4'
    ALTER TABLE "jrc_contact_center_ending_action_executions" DROP CONSTRAINT "cc_ending_success_destination";
  JRC_SCHEMA_SQL_0f0e9af63ab4

  execute <<~'JRC_SCHEMA_SQL_c23ed6d0b091'
    ALTER TABLE "jrc_contact_center_ending_action_executions" ADD CONSTRAINT "cc_ending_success_destination" CHECK ((((destination_kind)::text = 'project_task'::text) AND (btrim((rule_code)::text) <> ''::text)));
  JRC_SCHEMA_SQL_c23ed6d0b091

  execute <<~'JRC_SCHEMA_SQL_50d2077aff8f'
    ALTER TABLE "jrc_contact_center_ending_action_executions" DROP CONSTRAINT "cc_ending_success_digest";
  JRC_SCHEMA_SQL_50d2077aff8f

  execute <<~'JRC_SCHEMA_SQL_7d601cfd2e32'
    ALTER TABLE "jrc_contact_center_ending_action_executions" ADD CONSTRAINT "cc_ending_success_digest" CHECK (((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text));
  JRC_SCHEMA_SQL_7d601cfd2e32

  execute <<~'JRC_SCHEMA_SQL_b667d1df17af'
    ALTER TABLE "jrc_contact_center_ending_action_executions" DROP CONSTRAINT "cc_ending_success_identity";
  JRC_SCHEMA_SQL_b667d1df17af

  execute <<~'JRC_SCHEMA_SQL_89f8b16d4060'
    ALTER TABLE "jrc_contact_center_ending_action_executions" ADD CONSTRAINT "cc_ending_success_identity" CHECK (((account_id > 0) AND (origin_id > 0) AND (readiness_id > 0) AND (version_id > 0) AND (actor_account_user_id > 0) AND (actor_user_id > 0) AND (target_id > 0) AND (trigger_id > 0)));
  JRC_SCHEMA_SQL_89f8b16d4060

  execute <<~'JRC_SCHEMA_SQL_a2ff3b019780'
    ALTER TABLE "jrc_contact_center_ending_action_executions" DROP CONSTRAINT "cc_ending_success_trigger";
  JRC_SCHEMA_SQL_a2ff3b019780

  execute <<~'JRC_SCHEMA_SQL_cf13d606a716'
    ALTER TABLE "jrc_contact_center_ending_action_executions" ADD CONSTRAINT "cc_ending_success_trigger" CHECK (((trigger_kind)::text = ANY (ARRAY['ending_reason_confirmation'::text, 'ending_action_completion'::text])));
  JRC_SCHEMA_SQL_cf13d606a716

  execute <<~'JRC_SCHEMA_SQL_e7240fe344af'
    ALTER TABLE "jrc_contact_center_ending_action_origins" DROP CONSTRAINT "cc_ending_execution_origin_evidence";
  JRC_SCHEMA_SQL_e7240fe344af

  execute <<~'JRC_SCHEMA_SQL_f633f919dc56'
    ALTER TABLE "jrc_contact_center_ending_action_origins" ADD CONSTRAINT "cc_ending_execution_origin_evidence" CHECK (((jsonb_typeof(private_origin_evidence) = 'object'::text) AND (octet_length((private_origin_evidence)::text) <= 16384)));
  JRC_SCHEMA_SQL_f633f919dc56

  execute <<~'JRC_SCHEMA_SQL_a00d1bd89604'
    ALTER TABLE "jrc_contact_center_ending_action_origins" DROP CONSTRAINT "cc_ending_execution_origin_identity";
  JRC_SCHEMA_SQL_a00d1bd89604

  execute <<~'JRC_SCHEMA_SQL_e033d3c5a25a'
    ALTER TABLE "jrc_contact_center_ending_action_origins" ADD CONSTRAINT "cc_ending_execution_origin_identity" CHECK (((source_qualification_id > 0) AND (origin_event_id > 0) AND (call_session_id > 0) AND (call_leg_id > 0) AND (actor_account_user_id > 0) AND (actor_user_id > 0) AND (version_id > 0) AND (ending_reason_catalog_id > 0) AND (queue_scope_version_id > 0) AND (queue_id > 0) AND (unit_id > 0) AND (issuer_company_id > 0) AND ((business_unit_id IS NULL) OR (business_unit_id > 0)) AND ((qualification_id IS NULL) OR (qualification_id = source_qualification_id))));
  JRC_SCHEMA_SQL_e033d3c5a25a

  execute <<~'JRC_SCHEMA_SQL_ce8de3016b19'
    ALTER TABLE "jrc_contact_center_ending_action_origins" DROP CONSTRAINT "jrc_contact_center_ending_action_origins_digest";
  JRC_SCHEMA_SQL_ce8de3016b19

  execute <<~'JRC_SCHEMA_SQL_d94d48e072bc'
    ALTER TABLE "jrc_contact_center_ending_action_origins" ADD CONSTRAINT "jrc_contact_center_ending_action_origins_digest" CHECK (((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text));
  JRC_SCHEMA_SQL_d94d48e072bc

  execute <<~'JRC_SCHEMA_SQL_4a383e873bca'
    ALTER TABLE "jrc_contact_center_ending_action_queue_scopes" DROP CONSTRAINT "cc_ending_action_scope_digests";
  JRC_SCHEMA_SQL_4a383e873bca

  execute <<~'JRC_SCHEMA_SQL_98bea2d267e3'
    ALTER TABLE "jrc_contact_center_ending_action_queue_scopes" ADD CONSTRAINT "cc_ending_action_scope_digests" CHECK ((((scope_digest)::text ~ '^[0-9a-f]{64}$'::text) AND ((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_98bea2d267e3

  execute <<~'JRC_SCHEMA_SQL_9e615cd392df'
    ALTER TABLE "jrc_contact_center_ending_action_queue_scopes" DROP CONSTRAINT "cc_ending_action_scope_identity";
  JRC_SCHEMA_SQL_9e615cd392df

  execute <<~'JRC_SCHEMA_SQL_4218af481438'
    ALTER TABLE "jrc_contact_center_ending_action_queue_scopes" ADD CONSTRAINT "cc_ending_action_scope_identity" CHECK (((source_queue_id > 0) AND (unit_id > 0) AND (revision > 0) AND ((queue_id IS NULL) OR (queue_id = source_queue_id))));
  JRC_SCHEMA_SQL_4218af481438

  execute <<~'JRC_SCHEMA_SQL_6d81bd4af7e0'
    ALTER TABLE "jrc_contact_center_ending_action_queue_scopes" DROP CONSTRAINT "cc_ending_action_scope_payload";
  JRC_SCHEMA_SQL_6d81bd4af7e0

  execute <<~'JRC_SCHEMA_SQL_9526504cd250'
    ALTER TABLE "jrc_contact_center_ending_action_queue_scopes" ADD CONSTRAINT "cc_ending_action_scope_payload" CHECK (((jsonb_typeof(payload) = 'object'::text) AND (octet_length((payload)::text) <= 8192)));
  JRC_SCHEMA_SQL_9526504cd250

  execute <<~'JRC_SCHEMA_SQL_98d66fdc1b41'
    ALTER TABLE "jrc_contact_center_ending_action_queue_scopes" DROP CONSTRAINT "cc_ending_action_scope_state";
  JRC_SCHEMA_SQL_98d66fdc1b41

  execute <<~'JRC_SCHEMA_SQL_291bfeec93e4'
    ALTER TABLE "jrc_contact_center_ending_action_queue_scopes" ADD CONSTRAINT "cc_ending_action_scope_state" CHECK ((((scope_state)::text = ANY (ARRAY['mapped'::text, 'unmapped'::text, 'invalid'::text])) AND ((issuer_company_id IS NULL) OR (issuer_company_id > 0)) AND ((business_unit_id IS NULL) OR (business_unit_id > 0)) AND (((scope_state)::text <> 'mapped'::text) OR (issuer_company_id IS NOT NULL))));
  JRC_SCHEMA_SQL_291bfeec93e4

  execute <<~'JRC_SCHEMA_SQL_32b726cda07e'
    ALTER TABLE "jrc_contact_center_ending_action_readinesses" DROP CONSTRAINT "cc_ending_readiness_digest";
  JRC_SCHEMA_SQL_32b726cda07e

  execute <<~'JRC_SCHEMA_SQL_77cbc7a344bc'
    ALTER TABLE "jrc_contact_center_ending_action_readinesses" ADD CONSTRAINT "cc_ending_readiness_digest" CHECK (((rule_sha256)::text ~ '^[0-9a-f]{64}$'::text));
  JRC_SCHEMA_SQL_77cbc7a344bc

  execute <<~'JRC_SCHEMA_SQL_3e7b34ba020d'
    ALTER TABLE "jrc_contact_center_ending_action_readinesses" DROP CONSTRAINT "cc_ending_readiness_identity";
  JRC_SCHEMA_SQL_3e7b34ba020d

  execute <<~'JRC_SCHEMA_SQL_09e75c499086'
    ALTER TABLE "jrc_contact_center_ending_action_readinesses" ADD CONSTRAINT "cc_ending_readiness_identity" CHECK (((account_id > 0) AND (version_id > 0) AND (actor_account_user_id > 0) AND (actor_user_id > 0) AND (cutoff_call_id >= 0) AND (cutoff_leg_id >= 0)));
  JRC_SCHEMA_SQL_09e75c499086

  execute <<~'JRC_SCHEMA_SQL_01def47c5f5e'
    ALTER TABLE "jrc_contact_center_ending_action_readinesses" DROP CONSTRAINT "cc_ending_readiness_text";
  JRC_SCHEMA_SQL_01def47c5f5e

  execute <<~'JRC_SCHEMA_SQL_c73f57ae5595'
    ALTER TABLE "jrc_contact_center_ending_action_readinesses" ADD CONSTRAINT "cc_ending_readiness_text" CHECK (((btrim((rule_code)::text) <> ''::text) AND (btrim((source_timezone)::text) <> ''::text)));
  JRC_SCHEMA_SQL_c73f57ae5595

  execute <<~'JRC_SCHEMA_SQL_1ecbb20eba40'
    ALTER TABLE "jrc_contact_center_ending_action_versions" DROP CONSTRAINT "cc_ending_action_version_definition";
  JRC_SCHEMA_SQL_1ecbb20eba40

  execute <<~'JRC_SCHEMA_SQL_3a9f0710b5d8'
    ALTER TABLE "jrc_contact_center_ending_action_versions" ADD CONSTRAINT "cc_ending_action_version_definition" CHECK (((jsonb_typeof(private_definition) = 'object'::text) AND (octet_length((private_definition)::text) <= 524288) AND (jsonb_typeof((private_definition -> 'version'::text)) = 'number'::text) AND (((private_definition ->> 'version'::text))::integer = revision) AND (jsonb_typeof((private_definition -> 'entries'::text)) = 'array'::text) AND (jsonb_array_length((private_definition -> 'entries'::text)) <= 100)));
  JRC_SCHEMA_SQL_3a9f0710b5d8

  execute <<~'JRC_SCHEMA_SQL_7a54708abab2'
    ALTER TABLE "jrc_contact_center_ending_action_versions" DROP CONSTRAINT "cc_ending_action_version_hashes";
  JRC_SCHEMA_SQL_7a54708abab2

  execute <<~'JRC_SCHEMA_SQL_8ed1ad89f6a5'
    ALTER TABLE "jrc_contact_center_ending_action_versions" ADD CONSTRAINT "cc_ending_action_version_hashes" CHECK ((((definition_sha256)::text ~ '^[0-9a-f]{64}$'::text) AND ((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_8ed1ad89f6a5

  execute <<~'JRC_SCHEMA_SQL_f9b644f597b3'
    ALTER TABLE "jrc_contact_center_ending_action_versions" DROP CONSTRAINT "cc_ending_action_version_identity";
  JRC_SCHEMA_SQL_f9b644f597b3

  execute <<~'JRC_SCHEMA_SQL_7bd072a82a3c'
    ALTER TABLE "jrc_contact_center_ending_action_versions" ADD CONSTRAINT "cc_ending_action_version_identity" CHECK (((revision > 0) AND (actor_user_id > 0) AND ((actor_user_type)::text = 'User'::text) AND ((head_nonce)::text ~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$'::text)));
  JRC_SCHEMA_SQL_7bd072a82a3c

  execute <<~'JRC_SCHEMA_SQL_d0a4ef10344e'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" DROP CONSTRAINT "cc_typed_attempt_clock";
  JRC_SCHEMA_SQL_d0a4ef10344e

  execute <<~'JRC_SCHEMA_SQL_2adc73073f89'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" ADD CONSTRAINT "cc_typed_attempt_clock" CHECK ((created_at >= triggered_at));
  JRC_SCHEMA_SQL_2adc73073f89

  execute <<~'JRC_SCHEMA_SQL_2775cd5af758'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" DROP CONSTRAINT "cc_typed_attempt_digests";
  JRC_SCHEMA_SQL_2775cd5af758

  execute <<~'JRC_SCHEMA_SQL_fe19de1e7c74'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" ADD CONSTRAINT "cc_typed_attempt_digests" CHECK ((((rule_sha256)::text ~ '^[0-9a-f]{64}$'::text) AND ((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_fe19de1e7c74

  execute <<~'JRC_SCHEMA_SQL_fcc636d8f6d1'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" DROP CONSTRAINT "cc_typed_attempt_identity";
  JRC_SCHEMA_SQL_fcc636d8f6d1

  execute <<~'JRC_SCHEMA_SQL_f2285c39dc8b'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" ADD CONSTRAINT "cc_typed_attempt_identity" CHECK (((account_id > 0) AND (origin_id > 0) AND (readiness_id > 0) AND (version_id > 0) AND (actor_account_user_id > 0) AND (actor_user_id > 0) AND (trigger_id > 0)));
  JRC_SCHEMA_SQL_f2285c39dc8b

  execute <<~'JRC_SCHEMA_SQL_cde6516e34fc'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" DROP CONSTRAINT "cc_typed_attempt_operation";
  JRC_SCHEMA_SQL_cde6516e34fc

  execute <<~'JRC_SCHEMA_SQL_50d8034480c1'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" ADD CONSTRAINT "cc_typed_attempt_operation" CHECK (((((destination_kind)::text = 'project_task'::text) AND ((operation)::text = 'create_task'::text)) OR (((destination_kind)::text = 'crm'::text) AND ((operation)::text = ANY (ARRAY['create_lead'::text, 'create_activity'::text]))) OR (((destination_kind)::text = 'service_desk'::text) AND ((operation)::text = ANY (ARRAY['create_ticket'::text, 'update_ticket'::text]))) OR (((destination_kind)::text = 'nico'::text) AND ((operation)::text = 'analyze_recording'::text))));
  JRC_SCHEMA_SQL_50d8034480c1

  execute <<~'JRC_SCHEMA_SQL_a44a1872f9e7'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" DROP CONSTRAINT "cc_typed_attempt_optional_refs";
  JRC_SCHEMA_SQL_a44a1872f9e7

  execute <<~'JRC_SCHEMA_SQL_6b3c0d766607'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" ADD CONSTRAINT "cc_typed_attempt_optional_refs" CHECK ((((consent_id IS NULL) OR (consent_id > 0)) AND ((retry_of_id IS NULL) OR (retry_of_id > 0)) AND ((retry_requested_by_account_user_id IS NULL) OR (retry_requested_by_account_user_id > 0))));
  JRC_SCHEMA_SQL_6b3c0d766607

  execute <<~'JRC_SCHEMA_SQL_734fb7474c8a'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" DROP CONSTRAINT "cc_typed_attempt_trigger";
  JRC_SCHEMA_SQL_734fb7474c8a

  execute <<~'JRC_SCHEMA_SQL_79bbac6241b3'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" ADD CONSTRAINT "cc_typed_attempt_trigger" CHECK (((btrim((rule_code)::text) <> ''::text) AND ((trigger_kind)::text = ANY (ARRAY['ending_reason_confirmation'::text, 'ending_action_completion'::text]))));
  JRC_SCHEMA_SQL_79bbac6241b3

  execute <<~'JRC_SCHEMA_SQL_3a19ac56a3c5'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" DROP CONSTRAINT "cc_typed_retry_actor";
  JRC_SCHEMA_SQL_3a19ac56a3c5

  execute <<~'JRC_SCHEMA_SQL_826a3e7d9b05'
    ALTER TABLE "jrc_contact_center_ending_destination_attempts" ADD CONSTRAINT "cc_typed_retry_actor" CHECK (((retry_of_id IS NULL) = (retry_requested_by_account_user_id IS NULL)));
  JRC_SCHEMA_SQL_826a3e7d9b05

  execute <<~'JRC_SCHEMA_SQL_2f04e5941155'
    ALTER TABLE "jrc_contact_center_ending_destination_consents" DROP CONSTRAINT "cc_typed_consent_clock";
  JRC_SCHEMA_SQL_2f04e5941155

  execute <<~'JRC_SCHEMA_SQL_9a95db94b1b1'
    ALTER TABLE "jrc_contact_center_ending_destination_consents" ADD CONSTRAINT "cc_typed_consent_clock" CHECK ((created_at >= triggered_at));
  JRC_SCHEMA_SQL_9a95db94b1b1

  execute <<~'JRC_SCHEMA_SQL_2dcc01302a4a'
    ALTER TABLE "jrc_contact_center_ending_destination_consents" DROP CONSTRAINT "cc_typed_consent_digests";
  JRC_SCHEMA_SQL_2dcc01302a4a

  execute <<~'JRC_SCHEMA_SQL_043ed51be7f2'
    ALTER TABLE "jrc_contact_center_ending_destination_consents" ADD CONSTRAINT "cc_typed_consent_digests" CHECK ((((rule_sha256)::text ~ '^[0-9a-f]{64}$'::text) AND ((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_043ed51be7f2

  execute <<~'JRC_SCHEMA_SQL_f62240a1b0d8'
    ALTER TABLE "jrc_contact_center_ending_destination_consents" DROP CONSTRAINT "cc_typed_consent_identity";
  JRC_SCHEMA_SQL_f62240a1b0d8

  execute <<~'JRC_SCHEMA_SQL_1a2e4712245b'
    ALTER TABLE "jrc_contact_center_ending_destination_consents" ADD CONSTRAINT "cc_typed_consent_identity" CHECK (((account_id > 0) AND (origin_id > 0) AND (readiness_id > 0) AND (version_id > 0) AND (actor_account_user_id > 0) AND (actor_user_id > 0) AND (trigger_id > 0)));
  JRC_SCHEMA_SQL_1a2e4712245b

  execute <<~'JRC_SCHEMA_SQL_c5832e07db0c'
    ALTER TABLE "jrc_contact_center_ending_destination_consents" DROP CONSTRAINT "cc_typed_consent_operation";
  JRC_SCHEMA_SQL_c5832e07db0c

  execute <<~'JRC_SCHEMA_SQL_24e5025c5ca7'
    ALTER TABLE "jrc_contact_center_ending_destination_consents" ADD CONSTRAINT "cc_typed_consent_operation" CHECK (((((destination_kind)::text = 'project_task'::text) AND ((operation)::text = 'create_task'::text)) OR (((destination_kind)::text = 'crm'::text) AND ((operation)::text = ANY (ARRAY['create_lead'::text, 'create_activity'::text]))) OR (((destination_kind)::text = 'service_desk'::text) AND ((operation)::text = ANY (ARRAY['create_ticket'::text, 'update_ticket'::text]))) OR (((destination_kind)::text = 'nico'::text) AND ((operation)::text = 'analyze_recording'::text))));
  JRC_SCHEMA_SQL_24e5025c5ca7

  execute <<~'JRC_SCHEMA_SQL_a096dea70b23'
    ALTER TABLE "jrc_contact_center_ending_destination_consents" DROP CONSTRAINT "cc_typed_consent_trigger";
  JRC_SCHEMA_SQL_a096dea70b23

  execute <<~'JRC_SCHEMA_SQL_6336e268ac85'
    ALTER TABLE "jrc_contact_center_ending_destination_consents" ADD CONSTRAINT "cc_typed_consent_trigger" CHECK (((btrim((rule_code)::text) <> ''::text) AND ((trigger_kind)::text = ANY (ARRAY['ending_reason_confirmation'::text, 'ending_action_completion'::text]))));
  JRC_SCHEMA_SQL_6336e268ac85

  execute <<~'JRC_SCHEMA_SQL_e4e262cafeff'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" DROP CONSTRAINT "cc_typed_execution_clock";
  JRC_SCHEMA_SQL_e4e262cafeff

  execute <<~'JRC_SCHEMA_SQL_c1863943d85f'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" ADD CONSTRAINT "cc_typed_execution_clock" CHECK ((created_at >= triggered_at));
  JRC_SCHEMA_SQL_c1863943d85f

  execute <<~'JRC_SCHEMA_SQL_050636f3008c'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" DROP CONSTRAINT "cc_typed_execution_digests";
  JRC_SCHEMA_SQL_050636f3008c

  execute <<~'JRC_SCHEMA_SQL_f58e6188ffdf'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" ADD CONSTRAINT "cc_typed_execution_digests" CHECK ((((rule_sha256)::text ~ '^[0-9a-f]{64}$'::text) AND ((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_f58e6188ffdf

  execute <<~'JRC_SCHEMA_SQL_2793a374669a'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" DROP CONSTRAINT "cc_typed_execution_identity";
  JRC_SCHEMA_SQL_2793a374669a

  execute <<~'JRC_SCHEMA_SQL_ea7d363ad569'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" ADD CONSTRAINT "cc_typed_execution_identity" CHECK (((account_id > 0) AND (origin_id > 0) AND (readiness_id > 0) AND (version_id > 0) AND (actor_account_user_id > 0) AND (actor_user_id > 0) AND (trigger_id > 0)));
  JRC_SCHEMA_SQL_ea7d363ad569

  execute <<~'JRC_SCHEMA_SQL_8ec5ccb96237'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" DROP CONSTRAINT "cc_typed_execution_operation";
  JRC_SCHEMA_SQL_8ec5ccb96237

  execute <<~'JRC_SCHEMA_SQL_5f80b260123b'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" ADD CONSTRAINT "cc_typed_execution_operation" CHECK (((((destination_kind)::text = 'project_task'::text) AND ((operation)::text = 'create_task'::text)) OR (((destination_kind)::text = 'crm'::text) AND ((operation)::text = ANY (ARRAY['create_lead'::text, 'create_activity'::text]))) OR (((destination_kind)::text = 'service_desk'::text) AND ((operation)::text = ANY (ARRAY['create_ticket'::text, 'update_ticket'::text]))) OR (((destination_kind)::text = 'nico'::text) AND ((operation)::text = 'analyze_recording'::text))));
  JRC_SCHEMA_SQL_5f80b260123b

  execute <<~'JRC_SCHEMA_SQL_8ebdb981ad0b'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" DROP CONSTRAINT "cc_typed_execution_target";
  JRC_SCHEMA_SQL_8ebdb981ad0b

  execute <<~'JRC_SCHEMA_SQL_8bb48bcb8ddb'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" ADD CONSTRAINT "cc_typed_execution_target" CHECK (((attempt_id > 0) AND (target_id > 0) AND ((native_audit_id IS NULL) OR (native_audit_id > 0))));
  JRC_SCHEMA_SQL_8bb48bcb8ddb

  execute <<~'JRC_SCHEMA_SQL_6cbb2ad14ab2'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" DROP CONSTRAINT "cc_typed_execution_trigger";
  JRC_SCHEMA_SQL_6cbb2ad14ab2

  execute <<~'JRC_SCHEMA_SQL_e447ebc284b0'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" ADD CONSTRAINT "cc_typed_execution_trigger" CHECK (((btrim((rule_code)::text) <> ''::text) AND ((trigger_kind)::text = ANY (ARRAY['ending_reason_confirmation'::text, 'ending_action_completion'::text]))));
  JRC_SCHEMA_SQL_e447ebc284b0

  execute <<~'JRC_SCHEMA_SQL_b3c5ee966458'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" DROP CONSTRAINT "cc_typed_execution_type";
  JRC_SCHEMA_SQL_b3c5ee966458

  execute <<~'JRC_SCHEMA_SQL_7388eda046f5'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" ADD CONSTRAINT "cc_typed_execution_type" CHECK (((((operation)::text = 'create_task'::text) AND ((target_type)::text = 'JrcProjects::Task'::text)) OR (((operation)::text = 'create_lead'::text) AND ((target_type)::text = 'JrcCrm::Lead'::text)) OR (((operation)::text = 'create_activity'::text) AND ((target_type)::text = 'JrcCrm::Activity'::text)) OR (((operation)::text = ANY (ARRAY['create_ticket'::text, 'update_ticket'::text])) AND ((target_type)::text = 'JrcServiceDesk::Ticket'::text)) OR (((operation)::text = 'analyze_recording'::text) AND ((target_type)::text = 'JrcContactCenter::EndingNicoReceipt'::text))));
  JRC_SCHEMA_SQL_7388eda046f5

  execute <<~'JRC_SCHEMA_SQL_b382c8198e70'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" DROP CONSTRAINT "cc_typed_execution_version";
  JRC_SCHEMA_SQL_b382c8198e70

  execute <<~'JRC_SCHEMA_SQL_4a5a158ec002'
    ALTER TABLE "jrc_contact_center_ending_destination_executions" ADD CONSTRAINT "cc_typed_execution_version" CHECK (((((destination_kind)::text = 'service_desk'::text) AND (native_version IS NOT NULL) AND (native_version >= 0)) OR (((destination_kind)::text <> 'service_desk'::text) AND (native_version IS NULL))));
  JRC_SCHEMA_SQL_4a5a158ec002

  execute <<~'JRC_SCHEMA_SQL_894b1947531b'
    ALTER TABLE "jrc_contact_center_ending_destination_outcomes" DROP CONSTRAINT "cc_typed_outcome_digest";
  JRC_SCHEMA_SQL_894b1947531b

  execute <<~'JRC_SCHEMA_SQL_9dbb57d680c8'
    ALTER TABLE "jrc_contact_center_ending_destination_outcomes" ADD CONSTRAINT "cc_typed_outcome_digest" CHECK (((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text));
  JRC_SCHEMA_SQL_9dbb57d680c8

  execute <<~'JRC_SCHEMA_SQL_8ef4dd7ee499'
    ALTER TABLE "jrc_contact_center_ending_destination_outcomes" DROP CONSTRAINT "cc_typed_outcome_identity";
  JRC_SCHEMA_SQL_8ef4dd7ee499

  execute <<~'JRC_SCHEMA_SQL_e4a3a237d105'
    ALTER TABLE "jrc_contact_center_ending_destination_outcomes" ADD CONSTRAINT "cc_typed_outcome_identity" CHECK (((account_id > 0) AND (attempt_id > 0)));
  JRC_SCHEMA_SQL_e4a3a237d105

  execute <<~'JRC_SCHEMA_SQL_580c4818d759'
    ALTER TABLE "jrc_contact_center_ending_destination_outcomes" DROP CONSTRAINT "cc_typed_outcome_result";
  JRC_SCHEMA_SQL_580c4818d759

  execute <<~'JRC_SCHEMA_SQL_4d1413337a58'
    ALTER TABLE "jrc_contact_center_ending_destination_outcomes" ADD CONSTRAINT "cc_typed_outcome_result" CHECK (((((outcome)::text = 'succeeded'::text) AND ((result_code)::text = 'completed'::text) AND (execution_id IS NOT NULL) AND (execution_id > 0)) OR (((outcome)::text = 'blocked'::text) AND ((result_code)::text = ANY (ARRAY['authorization_denied'::text, 'reference_unavailable'::text, 'deactivated'::text, 'confirmation_required'::text, 'trigger_pending'::text, 'operation_unavailable'::text])) AND (execution_id IS NULL)) OR (((outcome)::text = 'failed'::text) AND ((result_code)::text = 'destination_failure'::text) AND (execution_id IS NULL))));
  JRC_SCHEMA_SQL_4d1413337a58

  execute <<~'JRC_SCHEMA_SQL_506e067429cc'
    ALTER TABLE "jrc_contact_center_ending_nico_invocations" DROP CONSTRAINT "cc_nico_invocation_call";
  JRC_SCHEMA_SQL_506e067429cc

  execute <<~'JRC_SCHEMA_SQL_2913103e8f93'
    ALTER TABLE "jrc_contact_center_ending_nico_invocations" ADD CONSTRAINT "cc_nico_invocation_call" CHECK (((external_call_id)::text ~ '^[0-9A-Za-z_.:-]{1,255}$'::text));
  JRC_SCHEMA_SQL_2913103e8f93

  execute <<~'JRC_SCHEMA_SQL_8943895cd513'
    ALTER TABLE "jrc_contact_center_ending_nico_invocations" DROP CONSTRAINT "cc_nico_invocation_digests";
  JRC_SCHEMA_SQL_8943895cd513

  execute <<~'JRC_SCHEMA_SQL_0d03681e2dbe'
    ALTER TABLE "jrc_contact_center_ending_nico_invocations" ADD CONSTRAINT "cc_nico_invocation_digests" CHECK ((((integration_sha256)::text ~ '^[0-9a-f]{64}$'::text) AND ((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_0d03681e2dbe

  execute <<~'JRC_SCHEMA_SQL_b1e6ad3f94b1'
    ALTER TABLE "jrc_contact_center_ending_nico_invocations" DROP CONSTRAINT "cc_nico_invocation_identity";
  JRC_SCHEMA_SQL_b1e6ad3f94b1

  execute <<~'JRC_SCHEMA_SQL_29a6d5b0faf4'
    ALTER TABLE "jrc_contact_center_ending_nico_invocations" ADD CONSTRAINT "cc_nico_invocation_identity" CHECK (((account_id > 0) AND (attempt_id > 0) AND (recording_id > 0) AND (call_session_id > 0)));
  JRC_SCHEMA_SQL_29a6d5b0faf4

  execute <<~'JRC_SCHEMA_SQL_7ab52a431ff1'
    ALTER TABLE "jrc_contact_center_ending_nico_invocations" DROP CONSTRAINT "cc_nico_invocation_source";
  JRC_SCHEMA_SQL_7ab52a431ff1

  execute <<~'JRC_SCHEMA_SQL_20f937aa7828'
    ALTER TABLE "jrc_contact_center_ending_nico_invocations" ADD CONSTRAINT "cc_nico_invocation_source" CHECK (((jsonb_typeof(source_evidence) = 'object'::text) AND (octet_length((source_evidence)::text) <= 8192)));
  JRC_SCHEMA_SQL_20f937aa7828

  execute <<~'JRC_SCHEMA_SQL_06e230ba1bed'
    ALTER TABLE "jrc_contact_center_ending_nico_receipts" DROP CONSTRAINT "cc_nico_receipt_analysis";
  JRC_SCHEMA_SQL_06e230ba1bed

  execute <<~'JRC_SCHEMA_SQL_ca98367116e5'
    ALTER TABLE "jrc_contact_center_ending_nico_receipts" ADD CONSTRAINT "cc_nico_receipt_analysis" CHECK ((((analysis_id)::text ~ '^[0-9A-Za-z_.:-]{1,255}$'::text) AND ((registered_call_id)::text ~ '^[0-9A-Za-z_.:-]{1,255}$'::text)));
  JRC_SCHEMA_SQL_ca98367116e5

  execute <<~'JRC_SCHEMA_SQL_6e4290a3704e'
    ALTER TABLE "jrc_contact_center_ending_nico_receipts" DROP CONSTRAINT "cc_nico_receipt_digests";
  JRC_SCHEMA_SQL_6e4290a3704e

  execute <<~'JRC_SCHEMA_SQL_8d528c68d29f'
    ALTER TABLE "jrc_contact_center_ending_nico_receipts" ADD CONSTRAINT "cc_nico_receipt_digests" CHECK ((((analysis_sha256)::text ~ '^[0-9a-f]{64}$'::text) AND ((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text) AND ((observed_audio_sha256 IS NULL) OR ((observed_audio_sha256)::text ~ '^[0-9a-f]{64}$'::text))));
  JRC_SCHEMA_SQL_8d528c68d29f

  execute <<~'JRC_SCHEMA_SQL_87db20474a0c'
    ALTER TABLE "jrc_contact_center_ending_nico_receipts" DROP CONSTRAINT "cc_nico_receipt_identity";
  JRC_SCHEMA_SQL_87db20474a0c

  execute <<~'JRC_SCHEMA_SQL_7e58afbfcba5'
    ALTER TABLE "jrc_contact_center_ending_nico_receipts" ADD CONSTRAINT "cc_nico_receipt_identity" CHECK (((account_id > 0) AND (invocation_id > 0)));
  JRC_SCHEMA_SQL_7e58afbfcba5

  execute <<~'JRC_SCHEMA_SQL_72eca7deaf9e'
    ALTER TABLE "jrc_contact_center_ending_nico_receipts" DROP CONSTRAINT "cc_nico_receipt_source";
  JRC_SCHEMA_SQL_72eca7deaf9e

  execute <<~'JRC_SCHEMA_SQL_a6249fc723c2'
    ALTER TABLE "jrc_contact_center_ending_nico_receipts" ADD CONSTRAINT "cc_nico_receipt_source" CHECK (((jsonb_typeof(source_evidence) = 'object'::text) AND (octet_length((source_evidence)::text) <= 8192)));
  JRC_SCHEMA_SQL_a6249fc723c2

  execute <<~'JRC_SCHEMA_SQL_4fdc59b95dfc'
    ALTER TABLE "jrc_contact_center_ending_notification_deliveries" DROP CONSTRAINT "cc_ending_notification_counter";
  JRC_SCHEMA_SQL_4fdc59b95dfc

  execute <<~'JRC_SCHEMA_SQL_c3a42809d12c'
    ALTER TABLE "jrc_contact_center_ending_notification_deliveries" ADD CONSTRAINT "cc_ending_notification_counter" CHECK (((attempt_count >= 0) AND (lock_version >= 0)));
  JRC_SCHEMA_SQL_c3a42809d12c

  execute <<~'JRC_SCHEMA_SQL_02aec29661b1'
    ALTER TABLE "jrc_contact_center_ending_notification_deliveries" DROP CONSTRAINT "cc_ending_notification_result";
  JRC_SCHEMA_SQL_02aec29661b1

  execute <<~'JRC_SCHEMA_SQL_a7e8103ffbcd'
    ALTER TABLE "jrc_contact_center_ending_notification_deliveries" ADD CONSTRAINT "cc_ending_notification_result" CHECK (((result_code IS NULL) OR ((result_code)::text = ANY (ARRAY['completed'::text, 'authorization_denied'::text, 'reference_unavailable'::text, 'recipient_unassigned'::text, 'deactivated'::text, 'operation_unavailable'::text, 'delivery_failure'::text]))));
  JRC_SCHEMA_SQL_a7e8103ffbcd

  execute <<~'JRC_SCHEMA_SQL_df4c9547e3ba'
    ALTER TABLE "jrc_contact_center_ending_notification_deliveries" DROP CONSTRAINT "cc_ending_notification_state";
  JRC_SCHEMA_SQL_df4c9547e3ba

  execute <<~'JRC_SCHEMA_SQL_4a11569ab28b'
    ALTER TABLE "jrc_contact_center_ending_notification_deliveries" ADD CONSTRAINT "cc_ending_notification_state" CHECK (((state)::text = ANY (ARRAY['pending'::text, 'failed'::text, 'blocked'::text, 'delivered'::text])));
  JRC_SCHEMA_SQL_4a11569ab28b

  execute <<~'JRC_SCHEMA_SQL_abb2e86fa930'
    ALTER TABLE "jrc_contact_center_ending_notification_deliveries" DROP CONSTRAINT "cc_ending_notification_terminal";
  JRC_SCHEMA_SQL_abb2e86fa930

  execute <<~'JRC_SCHEMA_SQL_bf1798559ac8'
    ALTER TABLE "jrc_contact_center_ending_notification_deliveries" ADD CONSTRAINT "cc_ending_notification_terminal" CHECK ((((((state)::text = 'pending'::text) AND (result_code IS NULL) AND (delivered_at IS NULL) AND (recipient_account_user_id IS NULL) AND (recipient_user_id IS NULL) AND (notification_id IS NULL)) OR (((state)::text = ANY (ARRAY['failed'::text, 'blocked'::text])) AND (result_code IS NOT NULL) AND ((result_code)::text <> 'completed'::text) AND (attempt_count > 0) AND (last_attempted_at IS NOT NULL) AND (delivered_at IS NULL) AND (recipient_account_user_id IS NULL) AND (recipient_user_id IS NULL) AND (notification_id IS NULL)) OR (((state)::text = 'delivered'::text) AND ((result_code)::text = 'completed'::text) AND (attempt_count > 0) AND (last_attempted_at IS NOT NULL) AND (delivered_at IS NOT NULL) AND (recipient_account_user_id > 0) AND (recipient_user_id > 0) AND (notification_id > 0))) IS TRUE));
  JRC_SCHEMA_SQL_bf1798559ac8

  execute <<~'JRC_SCHEMA_SQL_7636d2a4a2ec'
    ALTER TABLE "jrc_contact_center_ending_reason_confirmations" DROP CONSTRAINT "cc_ending_confirmation_capture";
  JRC_SCHEMA_SQL_7636d2a4a2ec

  execute <<~'JRC_SCHEMA_SQL_43ae8ba90eca'
    ALTER TABLE "jrc_contact_center_ending_reason_confirmations" ADD CONSTRAINT "cc_ending_confirmation_capture" CHECK (((jsonb_typeof(payload) = 'object'::text) AND (octet_length((payload)::text) <= 16384) AND ((octet_length((request_key)::text) >= 1) AND (octet_length((request_key)::text) <= 120)) AND (btrim((request_key)::text) <> ''::text) AND ((request_key)::text !~ '[[:cntrl:]]'::text)));
  JRC_SCHEMA_SQL_43ae8ba90eca

  execute <<~'JRC_SCHEMA_SQL_3c60a6cb6029'
    ALTER TABLE "jrc_contact_center_ending_reason_confirmations" DROP CONSTRAINT "cc_ending_confirmation_digests";
  JRC_SCHEMA_SQL_3c60a6cb6029

  execute <<~'JRC_SCHEMA_SQL_7a73158d8b13'
    ALTER TABLE "jrc_contact_center_ending_reason_confirmations" ADD CONSTRAINT "cc_ending_confirmation_digests" CHECK ((((input_digest)::text ~ '^[0-9a-f]{64}$'::text) AND ((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_7a73158d8b13

  execute <<~'JRC_SCHEMA_SQL_ec519d51abb2'
    ALTER TABLE "jrc_contact_center_ending_reason_confirmations" DROP CONSTRAINT "cc_ending_confirmation_identity";
  JRC_SCHEMA_SQL_ec519d51abb2

  execute <<~'JRC_SCHEMA_SQL_25b5fc7d2e83'
    ALTER TABLE "jrc_contact_center_ending_reason_confirmations" ADD CONSTRAINT "cc_ending_confirmation_identity" CHECK (((source_qualification_id > 0) AND (actor_account_user_id > 0) AND (actor_user_id > 0) AND (catalogue_id > 0)));
  JRC_SCHEMA_SQL_25b5fc7d2e83

  execute <<~'JRC_SCHEMA_SQL_ca2b8b39cd4a'
    ALTER TABLE "jrc_contact_center_ending_reason_versions" DROP CONSTRAINT "cc_ending_reason_definition";
  JRC_SCHEMA_SQL_ca2b8b39cd4a

  execute <<~'JRC_SCHEMA_SQL_e6dca1e6945d'
    ALTER TABLE "jrc_contact_center_ending_reason_versions" ADD CONSTRAINT "cc_ending_reason_definition" CHECK (((jsonb_typeof(definition) = 'object'::text) AND (octet_length((definition)::text) <= 145000) AND (definition ? 'version'::text) AND (definition ? 'entries'::text) AND (jsonb_typeof((definition -> 'version'::text)) = 'number'::text) AND (((definition ->> 'version'::text))::integer = revision) AND (jsonb_typeof((definition -> 'entries'::text)) = 'array'::text) AND (jsonb_array_length((definition -> 'entries'::text)) <= 100)));
  JRC_SCHEMA_SQL_e6dca1e6945d

  execute <<~'JRC_SCHEMA_SQL_26253b910206'
    ALTER TABLE "jrc_contact_center_ending_reason_versions" DROP CONSTRAINT "cc_ending_reason_identity";
  JRC_SCHEMA_SQL_26253b910206

  execute <<~'JRC_SCHEMA_SQL_1b780a9a9348'
    ALTER TABLE "jrc_contact_center_ending_reason_versions" ADD CONSTRAINT "cc_ending_reason_identity" CHECK (((revision > 0) AND ((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_1b780a9a9348

  execute <<~'JRC_SCHEMA_SQL_5eebabc84119'
    ALTER TABLE "jrc_contact_center_event_inboxes" DROP CONSTRAINT "jrc_cc_event_status";
  JRC_SCHEMA_SQL_5eebabc84119

  execute <<~'JRC_SCHEMA_SQL_3ce4fc6e3d28'
    ALTER TABLE "jrc_contact_center_event_inboxes" ADD CONSTRAINT "jrc_cc_event_status" CHECK (((status)::text = ANY (ARRAY[('pending'::character varying)::text, ('processed'::character varying)::text, ('failed'::character varying)::text, ('ignored'::character varying)::text])));
  JRC_SCHEMA_SQL_3ce4fc6e3d28

  execute <<~'JRC_SCHEMA_SQL_b9074cfb0bd4'
    ALTER TABLE "jrc_contact_center_fallback_events" DROP CONSTRAINT "jrc_cc_fallback_result";
  JRC_SCHEMA_SQL_b9074cfb0bd4

  execute <<~'JRC_SCHEMA_SQL_7a05a3e1a5fd'
    ALTER TABLE "jrc_contact_center_fallback_events" ADD CONSTRAINT "jrc_cc_fallback_result" CHECK (((result)::text = ANY (ARRAY[('requested'::character varying)::text, ('confirmed'::character varying)::text, ('rejected'::character varying)::text, ('failed'::character varying)::text, ('terminal'::character varying)::text])));
  JRC_SCHEMA_SQL_7a05a3e1a5fd

  execute <<~'JRC_SCHEMA_SQL_517143363435'
    ALTER TABLE "jrc_contact_center_ivr_draft_versions" DROP CONSTRAINT "cc_ivr_definition_object";
  JRC_SCHEMA_SQL_517143363435

  execute <<~'JRC_SCHEMA_SQL_0ae6dafa4333'
    ALTER TABLE "jrc_contact_center_ivr_draft_versions" ADD CONSTRAINT "cc_ivr_definition_object" CHECK (((jsonb_typeof(definition) = 'object'::text) AND (octet_length((definition)::text) <= 1048576)));
  JRC_SCHEMA_SQL_0ae6dafa4333

  execute <<~'JRC_SCHEMA_SQL_2c8cf5b0268c'
    ALTER TABLE "jrc_contact_center_ivr_draft_versions" DROP CONSTRAINT "cc_ivr_version_digest";
  JRC_SCHEMA_SQL_2c8cf5b0268c

  execute <<~'JRC_SCHEMA_SQL_a0b9a1cdb69c'
    ALTER TABLE "jrc_contact_center_ivr_draft_versions" ADD CONSTRAINT "cc_ivr_version_digest" CHECK (((integrity_sha256)::text ~ '^[0-9a-f]{64}$'::text));
  JRC_SCHEMA_SQL_a0b9a1cdb69c

  execute <<~'JRC_SCHEMA_SQL_bcd217195e15'
    ALTER TABLE "jrc_contact_center_ivr_draft_versions" DROP CONSTRAINT "cc_ivr_version_state";
  JRC_SCHEMA_SQL_bcd217195e15

  execute <<~'JRC_SCHEMA_SQL_b59f01567ac4'
    ALTER TABLE "jrc_contact_center_ivr_draft_versions" ADD CONSTRAINT "cc_ivr_version_state" CHECK (((revision > 0) AND (btrim((name)::text) <> ''::text) AND ((status)::text = ANY (ARRAY[('draft'::character varying)::text, ('archived'::character varying)::text]))));
  JRC_SCHEMA_SQL_b59f01567ac4

  execute <<~'JRC_SCHEMA_SQL_3df6b9e93c98'
    ALTER TABLE "jrc_contact_center_ivr_drafts" DROP CONSTRAINT "cc_ivr_draft_scope_object";
  JRC_SCHEMA_SQL_3df6b9e93c98

  execute <<~'JRC_SCHEMA_SQL_a3d0aa4829c3'
    ALTER TABLE "jrc_contact_center_ivr_drafts" ADD CONSTRAINT "cc_ivr_draft_scope_object" CHECK ((jsonb_typeof(scope_snapshot) = 'object'::text));
  JRC_SCHEMA_SQL_a3d0aa4829c3

  execute <<~'JRC_SCHEMA_SQL_ad5f36df1c28'
    ALTER TABLE "jrc_contact_center_pause_approval_reviews" DROP CONSTRAINT "cc_pause_approval_review_capture";
  JRC_SCHEMA_SQL_ad5f36df1c28

  execute <<~'JRC_SCHEMA_SQL_04d6cb107dcd'
    ALTER TABLE "jrc_contact_center_pause_approval_reviews" ADD CONSTRAINT "cc_pause_approval_review_capture" CHECK ((((context_digest)::text ~ '^[0-9a-f]{64}$'::text) AND (jsonb_typeof(payload) = 'object'::text)));
  JRC_SCHEMA_SQL_04d6cb107dcd

  execute <<~'JRC_SCHEMA_SQL_c4843a9ab073'
    ALTER TABLE "jrc_contact_center_pause_approval_reviews" DROP CONSTRAINT "cc_pause_approval_review_identity";
  JRC_SCHEMA_SQL_c4843a9ab073

  execute <<~'JRC_SCHEMA_SQL_b52259565de8'
    ALTER TABLE "jrc_contact_center_pause_approval_reviews" ADD CONSTRAINT "cc_pause_approval_review_identity" CHECK (((deferred_pause_request_id > 0) AND (actor_account_user_id > 0) AND (actor_user_id > 0)));
  JRC_SCHEMA_SQL_b52259565de8

  execute <<~'JRC_SCHEMA_SQL_2fbf7bca6d19'
    ALTER TABLE "jrc_contact_center_pause_approval_scopes" DROP CONSTRAINT "cc_pause_approval_scope_capture";
  JRC_SCHEMA_SQL_2fbf7bca6d19

  execute <<~'JRC_SCHEMA_SQL_39ed1f8562b5'
    ALTER TABLE "jrc_contact_center_pause_approval_scopes" ADD CONSTRAINT "cc_pause_approval_scope_capture" CHECK (((issuer_company_id > 0) AND ((business_unit_id IS NULL) OR (business_unit_id > 0)) AND (jsonb_typeof(unit_ids) = 'array'::text)));
  JRC_SCHEMA_SQL_39ed1f8562b5

  execute <<~'JRC_SCHEMA_SQL_4e5cc493b9ec'
    ALTER TABLE "jrc_contact_center_qualification_forms" DROP CONSTRAINT "jrc_cc_qualification_forms_bounds";
  JRC_SCHEMA_SQL_4e5cc493b9ec

  execute <<~'JRC_SCHEMA_SQL_dfdb690805ee'
    ALTER TABLE "jrc_contact_center_qualification_forms" ADD CONSTRAINT "jrc_cc_qualification_forms_bounds" CHECK (((octet_length((snapshot)::text) <= 262144) AND (octet_length((answers)::text) <= 262144)));
  JRC_SCHEMA_SQL_dfdb690805ee

  execute <<~'JRC_SCHEMA_SQL_337122031b2b'
    ALTER TABLE "jrc_contact_center_qualification_forms" DROP CONSTRAINT "jrc_cc_qualification_forms_objects";
  JRC_SCHEMA_SQL_337122031b2b

  execute <<~'JRC_SCHEMA_SQL_e322d2266480'
    ALTER TABLE "jrc_contact_center_qualification_forms" ADD CONSTRAINT "jrc_cc_qualification_forms_objects" CHECK (COALESCE(((jsonb_typeof(snapshot) = 'object'::text) AND (jsonb_typeof(answers) = 'object'::text)), false));
  JRC_SCHEMA_SQL_e322d2266480

  execute <<~'JRC_SCHEMA_SQL_07e1dda99a18'
    ALTER TABLE "jrc_contact_center_qualifications" DROP CONSTRAINT "jrc_cc_qualification_completion";
  JRC_SCHEMA_SQL_07e1dda99a18

  execute <<~'JRC_SCHEMA_SQL_872dd64e6165'
    ALTER TABLE "jrc_contact_center_qualifications" ADD CONSTRAINT "jrc_cc_qualification_completion" CHECK (((started_at IS NULL) OR ((acw_limit_seconds > 0) AND ((completed_at IS NULL) OR ((completed_at >= started_at) AND (length(TRIM(BOTH FROM reason_code)) > 0) AND (length(TRIM(BOTH FROM outcome_code)) > 0))))));
  JRC_SCHEMA_SQL_872dd64e6165

  execute <<~'JRC_SCHEMA_SQL_462190402b09'
    ALTER TABLE "jrc_contact_center_qualifications" DROP CONSTRAINT "jrc_cc_qualification_target";
  JRC_SCHEMA_SQL_462190402b09

  execute <<~'JRC_SCHEMA_SQL_fcfd5becb18a'
    ALTER TABLE "jrc_contact_center_qualifications" ADD CONSTRAINT "jrc_cc_qualification_target" CHECK (((((channel)::text = 'voice'::text) AND (call_session_id IS NOT NULL) AND (conversation_id IS NULL)) OR (((channel)::text = 'whatsapp'::text) AND (conversation_id IS NOT NULL) AND (call_session_id IS NULL))));
  JRC_SCHEMA_SQL_fcfd5becb18a

  execute <<~'JRC_SCHEMA_SQL_a27941421ffc'
    ALTER TABLE "jrc_contact_center_quality_review_revisions" DROP CONSTRAINT "cc_quality_review_content";
  JRC_SCHEMA_SQL_a27941421ffc

  execute <<~'JRC_SCHEMA_SQL_b2df6b55ed72'
    ALTER TABLE "jrc_contact_center_quality_review_revisions" ADD CONSTRAINT "cc_quality_review_content" CHECK (COALESCE(((jsonb_typeof((reviewed_values -> 'adjusted_themes'::text)) = 'array'::text) AND (jsonb_typeof((reviewed_values -> 'recommendation_ids'::text)) = 'array'::text) AND (jsonb_typeof((reviewed_values -> 'adjusted_summary'::text)) = 'string'::text)), false));
  JRC_SCHEMA_SQL_b2df6b55ed72

  execute <<~'JRC_SCHEMA_SQL_a7d77c40f4c5'
    ALTER TABLE "jrc_contact_center_quality_review_revisions" DROP CONSTRAINT "cc_quality_review_fingerprints";
  JRC_SCHEMA_SQL_a7d77c40f4c5

  execute <<~'JRC_SCHEMA_SQL_479df93e789b'
    ALTER TABLE "jrc_contact_center_quality_review_revisions" ADD CONSTRAINT "cc_quality_review_fingerprints" CHECK ((((source_sha256)::text ~ '^[0-9a-f]{64}$'::text) AND ((input_sha256)::text ~ '^[0-9a-f]{64}$'::text)));
  JRC_SCHEMA_SQL_479df93e789b

  execute <<~'JRC_SCHEMA_SQL_b7ea4423118d'
    ALTER TABLE "jrc_contact_center_quality_review_revisions" DROP CONSTRAINT "cc_quality_review_identity";
  JRC_SCHEMA_SQL_b7ea4423118d

  execute <<~'JRC_SCHEMA_SQL_5b48d0dc7acb'
    ALTER TABLE "jrc_contact_center_quality_review_revisions" ADD CONSTRAINT "cc_quality_review_identity" CHECK (((account_id > 0) AND (recording_id > 0) AND (call_session_id > 0) AND (actor_account_user_id > 0) AND (actor_user_id > 0) AND (revision > 0)));
  JRC_SCHEMA_SQL_5b48d0dc7acb

  execute <<~'JRC_SCHEMA_SQL_a684d82cebd0'
    ALTER TABLE "jrc_contact_center_quality_review_revisions" DROP CONSTRAINT "cc_quality_review_objects";
  JRC_SCHEMA_SQL_a684d82cebd0

  execute <<~'JRC_SCHEMA_SQL_4faa7745b440'
    ALTER TABLE "jrc_contact_center_quality_review_revisions" ADD CONSTRAINT "cc_quality_review_objects" CHECK (((jsonb_typeof(original_analysis) = 'object'::text) AND (jsonb_typeof(reviewed_values) = 'object'::text) AND (jsonb_typeof(scope_snapshot) = 'object'::text)));
  JRC_SCHEMA_SQL_4faa7745b440

  execute <<~'JRC_SCHEMA_SQL_a5b011ded7fb'
    ALTER TABLE "jrc_contact_center_quality_review_revisions" DROP CONSTRAINT "cc_quality_review_reason";
  JRC_SCHEMA_SQL_a5b011ded7fb

  execute <<~'JRC_SCHEMA_SQL_b3d0652aabd3'
    ALTER TABLE "jrc_contact_center_quality_review_revisions" ADD CONSTRAINT "cc_quality_review_reason" CHECK (COALESCE((((reviewed_values ->> 'classification'::text) = ANY (ARRAY['positive'::text, 'neutral'::text, 'negative'::text])) AND (jsonb_typeof((reviewed_values -> 'justification'::text)) = 'string'::text) AND (btrim((reviewed_values ->> 'justification'::text)) <> ''::text)), false));
  JRC_SCHEMA_SQL_b3d0652aabd3

  execute <<~'JRC_SCHEMA_SQL_e1652bb2285f'
    ALTER TABLE "jrc_contact_center_queue_memberships" DROP CONSTRAINT "jrc_cc_membership_priority";
  JRC_SCHEMA_SQL_e1652bb2285f

  execute <<~'JRC_SCHEMA_SQL_881b9ae825c0'
    ALTER TABLE "jrc_contact_center_queue_memberships" ADD CONSTRAINT "jrc_cc_membership_priority" CHECK ((priority > 0));
  JRC_SCHEMA_SQL_881b9ae825c0

  execute <<~'JRC_SCHEMA_SQL_a8a0c402d7af'
    ALTER TABLE "jrc_contact_center_queue_memberships" DROP CONSTRAINT "jrc_cc_membership_role";
  JRC_SCHEMA_SQL_a8a0c402d7af

  execute <<~'JRC_SCHEMA_SQL_8e49545b93b8'
    ALTER TABLE "jrc_contact_center_queue_memberships" ADD CONSTRAINT "jrc_cc_membership_role" CHECK (((role)::text = ANY (ARRAY[('agent'::character varying)::text, ('supervisor'::character varying)::text])));
  JRC_SCHEMA_SQL_8e49545b93b8

  execute <<~'JRC_SCHEMA_SQL_24bdb771085d'
    ALTER TABLE "jrc_contact_center_queue_memberships" DROP CONSTRAINT "jrc_cc_membership_window";
  JRC_SCHEMA_SQL_24bdb771085d

  execute <<~'JRC_SCHEMA_SQL_21eb531500e6'
    ALTER TABLE "jrc_contact_center_queue_memberships" ADD CONSTRAINT "jrc_cc_membership_window" CHECK (((ends_at IS NULL) OR (starts_at IS NULL) OR (ends_at > starts_at)));
  JRC_SCHEMA_SQL_21eb531500e6

  execute <<~'JRC_SCHEMA_SQL_72ea2b2cd37e'
    ALTER TABLE "jrc_contact_center_queues" DROP CONSTRAINT "jrc_cc_queues_status";
  JRC_SCHEMA_SQL_72ea2b2cd37e

  execute <<~'JRC_SCHEMA_SQL_9b542e7d0967'
    ALTER TABLE "jrc_contact_center_queues" ADD CONSTRAINT "jrc_cc_queues_status" CHECK (((status)::text = ANY (ARRAY[('active'::character varying)::text, ('inactive'::character varying)::text])));
  JRC_SCHEMA_SQL_9b542e7d0967

  execute <<~'JRC_SCHEMA_SQL_1c6b1248eccf'
    ALTER TABLE "jrc_contact_center_queues" DROP CONSTRAINT "jrc_cc_queues_wait";
  JRC_SCHEMA_SQL_1c6b1248eccf

  execute <<~'JRC_SCHEMA_SQL_761d97d85eea'
    ALTER TABLE "jrc_contact_center_queues" ADD CONSTRAINT "jrc_cc_queues_wait" CHECK (((max_wait_seconds IS NULL) OR (max_wait_seconds > 0)));
  JRC_SCHEMA_SQL_761d97d85eea

  execute <<~'JRC_SCHEMA_SQL_6e93d51895f2'
    ALTER TABLE "jrc_contact_center_recording_links" DROP CONSTRAINT "jrc_cc_recording_duration";
  JRC_SCHEMA_SQL_6e93d51895f2

  execute <<~'JRC_SCHEMA_SQL_64d9129aac34'
    ALTER TABLE "jrc_contact_center_recording_links" ADD CONSTRAINT "jrc_cc_recording_duration" CHECK (((duration_seconds IS NULL) OR (duration_seconds >= 0)));
  JRC_SCHEMA_SQL_64d9129aac34

  execute <<~'JRC_SCHEMA_SQL_ac8ed794fee5'
    ALTER TABLE "jrc_contact_center_recording_links" DROP CONSTRAINT "jrc_cc_recording_status";
  JRC_SCHEMA_SQL_ac8ed794fee5

  execute <<~'JRC_SCHEMA_SQL_aec5b54305bf'
    ALTER TABLE "jrc_contact_center_recording_links" ADD CONSTRAINT "jrc_cc_recording_status" CHECK (((status)::text = ANY (ARRAY[('pending'::character varying)::text, ('available'::character varying)::text, ('expired'::character varying)::text, ('revoked'::character varying)::text])));
  JRC_SCHEMA_SQL_aec5b54305bf

  execute <<~'JRC_SCHEMA_SQL_894098599002'
    ALTER TABLE "jrc_contact_center_recording_task_links" DROP CONSTRAINT "cc_recording_task_fingerprint";
  JRC_SCHEMA_SQL_894098599002

  execute <<~'JRC_SCHEMA_SQL_fd4a2da0e01a'
    ALTER TABLE "jrc_contact_center_recording_task_links" ADD CONSTRAINT "cc_recording_task_fingerprint" CHECK (((request_fingerprint)::text ~ '^[0-9a-f]{64}$'::text));
  JRC_SCHEMA_SQL_fd4a2da0e01a

  execute <<~'JRC_SCHEMA_SQL_71e92fcb20f2'
    ALTER TABLE "jrc_contact_center_recording_task_links" DROP CONSTRAINT "cc_recording_task_identity";
  JRC_SCHEMA_SQL_71e92fcb20f2

  execute <<~'JRC_SCHEMA_SQL_8f6b6420764d'
    ALTER TABLE "jrc_contact_center_recording_task_links" ADD CONSTRAINT "cc_recording_task_identity" CHECK (((account_id > 0) AND (recording_id > 0) AND (call_session_id > 0) AND (project_id > 0) AND (task_id > 0) AND (created_by_id > 0) AND (actor_account_user_id > 0)));
  JRC_SCHEMA_SQL_8f6b6420764d

  execute <<~'JRC_SCHEMA_SQL_fd86bb184a25'
    ALTER TABLE "jrc_contact_center_recording_task_links" DROP CONSTRAINT "cc_recording_task_scope";
  JRC_SCHEMA_SQL_fd86bb184a25

  execute <<~'JRC_SCHEMA_SQL_079de651c4d0'
    ALTER TABLE "jrc_contact_center_recording_task_links" ADD CONSTRAINT "cc_recording_task_scope" CHECK ((jsonb_typeof(scope_snapshot) = 'object'::text));
  JRC_SCHEMA_SQL_079de651c4d0

  execute <<~'JRC_SCHEMA_SQL_4e2d6a439a8c'
    ALTER TABLE "jrc_contact_center_routing_rules" DROP CONSTRAINT "jrc_cc_routing_kind";
  JRC_SCHEMA_SQL_4e2d6a439a8c

  execute <<~'JRC_SCHEMA_SQL_06c051e70538'
    ALTER TABLE "jrc_contact_center_routing_rules" ADD CONSTRAINT "jrc_cc_routing_kind" CHECK (((kind)::text = ANY (ARRAY[('ddd'::character varying)::text, ('customer'::character varying)::text, ('portfolio'::character varying)::text, ('service'::character varying)::text, ('fallback'::character varying)::text])));
  JRC_SCHEMA_SQL_06c051e70538

  execute <<~'JRC_SCHEMA_SQL_e75acf7a9656'
    ALTER TABLE "jrc_contact_center_routing_rules" DROP CONSTRAINT "jrc_cc_routing_state";
  JRC_SCHEMA_SQL_e75acf7a9656

  execute <<~'JRC_SCHEMA_SQL_91c7b23ac542'
    ALTER TABLE "jrc_contact_center_routing_rules" ADD CONSTRAINT "jrc_cc_routing_state" CHECK (((state)::text = ANY (ARRAY[('draft'::character varying)::text, ('published'::character varying)::text, ('retired'::character varying)::text])));
  JRC_SCHEMA_SQL_91c7b23ac542

  execute <<~'JRC_SCHEMA_SQL_e0a5206778be'
    ALTER TABLE "jrc_contact_center_routing_rules" DROP CONSTRAINT "jrc_cc_routing_target";
  JRC_SCHEMA_SQL_e0a5206778be

  execute <<~'JRC_SCHEMA_SQL_9fc9a8eec00f'
    ALTER TABLE "jrc_contact_center_routing_rules" ADD CONSTRAINT "jrc_cc_routing_target" CHECK (((target_unit_id IS NOT NULL) OR (target_queue_id IS NOT NULL)));
  JRC_SCHEMA_SQL_9fc9a8eec00f

  execute <<~'JRC_SCHEMA_SQL_f89862248f95'
    ALTER TABLE "jrc_contact_center_routing_rules" DROP CONSTRAINT "jrc_cc_routing_window";
  JRC_SCHEMA_SQL_f89862248f95

  execute <<~'JRC_SCHEMA_SQL_8d20c20bf4e2'
    ALTER TABLE "jrc_contact_center_routing_rules" ADD CONSTRAINT "jrc_cc_routing_window" CHECK (((ends_at IS NULL) OR (starts_at IS NULL) OR (ends_at > starts_at)));
  JRC_SCHEMA_SQL_8d20c20bf4e2

  execute <<~'JRC_SCHEMA_SQL_07710c223a89'
    ALTER TABLE "jrc_contact_center_team_states" DROP CONSTRAINT "cc_team_state_revision_nonnegative";
  JRC_SCHEMA_SQL_07710c223a89

  execute <<~'JRC_SCHEMA_SQL_5edb79be35ea'
    ALTER TABLE "jrc_contact_center_team_states" ADD CONSTRAINT "cc_team_state_revision_nonnegative" CHECK ((lock_version >= 0));
  JRC_SCHEMA_SQL_5edb79be35ea

  execute <<~'JRC_SCHEMA_SQL_b1e9dceab064'
    ALTER TABLE "jrc_contact_center_team_supervisions" DROP CONSTRAINT "cc_team_supervision_kind";
  JRC_SCHEMA_SQL_b1e9dceab064

  execute <<~'JRC_SCHEMA_SQL_a5e413d36d42'
    ALTER TABLE "jrc_contact_center_team_supervisions" ADD CONSTRAINT "cc_team_supervision_kind" CHECK ((kind = ANY (ARRAY['primary'::text, 'additional'::text])));
  JRC_SCHEMA_SQL_a5e413d36d42

  execute <<~'JRC_SCHEMA_SQL_5a0cbe71096b'
    ALTER TABLE "jrc_contact_center_units" DROP CONSTRAINT "jrc_cc_units_kind";
  JRC_SCHEMA_SQL_5a0cbe71096b

  execute <<~'JRC_SCHEMA_SQL_35a087beec42'
    ALTER TABLE "jrc_contact_center_units" ADD CONSTRAINT "jrc_cc_units_kind" CHECK (((kind)::text = ANY (ARRAY[('sac'::character varying)::text, ('finance'::character varying)::text, ('coe'::character varying)::text, ('administrative'::character varying)::text])));
  JRC_SCHEMA_SQL_35a087beec42

  execute <<~'JRC_SCHEMA_SQL_f4381e7a2eec'
    ALTER TABLE "jrc_contact_center_units" DROP CONSTRAINT "jrc_cc_units_status";
  JRC_SCHEMA_SQL_f4381e7a2eec

  execute <<~'JRC_SCHEMA_SQL_a02868492144'
    ALTER TABLE "jrc_contact_center_units" ADD CONSTRAINT "jrc_cc_units_status" CHECK (((status)::text = ANY (ARRAY[('active'::character varying)::text, ('inactive'::character varying)::text])));
  JRC_SCHEMA_SQL_a02868492144

  execute <<~'JRC_SCHEMA_SQL_e17fa63b3555'
    ALTER TABLE "jrc_crm_backoffice_requests" DROP CONSTRAINT "backoffice_workflow_version";
  JRC_SCHEMA_SQL_e17fa63b3555

  execute <<~'JRC_SCHEMA_SQL_84e0ddebc6ba'
    ALTER TABLE "jrc_crm_backoffice_requests" ADD CONSTRAINT "backoffice_workflow_version" CHECK ((workflow_version = ANY (ARRAY[1, 2])));
  JRC_SCHEMA_SQL_84e0ddebc6ba

  execute <<~'JRC_SCHEMA_SQL_9f52f87a5903'
    ALTER TABLE "jrc_crm_team_scopes" DROP CONSTRAINT "jrc_crm_team_scope_shape";
  JRC_SCHEMA_SQL_9f52f87a5903

  execute <<~'JRC_SCHEMA_SQL_e85407e90599'
    ALTER TABLE "jrc_crm_team_scopes" ADD CONSTRAINT "jrc_crm_team_scope_shape" CHECK (((((scope)::text = 'GROUP'::text) AND (company_id IS NULL) AND (business_unit_id IS NULL)) OR (((scope)::text = 'COMPANY'::text) AND (company_id IS NOT NULL) AND (business_unit_id IS NULL)) OR (((scope)::text = 'BUSINESS_UNIT'::text) AND (business_unit_id IS NOT NULL))));
  JRC_SCHEMA_SQL_e85407e90599

  execute <<~'JRC_SCHEMA_SQL_951e88aa7e3a'
    ALTER TABLE "jrc_crm_user_business_units" DROP CONSTRAINT "jrc_crm_user_scope_shape";
  JRC_SCHEMA_SQL_951e88aa7e3a

  execute <<~'JRC_SCHEMA_SQL_420781fa3e18'
    ALTER TABLE "jrc_crm_user_business_units" ADD CONSTRAINT "jrc_crm_user_scope_shape" CHECK (((structure_managed = false) OR (((scope)::text = 'GROUP'::text) AND (company_id IS NULL) AND (business_unit_id IS NULL)) OR (((scope)::text = 'COMPANY'::text) AND (company_id IS NOT NULL) AND (business_unit_id IS NULL)) OR (((scope)::text = 'BUSINESS_UNIT'::text) AND (business_unit_id IS NOT NULL))));
  JRC_SCHEMA_SQL_420781fa3e18

  execute <<~'JRC_SCHEMA_SQL_aa30d3603065'
    ALTER TABLE "jrc_customer_segment_overrides" DROP CONSTRAINT "customer_segment_override_mode";
  JRC_SCHEMA_SQL_aa30d3603065

  execute <<~'JRC_SCHEMA_SQL_84466d22041d'
    ALTER TABLE "jrc_customer_segment_overrides" ADD CONSTRAINT "customer_segment_override_mode" CHECK (((mode)::text = ANY (ARRAY[('include'::character varying)::text, ('exclude'::character varying)::text])));
  JRC_SCHEMA_SQL_84466d22041d

  execute <<~'JRC_SCHEMA_SQL_0e72ee9a6c66'
    ALTER TABLE "jrc_customer_segment_overrides" DROP CONSTRAINT "customer_segment_override_subject";
  JRC_SCHEMA_SQL_0e72ee9a6c66

  execute <<~'JRC_SCHEMA_SQL_a2d7aa0d92a8'
    ALTER TABLE "jrc_customer_segment_overrides" ADD CONSTRAINT "customer_segment_override_subject" CHECK (((company_id IS NULL) <> (contact_id IS NULL)));
  JRC_SCHEMA_SQL_a2d7aa0d92a8

  execute <<~'JRC_SCHEMA_SQL_d4d76c567b5a'
    ALTER TABLE "jrc_customer_signing_identities" DROP CONSTRAINT "jrc_signing_identity_revision";
  JRC_SCHEMA_SQL_d4d76c567b5a

  execute <<~'JRC_SCHEMA_SQL_18d7decb754b'
    ALTER TABLE "jrc_customer_signing_identities" ADD CONSTRAINT "jrc_signing_identity_revision" CHECK ((revision > 0));
  JRC_SCHEMA_SQL_18d7decb754b

  execute <<~'JRC_SCHEMA_SQL_85ae7712a05a'
    ALTER TABLE "jrc_customer_taxonomies" DROP CONSTRAINT "customer_segment_selection_mode";
  JRC_SCHEMA_SQL_85ae7712a05a

  execute <<~'JRC_SCHEMA_SQL_79f723143e9e'
    ALTER TABLE "jrc_customer_taxonomies" ADD CONSTRAINT "customer_segment_selection_mode" CHECK (((selection_mode)::text = ANY (ARRAY[('classification'::character varying)::text, ('dynamic'::character varying)::text])));
  JRC_SCHEMA_SQL_79f723143e9e

  execute <<~'JRC_SCHEMA_SQL_671721cc05e2'
    ALTER TABLE "jrc_customer_taxonomies" DROP CONSTRAINT "jrc_customer_taxonomy_kind";
  JRC_SCHEMA_SQL_671721cc05e2

  execute <<~'JRC_SCHEMA_SQL_48ff579ed98d'
    ALTER TABLE "jrc_customer_taxonomies" ADD CONSTRAINT "jrc_customer_taxonomy_kind" CHECK (((kind)::text = 'segment'::text));
  JRC_SCHEMA_SQL_48ff579ed98d

  execute <<~'JRC_SCHEMA_SQL_f3468a0087c5'
    ALTER TABLE "jrc_flow_effect_receipts" DROP CONSTRAINT "jrc_effect_domain_result";
  JRC_SCHEMA_SQL_f3468a0087c5

  execute <<~'JRC_SCHEMA_SQL_a0480af6c93f'
    ALTER TABLE "jrc_flow_effect_receipts" ADD CONSTRAINT "jrc_effect_domain_result" CHECK (((((operation)::text = 'domain'::text) = (domain_result IS NOT NULL)) AND ((domain_result IS NULL) OR ((jsonb_typeof(domain_result) = 'object'::text) AND (octet_length((domain_result)::text) <= 4096)))));
  JRC_SCHEMA_SQL_a0480af6c93f

  execute <<~'JRC_SCHEMA_SQL_d7a78e01a619'
    ALTER TABLE "jrc_flow_effect_receipts" DROP CONSTRAINT "jrc_effect_message";
  JRC_SCHEMA_SQL_d7a78e01a619

  execute <<~'JRC_SCHEMA_SQL_8fa67a6a8b7a'
    ALTER TABLE "jrc_flow_effect_receipts" ADD CONSTRAINT "jrc_effect_message" CHECK ((((operation)::text = 'note'::text) = (message_id IS NOT NULL)));
  JRC_SCHEMA_SQL_8fa67a6a8b7a

  execute <<~'JRC_SCHEMA_SQL_c6c8b33227c6'
    ALTER TABLE "jrc_flow_effect_receipts" DROP CONSTRAINT "jrc_effect_operation";
  JRC_SCHEMA_SQL_c6c8b33227c6

  execute <<~'JRC_SCHEMA_SQL_bf43c37189f7'
    ALTER TABLE "jrc_flow_effect_receipts" ADD CONSTRAINT "jrc_effect_operation" CHECK (((operation)::text = ANY (ARRAY[('tag'::character varying)::text, ('attribute'::character varying)::text, ('note'::character varying)::text, ('resolve'::character varying)::text, ('domain'::character varying)::text])));
  JRC_SCHEMA_SQL_bf43c37189f7

  execute <<~'JRC_SCHEMA_SQL_f7687db7a9cf'
    ALTER TABLE "jrc_flow_effect_receipts" DROP CONSTRAINT "jrc_effect_resource";
  JRC_SCHEMA_SQL_f7687db7a9cf

  execute <<~'JRC_SCHEMA_SQL_808c0e830c46'
    ALTER TABLE "jrc_flow_effect_receipts" ADD CONSTRAINT "jrc_effect_resource" CHECK (((((operation)::text = ANY (ARRAY[('tag'::character varying)::text, ('attribute'::character varying)::text])) AND (resource_id IS NOT NULL) AND (resource_revision IS NOT NULL)) OR (((operation)::text <> ALL (ARRAY[('tag'::character varying)::text, ('attribute'::character varying)::text])) AND (resource_id IS NULL) AND (resource_revision IS NULL))));
  JRC_SCHEMA_SQL_808c0e830c46

  execute <<~'JRC_SCHEMA_SQL_a37f4c63bd48'
    ALTER TABLE "jrc_flow_effect_receipts" DROP CONSTRAINT "jrc_effect_revision";
  JRC_SCHEMA_SQL_a37f4c63bd48

  execute <<~'JRC_SCHEMA_SQL_91ad7d59ee3a'
    ALTER TABLE "jrc_flow_effect_receipts" ADD CONSTRAINT "jrc_effect_revision" CHECK (((control_revision_before >= 0) AND (control_revision_after >= control_revision_before)));
  JRC_SCHEMA_SQL_91ad7d59ee3a

  execute <<~'JRC_SCHEMA_SQL_bf84ce6bd681'
    ALTER TABLE "jrc_flow_native_bindings" DROP CONSTRAINT "jrc_flow_binding_transport_revision";
  JRC_SCHEMA_SQL_bf84ce6bd681

  execute <<~'JRC_SCHEMA_SQL_3fa62a97b271'
    ALTER TABLE "jrc_flow_native_bindings" ADD CONSTRAINT "jrc_flow_binding_transport_revision" CHECK ((((transport)::text = ANY (ARRAY[('BROKER_TRANSPORT'::character varying)::text, ('CENTRAL_TRANSPORT'::character varying)::text])) AND (registration_revision > 0)));
  JRC_SCHEMA_SQL_3fa62a97b271

  execute <<~'JRC_SCHEMA_SQL_33fe2fa6e256'
    ALTER TABLE "jrc_flow_native_configurations" DROP CONSTRAINT "jrc_flow_configuration_revisions_positive";
  JRC_SCHEMA_SQL_33fe2fa6e256

  execute <<~'JRC_SCHEMA_SQL_45bd5aa0607d'
    ALTER TABLE "jrc_flow_native_configurations" ADD CONSTRAINT "jrc_flow_configuration_revisions_positive" CHECK (((revision > 0) AND (credential_revision > 0) AND (destination_revision > 0) AND (account_credential_version > 0)));
  JRC_SCHEMA_SQL_45bd5aa0607d

  execute <<~'JRC_SCHEMA_SQL_6ae2f6b87f4a'
    ALTER TABLE "jrc_flow_native_installations" DROP CONSTRAINT "jrc_flow_installation_active_complete";
  JRC_SCHEMA_SQL_6ae2f6b87f4a

  execute <<~'JRC_SCHEMA_SQL_d55cda38c094'
    ALTER TABLE "jrc_flow_native_installations" ADD CONSTRAINT "jrc_flow_installation_active_complete" CHECK ((((state)::text <> ALL (ARRAY[('ACTIVE'::character varying)::text, ('RENEWING'::character varying)::text])) OR ((encrypted_grant IS NOT NULL) AND (expires_at IS NOT NULL))));
  JRC_SCHEMA_SQL_d55cda38c094

  execute <<~'JRC_SCHEMA_SQL_eafb18ccf769'
    ALTER TABLE "jrc_flow_native_installations" DROP CONSTRAINT "jrc_flow_installation_revoked_cipher";
  JRC_SCHEMA_SQL_eafb18ccf769

  execute <<~'JRC_SCHEMA_SQL_e5c65d1935f5'
    ALTER TABLE "jrc_flow_native_installations" ADD CONSTRAINT "jrc_flow_installation_revoked_cipher" CHECK ((((state)::text <> 'REVOKED'::text) OR ((encrypted_grant IS NULL) AND (encrypted_callback = ''::text) AND (encrypted_renew_callback IS NULL) AND (revoked_at IS NOT NULL))));
  JRC_SCHEMA_SQL_e5c65d1935f5

  execute <<~'JRC_SCHEMA_SQL_b50bee7f49ef'
    ALTER TABLE "jrc_flow_native_installations" DROP CONSTRAINT "jrc_flow_installation_valid";
  JRC_SCHEMA_SQL_b50bee7f49ef

  execute <<~'JRC_SCHEMA_SQL_2c9bd3d97f2d'
    ALTER TABLE "jrc_flow_native_installations" ADD CONSTRAINT "jrc_flow_installation_valid" CHECK (((generation > 0) AND ((state)::text = ANY (ARRAY[('PENDING'::character varying)::text, ('ACTIVE'::character varying)::text, ('RENEWING'::character varying)::text, ('UNKNOWN'::character varying)::text, ('REVOKED'::character varying)::text])) AND ((tuple_digest)::text ~ '^[a-f0-9]{64}$'::text) AND ((callback_digest)::text ~ '^[a-f0-9]{64}$'::text)));
  JRC_SCHEMA_SQL_2c9bd3d97f2d

  execute <<~'JRC_SCHEMA_SQL_2ee96ed22d4b'
    ALTER TABLE "jrc_flow_native_registrations" DROP CONSTRAINT "jrc_flow_active_registration_complete";
  JRC_SCHEMA_SQL_2ee96ed22d4b

  execute <<~'JRC_SCHEMA_SQL_27391a4224df'
    ALTER TABLE "jrc_flow_native_registrations" ADD CONSTRAINT "jrc_flow_active_registration_complete" CHECK ((((state)::text <> 'ACTIVE'::text) OR ((broker_registration_id IS NOT NULL) AND (broker_registration_revision > 0) AND (callback_digest IS NOT NULL) AND (encrypted_outbound_credential IS NOT NULL) AND (encrypted_pending_callback IS NULL))));
  JRC_SCHEMA_SQL_27391a4224df

  execute <<~'JRC_SCHEMA_SQL_f80a1fd7d7a7'
    ALTER TABLE "jrc_flow_native_registrations" DROP CONSTRAINT "jrc_flow_revisions_positive";
  JRC_SCHEMA_SQL_f80a1fd7d7a7

  execute <<~'JRC_SCHEMA_SQL_a09113f1fc4b'
    ALTER TABLE "jrc_flow_native_registrations" ADD CONSTRAINT "jrc_flow_revisions_positive" CHECK (((revision > 0) AND (credential_revision > 0) AND (destination_revision > 0) AND (account_credential_version > 0)));
  JRC_SCHEMA_SQL_a09113f1fc4b

  execute <<~'JRC_SCHEMA_SQL_1added38ad59'
    ALTER TABLE "jrc_flow_native_registrations" DROP CONSTRAINT "jrc_flow_revoked_keys_removed";
  JRC_SCHEMA_SQL_1added38ad59

  execute <<~'JRC_SCHEMA_SQL_496845bfbb16'
    ALTER TABLE "jrc_flow_native_registrations" ADD CONSTRAINT "jrc_flow_revoked_keys_removed" CHECK ((((state)::text <> ALL (ARRAY[('CANCELED'::character varying)::text, ('REVOKED'::character varying)::text])) OR ((callback_digest IS NULL) AND (encrypted_outbound_credential IS NULL) AND (encrypted_pending_callback IS NULL) AND (revoked_at IS NOT NULL))));
  JRC_SCHEMA_SQL_496845bfbb16

  execute <<~'JRC_SCHEMA_SQL_e95bbae02b0a'
    ALTER TABLE "jrc_flow_native_registrations" DROP CONSTRAINT "jrc_flow_state_valid";
  JRC_SCHEMA_SQL_e95bbae02b0a

  execute <<~'JRC_SCHEMA_SQL_e5aec7ae27ee'
    ALTER TABLE "jrc_flow_native_registrations" ADD CONSTRAINT "jrc_flow_state_valid" CHECK (((state)::text = ANY (ARRAY[('PENDING'::character varying)::text, ('CHALLENGE_VERIFIED'::character varying)::text, ('ACTIVE'::character varying)::text, ('CANCELED'::character varying)::text, ('REVOKED'::character varying)::text])));
  JRC_SCHEMA_SQL_e5aec7ae27ee

  execute <<~'JRC_SCHEMA_SQL_0af1897fac12'
    ALTER TABLE "jrc_flow_native_session_handles" DROP CONSTRAINT "jrc_flow_handle_scope_bound";
  JRC_SCHEMA_SQL_0af1897fac12

  execute <<~'JRC_SCHEMA_SQL_4abd6f2a5359'
    ALTER TABLE "jrc_flow_native_session_handles" ADD CONSTRAINT "jrc_flow_handle_scope_bound" CHECK (((registration_revision > 0) AND (jsonb_typeof(inbox_ids) = 'array'::text) AND (jsonb_array_length(inbox_ids) <= 100) AND (jsonb_typeof(scopes) = 'array'::text) AND (scopes <@ '["flow:read", "flow:edit", "flow:publish", "flow:bind", "flow:executions:read"]'::jsonb)));
  JRC_SCHEMA_SQL_4abd6f2a5359

  execute <<~'JRC_SCHEMA_SQL_3c8fa9168141'
    ALTER TABLE "jrc_flow_ownership_effects" DROP CONSTRAINT "jrc_ownership_effect_valid";
  JRC_SCHEMA_SQL_3c8fa9168141

  execute <<~'JRC_SCHEMA_SQL_7da5310032cb'
    ALTER TABLE "jrc_flow_ownership_effects" ADD CONSTRAINT "jrc_ownership_effect_valid" CHECK (((generation > 0) AND ((kind)::text = ANY (ARRAY[('EXTERNAL'::character varying)::text, ('DATABASE'::character varying)::text, ('MESSAGE'::character varying)::text])) AND ((state)::text = ANY (ARRAY[('DISPATCHED'::character varying)::text, ('OBSERVED'::character varying)::text, ('QUEUED'::character varying)::text, ('CONFIRMED'::character varying)::text, ('CANCELED'::character varying)::text, ('UNKNOWN'::character varying)::text]))));
  JRC_SCHEMA_SQL_7da5310032cb

  execute <<~'JRC_SCHEMA_SQL_49e709c0a0a2'
    ALTER TABLE "jrc_flow_ownership_epochs" DROP CONSTRAINT "jrc_ownership_bot_pair";
  JRC_SCHEMA_SQL_49e709c0a0a2

  execute <<~'JRC_SCHEMA_SQL_69b6655ffd6a'
    ALTER TABLE "jrc_flow_ownership_epochs" ADD CONSTRAINT "jrc_ownership_bot_pair" CHECK ((((broker_agent_bot_id IS NULL) AND (broker_agent_bot_callback IS NULL)) OR ((broker_agent_bot_id > 0) AND (broker_agent_bot_callback IS NOT NULL))));
  JRC_SCHEMA_SQL_69b6655ffd6a

  execute <<~'JRC_SCHEMA_SQL_acaee3912924'
    ALTER TABLE "jrc_flow_ownership_epochs" DROP CONSTRAINT "jrc_ownership_epoch_valid";
  JRC_SCHEMA_SQL_acaee3912924

  execute <<~'JRC_SCHEMA_SQL_8c5da42f8643'
    ALTER TABLE "jrc_flow_ownership_epochs" ADD CONSTRAINT "jrc_ownership_epoch_valid" CHECK (((cutover_revision > 0) AND (registration_revision > 0) AND (generation > 0) AND (expected_owner_revision >= 0) AND ((state)::text = ANY (ARRAY[('FENCED'::character varying)::text, ('DRAINED'::character varying)::text, ('NOT_STARTED_RETIRED'::character varying)::text, ('REOPENED'::character varying)::text]))));
  JRC_SCHEMA_SQL_8c5da42f8643

  execute <<~'JRC_SCHEMA_SQL_7f1290fc7bc6'
    ALTER TABLE "jrc_flow_ownership_executions" DROP CONSTRAINT "jrc_ownership_execution_authority";
  JRC_SCHEMA_SQL_7f1290fc7bc6

  execute <<~'JRC_SCHEMA_SQL_dcbaa02cc705'
    ALTER TABLE "jrc_flow_ownership_executions" ADD CONSTRAINT "jrc_ownership_execution_authority" CHECK (((((authority_kind)::text = 'LEGACY'::text) AND (authority_bot_id IS NULL) AND (authority_epoch_id IS NULL)) OR (((authority_kind)::text = 'BROKER_CALLBACK'::text) AND (authority_bot_id > 0) AND (authority_epoch_id > 0))));
  JRC_SCHEMA_SQL_dcbaa02cc705

  execute <<~'JRC_SCHEMA_SQL_efe4d0be7492'
    ALTER TABLE "jrc_flow_ownership_executions" DROP CONSTRAINT "jrc_ownership_execution_valid";
  JRC_SCHEMA_SQL_efe4d0be7492

  execute <<~'JRC_SCHEMA_SQL_df0fef2716ef'
    ALTER TABLE "jrc_flow_ownership_executions" ADD CONSTRAINT "jrc_ownership_execution_valid" CHECK (((generation > 0) AND ((state)::text = ANY (ARRAY[('RUNNING'::character varying)::text, ('QUIESCENT'::character varying)::text, ('UNKNOWN'::character varying)::text]))));
  JRC_SCHEMA_SQL_df0fef2716ef

  execute <<~'JRC_SCHEMA_SQL_3b7c065e47f8'
    ALTER TABLE "jrc_flow_ownership_scopes" DROP CONSTRAINT "jrc_ownership_scope_valid";
  JRC_SCHEMA_SQL_3b7c065e47f8

  execute <<~'JRC_SCHEMA_SQL_3f9d713729e0'
    ALTER TABLE "jrc_flow_ownership_scopes" ADD CONSTRAINT "jrc_ownership_scope_valid" CHECK (((generation > 0) AND ((state)::text = ANY (ARRAY[('LEGACY'::character varying)::text, ('FENCED'::character varying)::text]))));
  JRC_SCHEMA_SQL_3f9d713729e0

  execute <<~'JRC_SCHEMA_SQL_ed2150e2fbd9'
    ALTER TABLE "jrc_human_assignment_policy_events" DROP CONSTRAINT "jrc_human_policy_global_account_scope";
  JRC_SCHEMA_SQL_ed2150e2fbd9

  execute <<~'JRC_SCHEMA_SQL_b4f35ba8b80f'
    ALTER TABLE "jrc_human_assignment_policy_events" ADD CONSTRAINT "jrc_human_policy_global_account_scope" CHECK (((inbox_id IS NOT NULL) OR (NOT ((next_policy ->> 'scope'::text) IS DISTINCT FROM 'GLOBAL_ACCOUNT'::text))));
  JRC_SCHEMA_SQL_b4f35ba8b80f

  execute <<~'JRC_SCHEMA_SQL_6affe0e96597'
    ALTER TABLE "jrc_migration_media_objects" DROP CONSTRAINT "jrc_migration_media_absence_before_write";
  JRC_SCHEMA_SQL_6affe0e96597

  execute <<~'JRC_SCHEMA_SQL_c9d3a31aea21'
    ALTER TABLE "jrc_migration_media_objects" ADD CONSTRAINT "jrc_migration_media_absence_before_write" CHECK ((((status)::text <> ALL (ARRAY[('planned'::character varying)::text, ('attached'::character varying)::text, ('recovering'::character varying)::text, ('cleanup_required'::character varying)::text, ('cleaned'::character varying)::text])) OR (absence_verified_at IS NOT NULL)));
  JRC_SCHEMA_SQL_c9d3a31aea21

  execute <<~'JRC_SCHEMA_SQL_bb6aad868530'
    ALTER TABLE "jrc_migration_media_objects" DROP CONSTRAINT "jrc_migration_media_destination_identity";
  JRC_SCHEMA_SQL_bb6aad868530

  execute <<~'JRC_SCHEMA_SQL_2dda0ee5d496'
    ALTER TABLE "jrc_migration_media_objects" ADD CONSTRAINT "jrc_migration_media_destination_identity" CHECK ((((storage_identity IS NULL) AND ((status)::text = 'kept'::text)) OR ((storage_identity IS NOT NULL) AND ((storage_identity)::text ~ '^[a-f0-9]{64}$'::text))));
  JRC_SCHEMA_SQL_2dda0ee5d496

  execute <<~'JRC_SCHEMA_SQL_407ab2b1fe34'
    ALTER TABLE "jrc_migration_media_objects" DROP CONSTRAINT "jrc_migration_media_identity_format";
  JRC_SCHEMA_SQL_407ab2b1fe34

  execute <<~'JRC_SCHEMA_SQL_da8df6798475'
    ALTER TABLE "jrc_migration_media_objects" ADD CONSTRAINT "jrc_migration_media_identity_format" CHECK ((((storage_key)::text ~ '^[a-z0-9]{28}$'::text) AND ((source_sha256)::text ~ '^[a-f0-9]{64}$'::text)));
  JRC_SCHEMA_SQL_da8df6798475

  execute <<~'JRC_SCHEMA_SQL_65950d7e5476'
    ALTER TABLE "jrc_migration_media_objects" DROP CONSTRAINT "jrc_migration_media_payload_bound";
  JRC_SCHEMA_SQL_65950d7e5476

  execute <<~'JRC_SCHEMA_SQL_0be034d343f6'
    ALTER TABLE "jrc_migration_media_objects" ADD CONSTRAINT "jrc_migration_media_payload_bound" CHECK (((generation > 0) AND (byte_size > 0) AND (byte_size <= 1048576)));
  JRC_SCHEMA_SQL_0be034d343f6

  execute <<~'JRC_SCHEMA_SQL_930fe8e777e8'
    ALTER TABLE "jrc_migration_media_objects" DROP CONSTRAINT "jrc_migration_media_scan_generation";
  JRC_SCHEMA_SQL_930fe8e777e8

  execute <<~'JRC_SCHEMA_SQL_6c64ff36b3b1'
    ALTER TABLE "jrc_migration_media_objects" ADD CONSTRAINT "jrc_migration_media_scan_generation" CHECK ((scan_generation >= 0));
  JRC_SCHEMA_SQL_6c64ff36b3b1

  execute <<~'JRC_SCHEMA_SQL_11fa251e23b1'
    ALTER TABLE "jrc_migration_media_objects" DROP CONSTRAINT "jrc_migration_media_status";
  JRC_SCHEMA_SQL_11fa251e23b1

  execute <<~'JRC_SCHEMA_SQL_7a6f889767ce'
    ALTER TABLE "jrc_migration_media_objects" ADD CONSTRAINT "jrc_migration_media_status" CHECK (((status)::text = ANY (ARRAY[('reserved'::character varying)::text, ('verifying'::character varying)::text, ('verification_required'::character varying)::text, ('planned'::character varying)::text, ('attached'::character varying)::text, ('recovering'::character varying)::text, ('cleanup_required'::character varying)::text, ('cleaned'::character varying)::text, ('kept'::character varying)::text])));
  JRC_SCHEMA_SQL_7a6f889767ce

  execute <<~'JRC_SCHEMA_SQL_e1be20685b8b'
    ALTER TABLE "jrc_nico_broker_send_operations" DROP CONSTRAINT "nico_broker_send_actor";
  JRC_SCHEMA_SQL_e1be20685b8b

  execute <<~'JRC_SCHEMA_SQL_1ea9a173a3a5'
    ALTER TABLE "jrc_nico_broker_send_operations" ADD CONSTRAINT "nico_broker_send_actor" CHECK ((actor_id > 0));
  JRC_SCHEMA_SQL_1ea9a173a3a5

  execute <<~'JRC_SCHEMA_SQL_57f8153d1223'
    ALTER TABLE "jrc_nico_broker_send_operations" DROP CONSTRAINT "nico_broker_send_fact_state";
  JRC_SCHEMA_SQL_57f8153d1223

  execute <<~'JRC_SCHEMA_SQL_33dfaada12a8'
    ALTER TABLE "jrc_nico_broker_send_operations" ADD CONSTRAINT "nico_broker_send_fact_state" CHECK (((message_created_at IS NULL) OR ((state)::text = ANY (ARRAY[('MESSAGE_CREATED'::character varying)::text, ('COMPLETED'::character varying)::text, ('HALTED'::character varying)::text]))));
  JRC_SCHEMA_SQL_33dfaada12a8

  execute <<~'JRC_SCHEMA_SQL_8953ced74385'
    ALTER TABLE "jrc_nico_broker_send_operations" DROP CONSTRAINT "nico_broker_send_lease";
  JRC_SCHEMA_SQL_8953ced74385

  execute <<~'JRC_SCHEMA_SQL_552c600a921a'
    ALTER TABLE "jrc_nico_broker_send_operations" ADD CONSTRAINT "nico_broker_send_lease" CHECK (((lease_token IS NULL) = (lease_expires_at IS NULL)));
  JRC_SCHEMA_SQL_552c600a921a

  execute <<~'JRC_SCHEMA_SQL_e93a11a762a5'
    ALTER TABLE "jrc_nico_broker_send_operations" DROP CONSTRAINT "nico_broker_send_message_fact";
  JRC_SCHEMA_SQL_e93a11a762a5

  execute <<~'JRC_SCHEMA_SQL_b5f379e95f8c'
    ALTER TABLE "jrc_nico_broker_send_operations" ADD CONSTRAINT "nico_broker_send_message_fact" CHECK (((message_id IS NULL) OR (message_created_at IS NOT NULL)));
  JRC_SCHEMA_SQL_b5f379e95f8c

  execute <<~'JRC_SCHEMA_SQL_5d75081a3051'
    ALTER TABLE "jrc_nico_broker_send_operations" DROP CONSTRAINT "nico_broker_send_state";
  JRC_SCHEMA_SQL_5d75081a3051

  execute <<~'JRC_SCHEMA_SQL_c8a0306b70b9'
    ALTER TABLE "jrc_nico_broker_send_operations" ADD CONSTRAINT "nico_broker_send_state" CHECK (((state)::text = ANY (ARRAY[('PREVIEW'::character varying)::text, ('PAUSING'::character varying)::text, ('DRAINING'::character varying)::text, ('UNKNOWN'::character varying)::text, ('MESSAGE_CREATED'::character varying)::text, ('COMPLETED'::character varying)::text, ('CANCELING'::character varying)::text, ('CANCELED'::character varying)::text, ('HALTED'::character varying)::text])));
  JRC_SCHEMA_SQL_c8a0306b70b9

  execute <<~'JRC_SCHEMA_SQL_ad494432d29a'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" DROP CONSTRAINT "nico_hd_receipt_attempt";
  JRC_SCHEMA_SQL_ad494432d29a

  execute <<~'JRC_SCHEMA_SQL_a81c86a5920a'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" ADD CONSTRAINT "nico_hd_receipt_attempt" CHECK ((attempt_number >= 0));
  JRC_SCHEMA_SQL_a81c86a5920a

  execute <<~'JRC_SCHEMA_SQL_90692544b83c'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" DROP CONSTRAINT "nico_hd_receipt_claim";
  JRC_SCHEMA_SQL_90692544b83c

  execute <<~'JRC_SCHEMA_SQL_316bc73c7815'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" ADD CONSTRAINT "nico_hd_receipt_claim" CHECK (((claim_token IS NULL) OR (attempt_number >= 1)));
  JRC_SCHEMA_SQL_316bc73c7815

  execute <<~'JRC_SCHEMA_SQL_b8cf1183b5bc'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" DROP CONSTRAINT "nico_hd_receipt_delivered";
  JRC_SCHEMA_SQL_b8cf1183b5bc

  execute <<~'JRC_SCHEMA_SQL_084b2912fe63'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" ADD CONSTRAINT "nico_hd_receipt_delivered" CHECK ((((state)::text = 'delivered'::text) = (delivered_at IS NOT NULL)));
  JRC_SCHEMA_SQL_084b2912fe63

  execute <<~'JRC_SCHEMA_SQL_c4ab9b1fda14'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" DROP CONSTRAINT "nico_hd_receipt_dispatch";
  JRC_SCHEMA_SQL_c4ab9b1fda14

  execute <<~'JRC_SCHEMA_SQL_a22821177ccf'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" ADD CONSTRAINT "nico_hd_receipt_dispatch" CHECK ((((state)::text <> ALL (ARRAY[('dispatching'::character varying)::text, ('sent'::character varying)::text])) OR ((claim_token IS NOT NULL) AND (dispatching_at IS NOT NULL) AND (attempted_at IS NOT NULL) AND (payload_digest IS NOT NULL) AND (routing_digest IS NOT NULL) AND (attempt_number >= 1))));
  JRC_SCHEMA_SQL_a22821177ccf

  execute <<~'JRC_SCHEMA_SQL_c3186eddb9d0'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" DROP CONSTRAINT "nico_hd_receipt_payload_digest";
  JRC_SCHEMA_SQL_c3186eddb9d0

  execute <<~'JRC_SCHEMA_SQL_db79c8e829a3'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" ADD CONSTRAINT "nico_hd_receipt_payload_digest" CHECK (((payload_digest IS NULL) OR ((payload_digest)::text ~ '^[a-f0-9]{64}$'::text)));
  JRC_SCHEMA_SQL_db79c8e829a3

  execute <<~'JRC_SCHEMA_SQL_559a000e7b4a'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" DROP CONSTRAINT "nico_hd_receipt_routing_digest";
  JRC_SCHEMA_SQL_559a000e7b4a

  execute <<~'JRC_SCHEMA_SQL_566c0aeeca5b'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" ADD CONSTRAINT "nico_hd_receipt_routing_digest" CHECK (((routing_digest IS NULL) OR ((routing_digest)::text ~ '^[a-f0-9]{64}$'::text)));
  JRC_SCHEMA_SQL_566c0aeeca5b

  execute <<~'JRC_SCHEMA_SQL_9a3185620eba'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" DROP CONSTRAINT "nico_hd_receipt_sent";
  JRC_SCHEMA_SQL_9a3185620eba

  execute <<~'JRC_SCHEMA_SQL_d4cbcba45281'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" ADD CONSTRAINT "nico_hd_receipt_sent" CHECK (((((state)::text <> 'sent'::text) OR (sent_at IS NOT NULL)) AND ((sent_at IS NULL) OR ((state)::text = ANY (ARRAY[('sent'::character varying)::text, ('delivered'::character varying)::text])))));
  JRC_SCHEMA_SQL_d4cbcba45281

  execute <<~'JRC_SCHEMA_SQL_dc5f6c879710'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" DROP CONSTRAINT "nico_hd_receipt_state";
  JRC_SCHEMA_SQL_dc5f6c879710

  execute <<~'JRC_SCHEMA_SQL_36e68dd946b8'
    ALTER TABLE "jrc_nico_helpdesk_delivery_receipts" ADD CONSTRAINT "nico_hd_receipt_state" CHECK (((state)::text = ANY (ARRAY[('pending'::character varying)::text, ('dispatching'::character varying)::text, ('sent'::character varying)::text, ('delivered'::character varying)::text, ('failed'::character varying)::text, ('blocked'::character varying)::text, ('unknown'::character varying)::text])));
  JRC_SCHEMA_SQL_36e68dd946b8

  execute <<~'JRC_SCHEMA_SQL_4f9c52c45c5e'
    ALTER TABLE "jrc_nico_proposals" DROP CONSTRAINT "nico_proposal_status";
  JRC_SCHEMA_SQL_4f9c52c45c5e

  execute <<~'JRC_SCHEMA_SQL_fae3c6f1fbd4'
    ALTER TABLE "jrc_nico_proposals" ADD CONSTRAINT "nico_proposal_status" CHECK (((status)::text = ANY (ARRAY[('pending'::character varying)::text, ('executed'::character varying)::text])));
  JRC_SCHEMA_SQL_fae3c6f1fbd4

  execute <<~'JRC_SCHEMA_SQL_029d7aeb72f0'
    ALTER TABLE "jrc_nico_runs" DROP CONSTRAINT "nico_nonnegative_reservation";
  JRC_SCHEMA_SQL_029d7aeb72f0

  execute <<~'JRC_SCHEMA_SQL_b7831decef4d'
    ALTER TABLE "jrc_nico_runs" ADD CONSTRAINT "nico_nonnegative_reservation" CHECK ((reserved_tokens >= 0));
  JRC_SCHEMA_SQL_b7831decef4d

  execute <<~'JRC_SCHEMA_SQL_2ce0b74dbc16'
    ALTER TABLE "jrc_nico_runs" DROP CONSTRAINT "nico_run_status";
  JRC_SCHEMA_SQL_2ce0b74dbc16

  execute <<~'JRC_SCHEMA_SQL_10385ba82722'
    ALTER TABLE "jrc_nico_runs" ADD CONSTRAINT "nico_run_status" CHECK (((status)::text = ANY (ARRAY[('queued'::character varying)::text, ('running'::character varying)::text, ('completed'::character varying)::text, ('failed'::character varying)::text, ('cancelled'::character varying)::text])));
  JRC_SCHEMA_SQL_10385ba82722

  execute <<~'JRC_SCHEMA_SQL_d892809e6e70'
    ALTER TABLE "jrc_operations_links" DROP CONSTRAINT "jrc_project_link_shape";
  JRC_SCHEMA_SQL_d892809e6e70

  execute <<~'JRC_SCHEMA_SQL_7deb4b36c6df'
    ALTER TABLE "jrc_operations_links" ADD CONSTRAINT "jrc_project_link_shape" CHECK (((num_nonnulls(ticket_id, conversation_id, crm_deal_id) = 1) AND ((task_id IS NULL) OR (ticket_id IS NOT NULL)) AND ((ticket_id IS NULL) = (ticket_unit_id IS NULL))));
  JRC_SCHEMA_SQL_7deb4b36c6df

  execute <<~'JRC_SCHEMA_SQL_5782b8cf4878'
    ALTER TABLE "jrc_relationship_actions" DROP CONSTRAINT "rel_action_customer_confirmation";
  JRC_SCHEMA_SQL_5782b8cf4878

  execute <<~'JRC_SCHEMA_SQL_c9b93301ec28'
    ALTER TABLE "jrc_relationship_actions" ADD CONSTRAINT "rel_action_customer_confirmation" CHECK (((customer_confirmation)::text = ANY (ARRAY[('pending'::character varying)::text, ('confirmed'::character varying)::text, ('unresolved'::character varying)::text, ('not_applicable'::character varying)::text])));
  JRC_SCHEMA_SQL_c9b93301ec28

  execute <<~'JRC_SCHEMA_SQL_e29258ba3b6d'
    ALTER TABLE "jrc_relationship_assignments" DROP CONSTRAINT "rel_one_identity";
  JRC_SCHEMA_SQL_e29258ba3b6d

  execute <<~'JRC_SCHEMA_SQL_d787d2a41d9f'
    ALTER TABLE "jrc_relationship_assignments" ADD CONSTRAINT "rel_one_identity" CHECK ((num_nonnulls(company_id, contact_id) = 1));
  JRC_SCHEMA_SQL_d787d2a41d9f

  execute <<~'JRC_SCHEMA_SQL_8901f8a61af4'
    ALTER TABLE "jrc_relationship_batch_items" DROP CONSTRAINT "rel_batch_item_state";
  JRC_SCHEMA_SQL_8901f8a61af4

  execute <<~'JRC_SCHEMA_SQL_3a44135c0641'
    ALTER TABLE "jrc_relationship_batch_items" ADD CONSTRAINT "rel_batch_item_state" CHECK ((((state)::text = ANY (ARRAY[('pending'::character varying)::text, ('applied'::character varying)::text, ('failed'::character varying)::text, ('canceled'::character varying)::text])) AND ((ordinal >= 0) AND (ordinal <= 49)) AND (((state)::text = 'applied'::text) = (receipt IS NOT NULL))));
  JRC_SCHEMA_SQL_3a44135c0641

  execute <<~'JRC_SCHEMA_SQL_0ba1561b6255'
    ALTER TABLE "jrc_relationship_batch_items" DROP CONSTRAINT "rel_batch_subject_shape";
  JRC_SCHEMA_SQL_0ba1561b6255

  execute <<~'JRC_SCHEMA_SQL_c6d228d9d64e'
    ALTER TABLE "jrc_relationship_batch_items" ADD CONSTRAINT "rel_batch_subject_shape" CHECK ((((company_id IS NULL) AND (assignment_id IS NOT NULL)) OR ((company_id IS NOT NULL) AND ((((state)::text = 'applied'::text) AND (assignment_id IS NOT NULL)) OR (((state)::text <> 'applied'::text) AND (assignment_id IS NULL))))));
  JRC_SCHEMA_SQL_c6d228d9d64e

  execute <<~'JRC_SCHEMA_SQL_afdb17d9cb0d'
    ALTER TABLE "jrc_relationship_batch_reviews" DROP CONSTRAINT "rel_batch_bounds";
  JRC_SCHEMA_SQL_afdb17d9cb0d

  execute <<~'JRC_SCHEMA_SQL_5da541c81fda'
    ALTER TABLE "jrc_relationship_batch_reviews" ADD CONSTRAINT "rel_batch_bounds" CHECK ((((digest)::text ~ '^[a-f0-9]{64}$'::text) AND (octet_length((snapshot)::text) <= 1048576) AND (octet_length((inputs)::text) <= 65536)));
  JRC_SCHEMA_SQL_5da541c81fda

  execute <<~'JRC_SCHEMA_SQL_d0d0862cdd25'
    ALTER TABLE "jrc_relationship_batch_reviews" DROP CONSTRAINT "rel_batch_state";
  JRC_SCHEMA_SQL_d0d0862cdd25

  execute <<~'JRC_SCHEMA_SQL_2915c93244de'
    ALTER TABLE "jrc_relationship_batch_reviews" ADD CONSTRAINT "rel_batch_state" CHECK ((((state)::text = ANY (ARRAY[('previewed'::character varying)::text, ('running'::character varying)::text, ('completed'::character varying)::text, ('canceled'::character varying)::text, ('attention'::character varying)::text])) AND (revision > 0)));
  JRC_SCHEMA_SQL_2915c93244de

  execute <<~'JRC_SCHEMA_SQL_6bbd761caa64'
    ALTER TABLE "jrc_relationship_cadence_enrollments" DROP CONSTRAINT "rel_cadence_state";
  JRC_SCHEMA_SQL_6bbd761caa64

  execute <<~'JRC_SCHEMA_SQL_c5c91fed89f1'
    ALTER TABLE "jrc_relationship_cadence_enrollments" ADD CONSTRAINT "rel_cadence_state" CHECK ((((state)::text = ANY (ARRAY[('active'::character varying)::text, ('completed'::character varying)::text, ('stopped'::character varying)::text])) AND (revision > 0) AND (((state)::text = 'stopped'::text) = (stop_reason IS NOT NULL)) AND (octet_length((snapshot)::text) <= 1048576)));
  JRC_SCHEMA_SQL_c5c91fed89f1

  execute <<~'JRC_SCHEMA_SQL_9ec274ac7fe8'
    ALTER TABLE "jrc_relationship_cadence_steps" DROP CONSTRAINT "rel_cadence_step_state";
  JRC_SCHEMA_SQL_9ec274ac7fe8

  execute <<~'JRC_SCHEMA_SQL_6d722f6d5c20'
    ALTER TABLE "jrc_relationship_cadence_steps" ADD CONSTRAINT "rel_cadence_step_state" CHECK ((((state)::text = ANY (ARRAY[('pending'::character varying)::text, ('applied'::character varying)::text, ('canceled'::character varying)::text])) AND ((ordinal >= 0) AND (ordinal <= 49)) AND (((state)::text = 'applied'::text) = (receipt IS NOT NULL))));
  JRC_SCHEMA_SQL_6d722f6d5c20

  execute <<~'JRC_SCHEMA_SQL_4f3555a3588b'
    ALTER TABLE "jrc_relationship_customer_documents" DROP CONSTRAINT "rel_doc_confidentiality_known";
  JRC_SCHEMA_SQL_4f3555a3588b

  execute <<~'JRC_SCHEMA_SQL_cb380f110764'
    ALTER TABLE "jrc_relationship_customer_documents" ADD CONSTRAINT "rel_doc_confidentiality_known" CHECK (((confidentiality IS NULL) OR ((confidentiality)::text = ANY (ARRAY[('operational'::character varying)::text, ('restricted'::character varying)::text]))));
  JRC_SCHEMA_SQL_cb380f110764

  execute <<~'JRC_SCHEMA_SQL_96b6aedec40c'
    ALTER TABLE "jrc_relationship_management_requests" DROP CONSTRAINT "rel_mgmt_request_origin";
  JRC_SCHEMA_SQL_96b6aedec40c

  execute <<~'JRC_SCHEMA_SQL_95591461541f'
    ALTER TABLE "jrc_relationship_management_requests" ADD CONSTRAINT "rel_mgmt_request_origin" CHECK (((((kind)::text = 'transfer'::text) AND (assignment_id IS NOT NULL) AND (analyst_id IS NULL)) OR (((kind)::text = ANY (ARRAY[('suspend'::character varying)::text, ('restore'::character varying)::text])) AND (assignment_id IS NULL) AND (analyst_id IS NOT NULL))));
  JRC_SCHEMA_SQL_95591461541f

  execute <<~'JRC_SCHEMA_SQL_abe41605f919'
    ALTER TABLE "jrc_relationship_management_requests" DROP CONSTRAINT "rel_mgmt_request_state";
  JRC_SCHEMA_SQL_abe41605f919

  execute <<~'JRC_SCHEMA_SQL_f3f110ff08d8'
    ALTER TABLE "jrc_relationship_management_requests" ADD CONSTRAINT "rel_mgmt_request_state" CHECK (((((state)::text = 'pending'::text) AND (batch_review_id IS NULL) AND (resolution_event_id IS NULL)) OR (((state)::text = 'routed'::text) AND ((((kind)::text = 'transfer'::text) AND (batch_review_id IS NOT NULL) AND (resolution_event_id IS NULL)) OR (((kind)::text = ANY (ARRAY[('suspend'::character varying)::text, ('restore'::character varying)::text])) AND (resolution_event_id IS NOT NULL) AND (batch_review_id IS NULL))))));
  JRC_SCHEMA_SQL_f3f110ff08d8

  execute <<~'JRC_SCHEMA_SQL_ee9e0c2b7fb2'
    ALTER TABLE "jrc_relationship_portfolio_groups" DROP CONSTRAINT "rel_group_goals";
  JRC_SCHEMA_SQL_ee9e0c2b7fb2

  execute <<~'JRC_SCHEMA_SQL_c3ede91185ab'
    ALTER TABLE "jrc_relationship_portfolio_groups" ADD CONSTRAINT "rel_group_goals" CHECK (((jsonb_typeof(goals) = 'array'::text) AND (jsonb_array_length(goals) <= 50)));
  JRC_SCHEMA_SQL_c3ede91185ab

  execute <<~'JRC_SCHEMA_SQL_0a6ceadcd314'
    ALTER TABLE "jrc_relationship_portfolio_groups" DROP CONSTRAINT "rel_group_status";
  JRC_SCHEMA_SQL_0a6ceadcd314

  execute <<~'JRC_SCHEMA_SQL_1f6ba3427711'
    ALTER TABLE "jrc_relationship_portfolio_groups" ADD CONSTRAINT "rel_group_status" CHECK (((status)::text = ANY (ARRAY[('active'::character varying)::text, ('archived'::character varying)::text])));
  JRC_SCHEMA_SQL_1f6ba3427711

  execute <<~'JRC_SCHEMA_SQL_0c62e81b9659'
    ALTER TABLE "jrc_relationship_portfolio_groups" DROP CONSTRAINT "rel_group_team_visibility";
  JRC_SCHEMA_SQL_0c62e81b9659

  execute <<~'JRC_SCHEMA_SQL_2bb05b2fb263'
    ALTER TABLE "jrc_relationship_portfolio_groups" ADD CONSTRAINT "rel_group_team_visibility" CHECK ((((visibility)::text <> 'team'::text) OR (team_id IS NOT NULL)));
  JRC_SCHEMA_SQL_2bb05b2fb263

  execute <<~'JRC_SCHEMA_SQL_16b503a0ca71'
    ALTER TABLE "jrc_relationship_portfolio_groups" DROP CONSTRAINT "rel_group_visibility";
  JRC_SCHEMA_SQL_16b503a0ca71

  execute <<~'JRC_SCHEMA_SQL_c8313f7edf16'
    ALTER TABLE "jrc_relationship_portfolio_groups" ADD CONSTRAINT "rel_group_visibility" CHECK (((visibility)::text = ANY (ARRAY[('private'::character varying)::text, ('team'::character varying)::text, ('account'::character varying)::text])));
  JRC_SCHEMA_SQL_c8313f7edf16

  execute <<~'JRC_SCHEMA_SQL_2b1662d916ab'
    ALTER TABLE "jrc_relationship_portfolio_history_receipts" DROP CONSTRAINT "rel_portfolio_history_shape";
  JRC_SCHEMA_SQL_2b1662d916ab

  execute <<~'JRC_SCHEMA_SQL_7fd68314c719'
    ALTER TABLE "jrc_relationship_portfolio_history_receipts" ADD CONSTRAINT "rel_portfolio_history_shape" CHECK (((jsonb_typeof(snapshot) = 'object'::text) AND ((digest)::text ~ '^[a-f0-9]{64}$'::text)));
  JRC_SCHEMA_SQL_7fd68314c719

  execute <<~'JRC_SCHEMA_SQL_ff3366c261b1'
    ALTER TABLE "jrc_relationship_retention_states" DROP CONSTRAINT "rel_retention_identity";
  JRC_SCHEMA_SQL_ff3366c261b1

  execute <<~'JRC_SCHEMA_SQL_aad3e570906a'
    ALTER TABLE "jrc_relationship_retention_states" ADD CONSTRAINT "rel_retention_identity" CHECK ((((customer_key)::text ~ '^(company|contact):[1-9][0-9]*$'::text) AND (jsonb_typeof(facts) = 'object'::text)));
  JRC_SCHEMA_SQL_aad3e570906a

  execute <<~'JRC_SCHEMA_SQL_6b3255b193bb'
    ALTER TABLE "jrc_service_desk_automation_publications" DROP CONSTRAINT "jrc_sd_automation_publication_kind";
  JRC_SCHEMA_SQL_6b3255b193bb

  execute <<~'JRC_SCHEMA_SQL_c2e1bf84afcf'
    ALTER TABLE "jrc_service_desk_automation_publications" ADD CONSTRAINT "jrc_sd_automation_publication_kind" CHECK ((((kind)::text = ANY (ARRAY[('lifecycle'::character varying)::text, ('operational'::character varying)::text])) AND (version > 0)));
  JRC_SCHEMA_SQL_c2e1bf84afcf

  execute <<~'JRC_SCHEMA_SQL_3fa9232f87de'
    ALTER TABLE "jrc_service_desk_case_links" DROP CONSTRAINT "jrc_sd_case_link_one_target";
  JRC_SCHEMA_SQL_3fa9232f87de

  execute <<~'JRC_SCHEMA_SQL_1a73cae3586d'
    ALTER TABLE "jrc_service_desk_case_links" ADD CONSTRAINT "jrc_sd_case_link_one_target" CHECK (((ticket_id IS NULL) <> (related_incident_id IS NULL)));
  JRC_SCHEMA_SQL_1a73cae3586d

  execute <<~'JRC_SCHEMA_SQL_5aa33529c369'
    ALTER TABLE "jrc_service_desk_case_links" DROP CONSTRAINT "jrc_sd_case_no_self_link";
  JRC_SCHEMA_SQL_5aa33529c369

  execute <<~'JRC_SCHEMA_SQL_ea1a5be39b87'
    ALTER TABLE "jrc_service_desk_case_links" ADD CONSTRAINT "jrc_sd_case_no_self_link" CHECK (((related_incident_id IS NULL) OR (related_incident_id <> incident_id)));
  JRC_SCHEMA_SQL_ea1a5be39b87

  execute <<~'JRC_SCHEMA_SQL_5f4c68b76c4a'
    ALTER TABLE "jrc_service_desk_case_resource_links" DROP CONSTRAINT "jrc_sd_case_resource_one_target";
  JRC_SCHEMA_SQL_5f4c68b76c4a

  execute <<~'JRC_SCHEMA_SQL_3838ee2a9f1e'
    ALTER TABLE "jrc_service_desk_case_resource_links" ADD CONSTRAINT "jrc_sd_case_resource_one_target" CHECK ((((
    CASE
        WHEN (task_id IS NOT NULL) THEN 1
        ELSE 0
    END +
    CASE
        WHEN (article_id IS NOT NULL) THEN 1
        ELSE 0
    END) +
    CASE
        WHEN (approval_request_id IS NOT NULL) THEN 1
        ELSE 0
    END) = 1));
  JRC_SCHEMA_SQL_3838ee2a9f1e

  execute <<~'JRC_SCHEMA_SQL_a57f3e264096'
    ALTER TABLE "jrc_service_desk_case_resource_links" DROP CONSTRAINT "jrc_sd_case_resource_project_task";
  JRC_SCHEMA_SQL_a57f3e264096

  execute <<~'JRC_SCHEMA_SQL_7ebac2e666d8'
    ALTER TABLE "jrc_service_desk_case_resource_links" ADD CONSTRAINT "jrc_sd_case_resource_project_task" CHECK (((task_id IS NULL) = (project_id IS NULL)));
  JRC_SCHEMA_SQL_7ebac2e666d8

  execute <<~'JRC_SCHEMA_SQL_d42316114272'
    ALTER TABLE "jrc_service_desk_categories" DROP CONSTRAINT "jrc_sd_categories_names";
  JRC_SCHEMA_SQL_d42316114272

  execute <<~'JRC_SCHEMA_SQL_478e185f8a71'
    ALTER TABLE "jrc_service_desk_categories" ADD CONSTRAINT "jrc_sd_categories_names" CHECK (((btrim((code)::text) <> ''::text) AND (btrim((name)::text) <> ''::text)));
  JRC_SCHEMA_SQL_478e185f8a71

  execute <<~'JRC_SCHEMA_SQL_14aa845e6262'
    ALTER TABLE "jrc_service_desk_categories" DROP CONSTRAINT "jrc_sd_r3_category_not_self";
  JRC_SCHEMA_SQL_14aa845e6262

  execute <<~'JRC_SCHEMA_SQL_f2849c32a85f'
    ALTER TABLE "jrc_service_desk_categories" ADD CONSTRAINT "jrc_sd_r3_category_not_self" CHECK (((parent_id IS NULL) OR (parent_id <> id)));
  JRC_SCHEMA_SQL_f2849c32a85f

  execute <<~'JRC_SCHEMA_SQL_92c8b48856ae'
    ALTER TABLE "jrc_service_desk_incidents" DROP CONSTRAINT "jrc_sd_case_details_object";
  JRC_SCHEMA_SQL_92c8b48856ae

  execute <<~'JRC_SCHEMA_SQL_4435ff341f2f'
    ALTER TABLE "jrc_service_desk_incidents" ADD CONSTRAINT "jrc_sd_case_details_object" CHECK ((jsonb_typeof(details) = 'object'::text));
  JRC_SCHEMA_SQL_4435ff341f2f

  execute <<~'JRC_SCHEMA_SQL_b6f40c779433'
    ALTER TABLE "jrc_service_desk_incidents" DROP CONSTRAINT "jrc_sd_r3_incident_kind";
  JRC_SCHEMA_SQL_b6f40c779433

  execute <<~'JRC_SCHEMA_SQL_79dbbf31c3fa'
    ALTER TABLE "jrc_service_desk_incidents" ADD CONSTRAINT "jrc_sd_r3_incident_kind" CHECK (((resource_kind)::text = ANY (ARRAY[('incident'::character varying)::text, ('problem'::character varying)::text])));
  JRC_SCHEMA_SQL_79dbbf31c3fa

  execute <<~'JRC_SCHEMA_SQL_a9e85673b6c1'
    ALTER TABLE "jrc_service_desk_lifecycle_pauses" DROP CONSTRAINT "jrc_sd_lc_pause_period";
  JRC_SCHEMA_SQL_a9e85673b6c1

  execute <<~'JRC_SCHEMA_SQL_df14c833a9e9'
    ALTER TABLE "jrc_service_desk_lifecycle_pauses" ADD CONSTRAINT "jrc_sd_lc_pause_period" CHECK (((jsonb_typeof(clocks) = 'array'::text) AND (clocks <@ '["first_response", "attendance", "resolution"]'::jsonb) AND ((ended_at IS NULL) = (ended_by_membership_id IS NULL)) AND ((ended_at IS NULL) OR (ended_at >= started_at))));
  JRC_SCHEMA_SQL_df14c833a9e9

  execute <<~'JRC_SCHEMA_SQL_1a985e9afa0b'
    ALTER TABLE "jrc_service_desk_lifecycle_policy_versions" DROP CONSTRAINT "jrc_sd_lc_version_valid";
  JRC_SCHEMA_SQL_1a985e9afa0b

  execute <<~'JRC_SCHEMA_SQL_3870acdd01d2'
    ALTER TABLE "jrc_service_desk_lifecycle_policy_versions" ADD CONSTRAINT "jrc_sd_lc_version_valid" CHECK (((version > 0) AND (jsonb_typeof(definition) = 'object'::text) AND ((digest)::text ~ '^[a-f0-9]{64}$'::text)));
  JRC_SCHEMA_SQL_3870acdd01d2

  execute <<~'JRC_SCHEMA_SQL_2715ccc6004e'
    ALTER TABLE "jrc_service_desk_lifecycle_transitions" DROP CONSTRAINT "jrc_sd_lc_transition_valid";
  JRC_SCHEMA_SQL_2715ccc6004e

  execute <<~'JRC_SCHEMA_SQL_6282b9f22521'
    ALTER TABLE "jrc_service_desk_lifecycle_transitions" ADD CONSTRAINT "jrc_sd_lc_transition_valid" CHECK ((((action)::text = ANY (ARRAY[('pause'::character varying)::text, ('resume'::character varying)::text, ('resolve'::character varying)::text, ('close'::character varying)::text, ('cancel'::character varying)::text, ('reopen'::character varying)::text, ('work_status'::character varying)::text])) AND (jsonb_typeof(payload) = 'object'::text) AND ((fingerprint)::text ~ '^[a-f0-9]{64}$'::text) AND (btrim((request_key)::text) <> ''::text)));
  JRC_SCHEMA_SQL_6282b9f22521

  execute <<~'JRC_SCHEMA_SQL_03b3a4f76fa6'
    ALTER TABLE "jrc_service_desk_notification_deliveries" DROP CONSTRAINT "jrc_sd_delivery_attempt_positive";
  JRC_SCHEMA_SQL_03b3a4f76fa6

  execute <<~'JRC_SCHEMA_SQL_24fc0655fef5'
    ALTER TABLE "jrc_service_desk_notification_deliveries" ADD CONSTRAINT "jrc_sd_delivery_attempt_positive" CHECK ((attempt_number > 0));
  JRC_SCHEMA_SQL_24fc0655fef5

  execute <<~'JRC_SCHEMA_SQL_054c5f64db44'
    ALTER TABLE "jrc_service_desk_notification_deliveries" DROP CONSTRAINT "jrc_sd_delivery_one_origin";
  JRC_SCHEMA_SQL_054c5f64db44

  execute <<~'JRC_SCHEMA_SQL_9ee9a53d75af'
    ALTER TABLE "jrc_service_desk_notification_deliveries" ADD CONSTRAINT "jrc_sd_delivery_one_origin" CHECK (((ticket_note_id IS NULL) <> (ticket_event_id IS NULL)));
  JRC_SCHEMA_SQL_9ee9a53d75af

  execute <<~'JRC_SCHEMA_SQL_d3083c28c342'
    ALTER TABLE "jrc_service_desk_notification_deliveries" DROP CONSTRAINT "jrc_sd_delivery_original_distinct";
  JRC_SCHEMA_SQL_d3083c28c342

  execute <<~'JRC_SCHEMA_SQL_b1f314f7a780'
    ALTER TABLE "jrc_service_desk_notification_deliveries" ADD CONSTRAINT "jrc_sd_delivery_original_distinct" CHECK (((original_delivery_id IS NULL) OR (original_delivery_id <> id)));
  JRC_SCHEMA_SQL_b1f314f7a780

  execute <<~'JRC_SCHEMA_SQL_e9a613e19e7f'
    ALTER TABLE "jrc_service_desk_ola_clocks" DROP CONSTRAINT "jrc_sd_ola_kind";
  JRC_SCHEMA_SQL_e9a613e19e7f

  execute <<~'JRC_SCHEMA_SQL_d2893458b6ab'
    ALTER TABLE "jrc_service_desk_ola_clocks" ADD CONSTRAINT "jrc_sd_ola_kind" CHECK (((kind)::text = ANY (ARRAY[('queue_residence'::character varying)::text, ('first_response'::character varying)::text, ('update'::character varying)::text, ('resolution'::character varying)::text])));
  JRC_SCHEMA_SQL_d2893458b6ab

  execute <<~'JRC_SCHEMA_SQL_d215052bea68'
    ALTER TABLE "jrc_service_desk_operational_resources" DROP CONSTRAINT "jrc_sd_r3_resource_state";
  JRC_SCHEMA_SQL_d215052bea68

  execute <<~'JRC_SCHEMA_SQL_cbaffe32177a'
    ALTER TABLE "jrc_service_desk_operational_resources" ADD CONSTRAINT "jrc_sd_r3_resource_state" CHECK (((((resource_kind)::text = 'change'::text) AND ((state)::text = ANY (ARRAY[('requested'::character varying)::text, ('planned'::character varying)::text, ('approved'::character varying)::text, ('in_progress'::character varying)::text, ('completed'::character varying)::text, ('cancelled'::character varying)::text]))) OR (((resource_kind)::text = 'asset'::text) AND ((state)::text = ANY (ARRAY[('active'::character varying)::text, ('inactive'::character varying)::text, ('retired'::character varying)::text])))));
  JRC_SCHEMA_SQL_cbaffe32177a

  execute <<~'JRC_SCHEMA_SQL_4b06aac0aa3e'
    ALTER TABLE "jrc_service_desk_operational_resources" DROP CONSTRAINT "jrc_sd_r3_resource_values";
  JRC_SCHEMA_SQL_4b06aac0aa3e

  execute <<~'JRC_SCHEMA_SQL_1f5bb3057ce9'
    ALTER TABLE "jrc_service_desk_operational_resources" ADD CONSTRAINT "jrc_sd_r3_resource_values" CHECK ((((resource_kind)::text = ANY (ARRAY[('change'::character varying)::text, ('asset'::character varying)::text])) AND ((priority)::text = ANY (ARRAY[('low'::character varying)::text, ('normal'::character varying)::text, ('high'::character varying)::text, ('critical'::character varying)::text]))));
  JRC_SCHEMA_SQL_1f5bb3057ce9

  execute <<~'JRC_SCHEMA_SQL_56e33ac558ce'
    ALTER TABLE "jrc_service_desk_operational_resources" DROP CONSTRAINT "jrc_sd_r3_resource_window";
  JRC_SCHEMA_SQL_56e33ac558ce

  execute <<~'JRC_SCHEMA_SQL_5bc1be5c0aeb'
    ALTER TABLE "jrc_service_desk_operational_resources" ADD CONSTRAINT "jrc_sd_r3_resource_window" CHECK (((planned_end_at IS NULL) OR ((planned_start_at IS NOT NULL) AND (planned_end_at > planned_start_at))));
  JRC_SCHEMA_SQL_5bc1be5c0aeb

  execute <<~'JRC_SCHEMA_SQL_f152732702b0'
    ALTER TABLE "jrc_service_desk_operational_rule_versions" DROP CONSTRAINT "jrc_sd_rule_definition";
  JRC_SCHEMA_SQL_f152732702b0

  execute <<~'JRC_SCHEMA_SQL_1b3ec68e1526'
    ALTER TABLE "jrc_service_desk_operational_rule_versions" ADD CONSTRAINT "jrc_sd_rule_definition" CHECK (((jsonb_typeof(definition) = 'object'::text) AND ((digest)::text ~ '^[a-f0-9]{64}$'::text)));
  JRC_SCHEMA_SQL_1b3ec68e1526

  execute <<~'JRC_SCHEMA_SQL_60a7b08a4f9b'
    ALTER TABLE "jrc_service_desk_operational_rule_versions" DROP CONSTRAINT "jrc_sd_rule_finite_kind";
  JRC_SCHEMA_SQL_60a7b08a4f9b

  execute <<~'JRC_SCHEMA_SQL_885604a078c8'
    ALTER TABLE "jrc_service_desk_operational_rule_versions" ADD CONSTRAINT "jrc_sd_rule_finite_kind" CHECK (((kind)::text = ANY (ARRAY[('routing'::character varying)::text, ('priority_matrix'::character varying)::text, ('sla_selection'::character varying)::text, ('approval_deadline'::character varying)::text, ('recurrence'::character varying)::text])));
  JRC_SCHEMA_SQL_885604a078c8

  execute <<~'JRC_SCHEMA_SQL_7b24b55822aa'
    ALTER TABLE "jrc_service_desk_operational_rule_versions" DROP CONSTRAINT "jrc_sd_rule_positive_version";
  JRC_SCHEMA_SQL_7b24b55822aa

  execute <<~'JRC_SCHEMA_SQL_45a41cb65c1e'
    ALTER TABLE "jrc_service_desk_operational_rule_versions" ADD CONSTRAINT "jrc_sd_rule_positive_version" CHECK ((version > 0));
  JRC_SCHEMA_SQL_45a41cb65c1e

  execute <<~'JRC_SCHEMA_SQL_939e8f7f1be2'
    ALTER TABLE "jrc_service_desk_operator_companies" DROP CONSTRAINT "jrc_sd_operator_companies_names";
  JRC_SCHEMA_SQL_939e8f7f1be2

  execute <<~'JRC_SCHEMA_SQL_5d9d84f109ef'
    ALTER TABLE "jrc_service_desk_operator_companies" ADD CONSTRAINT "jrc_sd_operator_companies_names" CHECK (((btrim((code)::text) <> ''::text) AND (btrim((name)::text) <> ''::text)));
  JRC_SCHEMA_SQL_5d9d84f109ef

  execute <<~'JRC_SCHEMA_SQL_f140361c0328'
    ALTER TABLE "jrc_service_desk_portal_grants" DROP CONSTRAINT "jrc_sd_grant_establishments";
  JRC_SCHEMA_SQL_f140361c0328

  execute <<~'JRC_SCHEMA_SQL_ce513687a1c5'
    ALTER TABLE "jrc_service_desk_portal_grants" ADD CONSTRAINT "jrc_sd_grant_establishments" CHECK (((jsonb_typeof(establishment_ids) = 'array'::text) AND (jsonb_array_length(establishment_ids) <= 1000)));
  JRC_SCHEMA_SQL_ce513687a1c5

  execute <<~'JRC_SCHEMA_SQL_7f2d6d1f2b15'
    ALTER TABLE "jrc_service_desk_portal_grants" DROP CONSTRAINT "jrc_sd_pg_role";
  JRC_SCHEMA_SQL_7f2d6d1f2b15

  execute <<~'JRC_SCHEMA_SQL_618a9ce79651'
    ALTER TABLE "jrc_service_desk_portal_grants" ADD CONSTRAINT "jrc_sd_pg_role" CHECK (((role)::text = ANY (ARRAY[('requester'::character varying)::text, ('manager'::character varying)::text, ('organization_admin'::character varying)::text])));
  JRC_SCHEMA_SQL_618a9ce79651

  execute <<~'JRC_SCHEMA_SQL_d1330ba4bb9b'
    ALTER TABLE "jrc_service_desk_portal_grants" DROP CONSTRAINT "jrc_sd_pg_visible_contacts";
  JRC_SCHEMA_SQL_d1330ba4bb9b

  execute <<~'JRC_SCHEMA_SQL_725d783fd163'
    ALTER TABLE "jrc_service_desk_portal_grants" ADD CONSTRAINT "jrc_sd_pg_visible_contacts" CHECK (((jsonb_typeof(visible_contact_ids) = 'array'::text) AND (jsonb_array_length(visible_contact_ids) <= 100)));
  JRC_SCHEMA_SQL_725d783fd163

  execute <<~'JRC_SCHEMA_SQL_2f91ac6c7782'
    ALTER TABLE "jrc_service_desk_priorities" DROP CONSTRAINT "jrc_sd_priorities_names";
  JRC_SCHEMA_SQL_2f91ac6c7782

  execute <<~'JRC_SCHEMA_SQL_77adef6601f2'
    ALTER TABLE "jrc_service_desk_priorities" ADD CONSTRAINT "jrc_sd_priorities_names" CHECK (((btrim((code)::text) <> ''::text) AND (btrim((name)::text) <> ''::text)));
  JRC_SCHEMA_SQL_77adef6601f2

  execute <<~'JRC_SCHEMA_SQL_5394098f704a'
    ALTER TABLE "jrc_service_desk_priorities" DROP CONSTRAINT "jrc_sd_priority_position";
  JRC_SCHEMA_SQL_5394098f704a

  execute <<~'JRC_SCHEMA_SQL_d8c567bb6f69'
    ALTER TABLE "jrc_service_desk_priorities" ADD CONSTRAINT "jrc_sd_priority_position" CHECK (("position" >= 0));
  JRC_SCHEMA_SQL_d8c567bb6f69

  execute <<~'JRC_SCHEMA_SQL_a2bf1fea3ddc'
    ALTER TABLE "jrc_service_desk_queues" DROP CONSTRAINT "jrc_sd_queues_names";
  JRC_SCHEMA_SQL_a2bf1fea3ddc

  execute <<~'JRC_SCHEMA_SQL_45ef1e0d595e'
    ALTER TABLE "jrc_service_desk_queues" ADD CONSTRAINT "jrc_sd_queues_names" CHECK (((btrim((code)::text) <> ''::text) AND (btrim((name)::text) <> ''::text)));
  JRC_SCHEMA_SQL_45ef1e0d595e

  execute <<~'JRC_SCHEMA_SQL_a8f4c9386641'
    ALTER TABLE "jrc_service_desk_services" DROP CONSTRAINT "jrc_sd_lc_service_names";
  JRC_SCHEMA_SQL_a8f4c9386641

  execute <<~'JRC_SCHEMA_SQL_61cb0640084f'
    ALTER TABLE "jrc_service_desk_services" ADD CONSTRAINT "jrc_sd_lc_service_names" CHECK (((btrim((name)::text) <> ''::text) AND (btrim((code)::text) <> ''::text)));
  JRC_SCHEMA_SQL_61cb0640084f

  execute <<~'JRC_SCHEMA_SQL_19d3af4cdbf0'
    ALTER TABLE "jrc_service_desk_services" DROP CONSTRAINT "jrc_sd_r3_portal_history_positive";
  JRC_SCHEMA_SQL_19d3af4cdbf0

  execute <<~'JRC_SCHEMA_SQL_6ae2ab1acd4c'
    ALTER TABLE "jrc_service_desk_services" ADD CONSTRAINT "jrc_sd_r3_portal_history_positive" CHECK (((portal_history_days IS NULL) OR (portal_history_days > 0)));
  JRC_SCHEMA_SQL_6ae2ab1acd4c

  execute <<~'JRC_SCHEMA_SQL_a1305174a428'
    ALTER TABLE "jrc_service_desk_services" DROP CONSTRAINT "jrc_sd_service_portal_config_check";
  JRC_SCHEMA_SQL_a1305174a428

  execute <<~'JRC_SCHEMA_SQL_528b1b2ed18a'
    ALTER TABLE "jrc_service_desk_services" ADD CONSTRAINT "jrc_sd_service_portal_config_check" CHECK (((NOT portal_enabled) OR ((portal_inbox_id IS NOT NULL) AND (portal_execution_membership_id IS NOT NULL) AND (default_priority_id IS NOT NULL))));
  JRC_SCHEMA_SQL_528b1b2ed18a

  execute <<~'JRC_SCHEMA_SQL_0e5ced717134'
    ALTER TABLE "jrc_service_desk_sla_clocks" DROP CONSTRAINT "jrc_sd_lc_clock_completion";
  JRC_SCHEMA_SQL_0e5ced717134

  execute <<~'JRC_SCHEMA_SQL_3db221c473dc'
    ALTER TABLE "jrc_service_desk_sla_clocks" ADD CONSTRAINT "jrc_sd_lc_clock_completion" CHECK ((((state)::text = 'completed'::text) = (achieved_at IS NOT NULL)));
  JRC_SCHEMA_SQL_3db221c473dc

  execute <<~'JRC_SCHEMA_SQL_6bd39541d1c5'
    ALTER TABLE "jrc_service_desk_sla_clocks" DROP CONSTRAINT "jrc_sd_lc_clock_values";
  JRC_SCHEMA_SQL_6bd39541d1c5

  execute <<~'JRC_SCHEMA_SQL_c97fb3a83697'
    ALTER TABLE "jrc_service_desk_sla_clocks" ADD CONSTRAINT "jrc_sd_lc_clock_values" CHECK ((((kind)::text = ANY (ARRAY[('first_response'::character varying)::text, ('attendance'::character varying)::text, ('resolution'::character varying)::text])) AND ((state)::text = ANY (ARRAY[('running'::character varying)::text, ('paused'::character varying)::text, ('completed'::character varying)::text, ('stopped'::character varying)::text])) AND (budget_seconds > 0) AND (elapsed_seconds >= (0)::numeric)));
  JRC_SCHEMA_SQL_c97fb3a83697

  execute <<~'JRC_SCHEMA_SQL_a825c146490c'
    ALTER TABLE "jrc_service_desk_sla_cycles" DROP CONSTRAINT "jrc_sd_lc_cycle_number_valid";
  JRC_SCHEMA_SQL_a825c146490c

  execute <<~'JRC_SCHEMA_SQL_863d32c15aae'
    ALTER TABLE "jrc_service_desk_sla_cycles" ADD CONSTRAINT "jrc_sd_lc_cycle_number_valid" CHECK ((number > 0));
  JRC_SCHEMA_SQL_863d32c15aae

  execute <<~'JRC_SCHEMA_SQL_685f36e9d8cb'
    ALTER TABLE "jrc_service_desk_sla_milestones" DROP CONSTRAINT "jrc_sd_milestone_calculation";
  JRC_SCHEMA_SQL_685f36e9d8cb

  execute <<~'JRC_SCHEMA_SQL_5786a02f6ee6'
    ALTER TABLE "jrc_service_desk_sla_milestones" ADD CONSTRAINT "jrc_sd_milestone_calculation" CHECK ((((due_at IS NULL) AND (calculated_at IS NULL) AND (calculator_version IS NULL)) OR ((due_at IS NOT NULL) AND (calculated_at IS NOT NULL) AND (calculator_version IS NOT NULL) AND (btrim((calculator_version)::text) <> ''::text))));
  JRC_SCHEMA_SQL_5786a02f6ee6

  execute <<~'JRC_SCHEMA_SQL_737b7b4e6ddd'
    ALTER TABLE "jrc_service_desk_sla_milestones" DROP CONSTRAINT "jrc_sd_milestone_kind";
  JRC_SCHEMA_SQL_737b7b4e6ddd

  execute <<~'JRC_SCHEMA_SQL_08f1d091b9be'
    ALTER TABLE "jrc_service_desk_sla_milestones" ADD CONSTRAINT "jrc_sd_milestone_kind" CHECK (((kind)::text = ANY (ARRAY[('first_response'::character varying)::text, ('resolution'::character varying)::text])));
  JRC_SCHEMA_SQL_08f1d091b9be

  execute <<~'JRC_SCHEMA_SQL_27d7f0efa6d0'
    ALTER TABLE "jrc_service_desk_sla_snapshots" DROP CONSTRAINT "jrc_sd_snapshot_calendar_conditions";
  JRC_SCHEMA_SQL_27d7f0efa6d0

  execute <<~'JRC_SCHEMA_SQL_e66130236996'
    ALTER TABLE "jrc_service_desk_sla_snapshots" ADD CONSTRAINT "jrc_sd_snapshot_calendar_conditions" CHECK ((jsonb_typeof(calendar_conditions) = 'object'::text));
  JRC_SCHEMA_SQL_e66130236996

  execute <<~'JRC_SCHEMA_SQL_ab80a6e33b8a'
    ALTER TABLE "jrc_service_desk_sla_snapshots" DROP CONSTRAINT "jrc_sd_snapshot_contract_conditions";
  JRC_SCHEMA_SQL_ab80a6e33b8a

  execute <<~'JRC_SCHEMA_SQL_812aad334079'
    ALTER TABLE "jrc_service_desk_sla_snapshots" ADD CONSTRAINT "jrc_sd_snapshot_contract_conditions" CHECK ((jsonb_typeof(contract_conditions) = 'object'::text));
  JRC_SCHEMA_SQL_812aad334079

  execute <<~'JRC_SCHEMA_SQL_443033ef144b'
    ALTER TABLE "jrc_service_desk_sla_snapshots" DROP CONSTRAINT "jrc_sd_snapshot_digest";
  JRC_SCHEMA_SQL_443033ef144b

  execute <<~'JRC_SCHEMA_SQL_bbf3f783f5c2'
    ALTER TABLE "jrc_service_desk_sla_snapshots" ADD CONSTRAINT "jrc_sd_snapshot_digest" CHECK (((payload_digest)::text ~ '^[a-f0-9]{64}$'::text));
  JRC_SCHEMA_SQL_bbf3f783f5c2

  execute <<~'JRC_SCHEMA_SQL_ab88256f3279'
    ALTER TABLE "jrc_service_desk_sla_snapshots" DROP CONSTRAINT "jrc_sd_snapshot_policy_conditions";
  JRC_SCHEMA_SQL_ab88256f3279

  execute <<~'JRC_SCHEMA_SQL_36a01a12b714'
    ALTER TABLE "jrc_service_desk_sla_snapshots" ADD CONSTRAINT "jrc_sd_snapshot_policy_conditions" CHECK ((jsonb_typeof(policy_conditions) = 'object'::text));
  JRC_SCHEMA_SQL_36a01a12b714

  execute <<~'JRC_SCHEMA_SQL_e142b2d55ec3'
    ALTER TABLE "jrc_service_desk_sla_snapshots" DROP CONSTRAINT "jrc_sd_snapshot_scope";
  JRC_SCHEMA_SQL_e142b2d55ec3

  execute <<~'JRC_SCHEMA_SQL_fe9ea5f1af9f'
    ALTER TABLE "jrc_service_desk_sla_snapshots" ADD CONSTRAINT "jrc_sd_snapshot_scope" CHECK (((calendar_scope)::text = ANY (ARRAY[('account'::character varying)::text, ('operator_company'::character varying)::text, ('unit'::character varying)::text])));
  JRC_SCHEMA_SQL_fe9ea5f1af9f

  execute <<~'JRC_SCHEMA_SQL_5740f2aef017'
    ALTER TABLE "jrc_service_desk_sla_snapshots" DROP CONSTRAINT "jrc_sd_snapshot_version_positive";
  JRC_SCHEMA_SQL_5740f2aef017

  execute <<~'JRC_SCHEMA_SQL_5b1d3b22e2e8'
    ALTER TABLE "jrc_service_desk_sla_snapshots" ADD CONSTRAINT "jrc_sd_snapshot_version_positive" CHECK ((version > 0));
  JRC_SCHEMA_SQL_5b1d3b22e2e8

  execute <<~'JRC_SCHEMA_SQL_8b55cf46d668'
    ALTER TABLE "jrc_service_desk_ticket_approvals" DROP CONSTRAINT "jrc_sd_r3_approval_one_authority";
  JRC_SCHEMA_SQL_8b55cf46d668

  execute <<~'JRC_SCHEMA_SQL_b340b96a7f57'
    ALTER TABLE "jrc_service_desk_ticket_approvals" ADD CONSTRAINT "jrc_sd_r3_approval_one_authority" CHECK ((num_nonnulls(approver_membership_id, approver_team_id, approver_role, approver_custom_role_id) = 1));
  JRC_SCHEMA_SQL_b340b96a7f57

  execute <<~'JRC_SCHEMA_SQL_1635b6b90ed2'
    ALTER TABLE "jrc_service_desk_ticket_events" DROP CONSTRAINT "jrc_sd_event_payload";
  JRC_SCHEMA_SQL_1635b6b90ed2

  execute <<~'JRC_SCHEMA_SQL_8ef3fe327744'
    ALTER TABLE "jrc_service_desk_ticket_events" ADD CONSTRAINT "jrc_sd_event_payload" CHECK (((jsonb_typeof(data) = 'object'::text) AND (btrim((event_type)::text) <> ''::text)));
  JRC_SCHEMA_SQL_8ef3fe327744

  execute <<~'JRC_SCHEMA_SQL_958f3d0beabc'
    ALTER TABLE "jrc_service_desk_ticket_notes" DROP CONSTRAINT "jrc_sd_note_fingerprint";
  JRC_SCHEMA_SQL_958f3d0beabc

  execute <<~'JRC_SCHEMA_SQL_3def70aed9d2'
    ALTER TABLE "jrc_service_desk_ticket_notes" ADD CONSTRAINT "jrc_sd_note_fingerprint" CHECK (((btrim((idempotency_key)::text) <> ''::text) AND ((request_fingerprint)::text ~ '^[a-f0-9]{64}$'::text)));
  JRC_SCHEMA_SQL_3def70aed9d2

  execute <<~'JRC_SCHEMA_SQL_d2fe4ae36492'
    ALTER TABLE "jrc_service_desk_ticket_notes" DROP CONSTRAINT "jrc_sd_note_notifications";
  JRC_SCHEMA_SQL_d2fe4ae36492

  execute <<~'JRC_SCHEMA_SQL_679034ccd8ec'
    ALTER TABLE "jrc_service_desk_ticket_notes" ADD CONSTRAINT "jrc_sd_note_notifications" CHECK ((((visibility)::text = 'customer'::text) OR (notification_channels = '[]'::jsonb)));
  JRC_SCHEMA_SQL_679034ccd8ec

  execute <<~'JRC_SCHEMA_SQL_7118bc7fd2f4'
    ALTER TABLE "jrc_service_desk_ticket_notes" DROP CONSTRAINT "jrc_sd_note_publication_reason";
  JRC_SCHEMA_SQL_7118bc7fd2f4

  execute <<~'JRC_SCHEMA_SQL_6ed3cbc8c488'
    ALTER TABLE "jrc_service_desk_ticket_notes" ADD CONSTRAINT "jrc_sd_note_publication_reason" CHECK (((previous_note_id IS NULL) OR ((publication_reason IS NOT NULL) AND (btrim(publication_reason) <> ''::text) AND (previous_note_id <> id))));
  JRC_SCHEMA_SQL_6ed3cbc8c488

  execute <<~'JRC_SCHEMA_SQL_01e8930ce57b'
    ALTER TABLE "jrc_service_desk_ticket_notes" DROP CONSTRAINT "jrc_sd_note_team_audience";
  JRC_SCHEMA_SQL_01e8930ce57b

  execute <<~'JRC_SCHEMA_SQL_9461641538d8'
    ALTER TABLE "jrc_service_desk_ticket_notes" ADD CONSTRAINT "jrc_sd_note_team_audience" CHECK ((((visibility)::text = 'technical_team'::text) = (audience_team_id IS NOT NULL)));
  JRC_SCHEMA_SQL_9461641538d8

  execute <<~'JRC_SCHEMA_SQL_a9c64937cd6f'
    ALTER TABLE "jrc_service_desk_ticket_notes" DROP CONSTRAINT "jrc_sd_note_visibility";
  JRC_SCHEMA_SQL_a9c64937cd6f

  execute <<~'JRC_SCHEMA_SQL_341e6ec42c26'
    ALTER TABLE "jrc_service_desk_ticket_notes" ADD CONSTRAINT "jrc_sd_note_visibility" CHECK ((((visibility)::text = ANY (ARRAY[('internal'::character varying)::text, ('technical_team'::character varying)::text, ('customer'::character varying)::text, ('public_without_notification'::character varying)::text])) AND (btrim(body) <> ''::text)));
  JRC_SCHEMA_SQL_341e6ec42c26

  execute <<~'JRC_SCHEMA_SQL_d953b1caf6a5'
    ALTER TABLE "jrc_service_desk_ticket_statuses" DROP CONSTRAINT "jrc_sd_status_initial_phase";
  JRC_SCHEMA_SQL_d953b1caf6a5

  execute <<~'JRC_SCHEMA_SQL_f55136f93a99'
    ALTER TABLE "jrc_service_desk_ticket_statuses" ADD CONSTRAINT "jrc_sd_status_initial_phase" CHECK (((NOT initial) OR ((phase)::text = 'open'::text)));
  JRC_SCHEMA_SQL_f55136f93a99

  execute <<~'JRC_SCHEMA_SQL_8b971d2d7e19'
    ALTER TABLE "jrc_service_desk_ticket_statuses" DROP CONSTRAINT "jrc_sd_status_phase";
  JRC_SCHEMA_SQL_8b971d2d7e19

  execute <<~'JRC_SCHEMA_SQL_e7115918051b'
    ALTER TABLE "jrc_service_desk_ticket_statuses" ADD CONSTRAINT "jrc_sd_status_phase" CHECK (((phase)::text = ANY (ARRAY[('open'::character varying)::text, ('waiting'::character varying)::text, ('resolved'::character varying)::text, ('closed'::character varying)::text, ('cancelled'::character varying)::text])));
  JRC_SCHEMA_SQL_e7115918051b

  execute <<~'JRC_SCHEMA_SQL_738317e1ce1d'
    ALTER TABLE "jrc_service_desk_ticket_statuses" DROP CONSTRAINT "jrc_sd_status_position";
  JRC_SCHEMA_SQL_738317e1ce1d

  execute <<~'JRC_SCHEMA_SQL_85f2bf13ddd5'
    ALTER TABLE "jrc_service_desk_ticket_statuses" ADD CONSTRAINT "jrc_sd_status_position" CHECK (("position" >= 0));
  JRC_SCHEMA_SQL_85f2bf13ddd5

  execute <<~'JRC_SCHEMA_SQL_11de4be32deb'
    ALTER TABLE "jrc_service_desk_ticket_statuses" DROP CONSTRAINT "jrc_sd_ticket_statuses_names";
  JRC_SCHEMA_SQL_11de4be32deb

  execute <<~'JRC_SCHEMA_SQL_501dbe4a1cba'
    ALTER TABLE "jrc_service_desk_ticket_statuses" ADD CONSTRAINT "jrc_sd_ticket_statuses_names" CHECK (((btrim((code)::text) <> ''::text) AND (btrim((name)::text) <> ''::text)));
  JRC_SCHEMA_SQL_501dbe4a1cba

  execute <<~'JRC_SCHEMA_SQL_8b48dc84ef17'
    ALTER TABLE "jrc_service_desk_ticket_tasks" DROP CONSTRAINT "jrc_sd_r3_task_not_self";
  JRC_SCHEMA_SQL_8b48dc84ef17

  execute <<~'JRC_SCHEMA_SQL_099af8b496c8'
    ALTER TABLE "jrc_service_desk_ticket_tasks" ADD CONSTRAINT "jrc_sd_r3_task_not_self" CHECK (((parent_task_id IS NULL) OR (parent_task_id <> id)));
  JRC_SCHEMA_SQL_099af8b496c8

  execute <<~'JRC_SCHEMA_SQL_8781250f91a0'
    ALTER TABLE "jrc_service_desk_ticket_tasks" DROP CONSTRAINT "jrc_sd_task_team_audience";
  JRC_SCHEMA_SQL_8781250f91a0

  execute <<~'JRC_SCHEMA_SQL_eb2359a86c24'
    ALTER TABLE "jrc_service_desk_ticket_tasks" ADD CONSTRAINT "jrc_sd_task_team_audience" CHECK ((((visibility)::text = 'technical_team'::text) = (audience_team_id IS NOT NULL)));
  JRC_SCHEMA_SQL_eb2359a86c24

  execute <<~'JRC_SCHEMA_SQL_35230ea4d5d7'
    ALTER TABLE "jrc_service_desk_ticket_tasks" DROP CONSTRAINT "jrc_sd_task_visibility";
  JRC_SCHEMA_SQL_35230ea4d5d7

  execute <<~'JRC_SCHEMA_SQL_331bd9b63ff2'
    ALTER TABLE "jrc_service_desk_ticket_tasks" ADD CONSTRAINT "jrc_sd_task_visibility" CHECK ((((visibility)::text = ANY (ARRAY[('internal'::character varying)::text, ('technical_team'::character varying)::text, ('customer'::character varying)::text, ('public_without_notification'::character varying)::text])) AND (btrim((title)::text) <> ''::text)));
  JRC_SCHEMA_SQL_331bd9b63ff2

  execute <<~'JRC_SCHEMA_SQL_0014f6592e3e'
    ALTER TABLE "jrc_service_desk_tickets" DROP CONSTRAINT "jrc_sd_explicit_impact_urgency";
  JRC_SCHEMA_SQL_0014f6592e3e

  execute <<~'JRC_SCHEMA_SQL_67aac605b4bd'
    ALTER TABLE "jrc_service_desk_tickets" ADD CONSTRAINT "jrc_sd_explicit_impact_urgency" CHECK ((((impact_code IS NULL) AND (urgency_code IS NULL)) OR ((impact_code IS NOT NULL) AND (urgency_code IS NOT NULL) AND ((impact_code)::text ~ '^[a-zA-Z0-9][a-zA-Z0-9_.-]{0,63}$'::text) AND ((urgency_code)::text ~ '^[a-zA-Z0-9][a-zA-Z0-9_.-]{0,63}$'::text))));
  JRC_SCHEMA_SQL_67aac605b4bd

  execute <<~'JRC_SCHEMA_SQL_c969658b5b02'
    ALTER TABLE "jrc_service_desk_tickets" DROP CONSTRAINT "jrc_sd_ticket_fingerprint";
  JRC_SCHEMA_SQL_c969658b5b02

  execute <<~'JRC_SCHEMA_SQL_260d3b01d93e'
    ALTER TABLE "jrc_service_desk_tickets" ADD CONSTRAINT "jrc_sd_ticket_fingerprint" CHECK (((request_fingerprint)::text ~ '^[a-f0-9]{64}$'::text));
  JRC_SCHEMA_SQL_260d3b01d93e

  execute <<~'JRC_SCHEMA_SQL_c34e2c2044b7'
    ALTER TABLE "jrc_service_desk_tickets" DROP CONSTRAINT "jrc_sd_ticket_required_text";
  JRC_SCHEMA_SQL_c34e2c2044b7

  execute <<~'JRC_SCHEMA_SQL_c1b144e02e55'
    ALTER TABLE "jrc_service_desk_tickets" ADD CONSTRAINT "jrc_sd_ticket_required_text" CHECK (((btrim((title)::text) <> ''::text) AND (btrim((origin_channel)::text) <> ''::text) AND (btrim((idempotency_key)::text) <> ''::text)));
  JRC_SCHEMA_SQL_c1b144e02e55

  execute <<~'JRC_SCHEMA_SQL_baa7b4b3799a'
    ALTER TABLE "jrc_service_desk_unit_memberships" DROP CONSTRAINT "jrc_sd_capacity_positive";
  JRC_SCHEMA_SQL_baa7b4b3799a

  execute <<~'JRC_SCHEMA_SQL_d67e89560269'
    ALTER TABLE "jrc_service_desk_unit_memberships" ADD CONSTRAINT "jrc_sd_capacity_positive" CHECK (((capacity IS NULL) OR (capacity > 0)));
  JRC_SCHEMA_SQL_d67e89560269

  execute <<~'JRC_SCHEMA_SQL_fa2ee1d4b1dd'
    ALTER TABLE "jrc_service_desk_unit_memberships" DROP CONSTRAINT "jrc_sd_membership_audit_only";
  JRC_SCHEMA_SQL_fa2ee1d4b1dd

  execute <<~'JRC_SCHEMA_SQL_4c85c3281f41'
    ALTER TABLE "jrc_service_desk_unit_memberships" ADD CONSTRAINT "jrc_sd_membership_audit_only" CHECK (((NOT administrative_actor) OR ((NOT active) AND ((availability)::text = 'unavailable'::text) AND (capacity IS NULL) AND (skills = '[]'::jsonb))));
  JRC_SCHEMA_SQL_4c85c3281f41

  execute <<~'JRC_SCHEMA_SQL_f98e6a9ffe40'
    ALTER TABLE "jrc_service_desk_unit_memberships" DROP CONSTRAINT "jrc_sd_membership_supervision_array";
  JRC_SCHEMA_SQL_f98e6a9ffe40

  execute <<~'JRC_SCHEMA_SQL_33377c25d9c4'
    ALTER TABLE "jrc_service_desk_unit_memberships" ADD CONSTRAINT "jrc_sd_membership_supervision_array" CHECK ((jsonb_typeof(supervision_grants) = 'array'::text));
  JRC_SCHEMA_SQL_33377c25d9c4

  execute <<~'JRC_SCHEMA_SQL_9745c9fb6417'
    ALTER TABLE "jrc_service_desk_units" DROP CONSTRAINT "jrc_sd_units_names";
  JRC_SCHEMA_SQL_9745c9fb6417

  execute <<~'JRC_SCHEMA_SQL_6197efcc38e4'
    ALTER TABLE "jrc_service_desk_units" ADD CONSTRAINT "jrc_sd_units_names" CHECK (((btrim((code)::text) <> ''::text) AND (btrim((name)::text) <> ''::text)));
  JRC_SCHEMA_SQL_6197efcc38e4

  execute <<~'JRC_SCHEMA_SQL_6b755d91d55d'
    ALTER TABLE "whatsapp_retry_attempts" DROP CONSTRAINT "whatsapp_retry_state";
  JRC_SCHEMA_SQL_6b755d91d55d

  execute <<~'JRC_SCHEMA_SQL_3c2cc0293eb3'
    ALTER TABLE "whatsapp_retry_attempts" ADD CONSTRAINT "whatsapp_retry_state" CHECK (((state)::text = ANY (ARRAY[('queued'::character varying)::text, ('submitting'::character varying)::text, ('accepted'::character varying)::text, ('delivered'::character varying)::text, ('read'::character varying)::text, ('failed'::character varying)::text, ('unknown'::character varying)::text, ('cancelled'::character varying)::text])));
  JRC_SCHEMA_SQL_3c2cc0293eb3

  execute <<~'JRC_SCHEMA_SQL_bdb7450aba4f'
    DROP INDEX "bo_delivery_dispatch_once";
  JRC_SCHEMA_SQL_bdb7450aba4f

  execute <<~'JRC_SCHEMA_SQL_0add3aeb4c6d'
    CREATE UNIQUE INDEX bo_delivery_dispatch_once ON public.jrc_backoffice_signature_delivery_events USING btree (delivery_id) WHERE ((kind)::text = 'dispatch_started'::text);
  JRC_SCHEMA_SQL_0add3aeb4c6d

  execute <<~'JRC_SCHEMA_SQL_4f45e344d034'
    DROP INDEX "bo_delivery_external_origin";
  JRC_SCHEMA_SQL_4f45e344d034

  execute <<~'JRC_SCHEMA_SQL_b4f1023a518d'
    CREATE UNIQUE INDEX bo_delivery_external_origin ON public.jrc_backoffice_signature_delivery_events USING btree (connection_id, external_id) WHERE (external_id IS NOT NULL);
  JRC_SCHEMA_SQL_b4f1023a518d

  execute <<~'JRC_SCHEMA_SQL_78ed3f6a9683'
    DROP INDEX "bo_delivery_one_external_binding";
  JRC_SCHEMA_SQL_78ed3f6a9683

  execute <<~'JRC_SCHEMA_SQL_73fe145d0ef8'
    CREATE UNIQUE INDEX bo_delivery_one_external_binding ON public.jrc_backoffice_signature_delivery_events USING btree (delivery_id) WHERE (external_id IS NOT NULL);
  JRC_SCHEMA_SQL_73fe145d0ef8

  execute <<~'JRC_SCHEMA_SQL_5d67a3a48d2e'
    DROP INDEX "cc_deferred_pause_active_key";
  JRC_SCHEMA_SQL_5d67a3a48d2e

  execute <<~'JRC_SCHEMA_SQL_959c8cd0e889'
    CREATE UNIQUE INDEX cc_deferred_pause_active_key ON public.jrc_contact_center_deferred_pause_requests USING btree (account_id, account_user_id) WHERE ((state)::text = ANY (ARRAY['pending'::text, 'blocked'::text]));
  JRC_SCHEMA_SQL_959c8cd0e889

  execute <<~'JRC_SCHEMA_SQL_f03510b1c1e8'
    DROP INDEX "cc_ending_confirmation_live";
  JRC_SCHEMA_SQL_f03510b1c1e8

  execute <<~'JRC_SCHEMA_SQL_069beae9b6ea'
    CREATE UNIQUE INDEX cc_ending_confirmation_live ON public.jrc_contact_center_ending_reason_confirmations USING btree (qualification_id) WHERE (qualification_id IS NOT NULL);
  JRC_SCHEMA_SQL_069beae9b6ea

  execute <<~'JRC_SCHEMA_SQL_76a92d262a65'
    DROP INDEX "cc_ending_execution_origin_live";
  JRC_SCHEMA_SQL_76a92d262a65

  execute <<~'JRC_SCHEMA_SQL_8bd8839b5b61'
    CREATE UNIQUE INDEX cc_ending_execution_origin_live ON public.jrc_contact_center_ending_action_origins USING btree (qualification_id) WHERE (qualification_id IS NOT NULL);
  JRC_SCHEMA_SQL_8bd8839b5b61

  execute <<~'JRC_SCHEMA_SQL_0c171a2f7a9f'
    DROP INDEX "cc_team_supervision_primary";
  JRC_SCHEMA_SQL_0c171a2f7a9f

  execute <<~'JRC_SCHEMA_SQL_e7d2df59d848'
    CREATE UNIQUE INDEX cc_team_supervision_primary ON public.jrc_contact_center_team_supervisions USING btree (team_id) WHERE (kind = 'primary'::text);
  JRC_SCHEMA_SQL_e7d2df59d848

  execute <<~'JRC_SCHEMA_SQL_c020a7c6c6b2'
    DROP INDEX "cc_typed_consent_used_once";
  JRC_SCHEMA_SQL_c020a7c6c6b2

  execute <<~'JRC_SCHEMA_SQL_a4da85230a5a'
    CREATE UNIQUE INDEX cc_typed_consent_used_once ON public.jrc_contact_center_ending_destination_attempts USING btree (account_id, consent_id) WHERE (consent_id IS NOT NULL);
  JRC_SCHEMA_SQL_a4da85230a5a

  execute <<~'JRC_SCHEMA_SQL_1791d31d0f9a'
    DROP INDEX "cc_typed_one_retry_child";
  JRC_SCHEMA_SQL_1791d31d0f9a

  execute <<~'JRC_SCHEMA_SQL_7ef1d672d923'
    CREATE UNIQUE INDEX cc_typed_one_retry_child ON public.jrc_contact_center_ending_destination_attempts USING btree (account_id, retry_of_id) WHERE (retry_of_id IS NOT NULL);
  JRC_SCHEMA_SQL_7ef1d672d923

  execute <<~'JRC_SCHEMA_SQL_77e04867b14b'
    DROP INDEX "cc_typed_one_root_attempt";
  JRC_SCHEMA_SQL_77e04867b14b

  execute <<~'JRC_SCHEMA_SQL_63c931914d7c'
    CREATE UNIQUE INDEX cc_typed_one_root_attempt ON public.jrc_contact_center_ending_destination_attempts USING btree (account_id, origin_id, rule_code, destination_kind) WHERE (retry_of_id IS NULL);
  JRC_SCHEMA_SQL_63c931914d7c

  execute <<~'JRC_SCHEMA_SQL_1ac2285b2e2f'
    DROP INDEX "contacts_one_primary_per_company";
  JRC_SCHEMA_SQL_1ac2285b2e2f

  execute <<~'JRC_SCHEMA_SQL_76703e6623d3'
    CREATE UNIQUE INDEX contacts_one_primary_per_company ON public.contacts USING btree (account_id, company_id) WHERE company_primary;
  JRC_SCHEMA_SQL_76703e6623d3

  execute <<~'JRC_SCHEMA_SQL_745ab33716e8'
    DROP INDEX "customer_segment_company_override";
  JRC_SCHEMA_SQL_745ab33716e8

  execute <<~'JRC_SCHEMA_SQL_6e444abc39b1'
    CREATE UNIQUE INDEX customer_segment_company_override ON public.jrc_customer_segment_overrides USING btree (taxonomy_id, company_id) WHERE (company_id IS NOT NULL);
  JRC_SCHEMA_SQL_6e444abc39b1

  execute <<~'JRC_SCHEMA_SQL_5f87843f81d3'
    DROP INDEX "customer_segment_contact_override";
  JRC_SCHEMA_SQL_5f87843f81d3

  execute <<~'JRC_SCHEMA_SQL_bbae5d27d76e'
    CREATE UNIQUE INDEX customer_segment_contact_override ON public.jrc_customer_segment_overrides USING btree (taxonomy_id, contact_id) WHERE (contact_id IS NOT NULL);
  JRC_SCHEMA_SQL_bbae5d27d76e

  execute <<~'JRC_SCHEMA_SQL_420a30ca76df'
    DROP INDEX "idx_captain_faq_observations_on_conversation_and_suggestion";
  JRC_SCHEMA_SQL_420a30ca76df

  execute <<~'JRC_SCHEMA_SQL_3aafcd8d69cc'
    CREATE UNIQUE INDEX idx_captain_faq_observations_on_conversation_and_suggestion ON public.captain_faq_observations USING btree (conversation_id, faq_suggestion_id) WHERE (faq_suggestion_id IS NOT NULL);
  JRC_SCHEMA_SQL_3aafcd8d69cc

  execute <<~'JRC_SCHEMA_SQL_34614d7dea1b'
    DROP INDEX "idx_jrc_ai_one_default_provider_per_account";
  JRC_SCHEMA_SQL_34614d7dea1b

  execute <<~'JRC_SCHEMA_SQL_1ed259c16daa'
    CREATE UNIQUE INDEX idx_jrc_ai_one_default_provider_per_account ON public.jrc_ai_providers USING btree (account_id) WHERE (default_provider = true);
  JRC_SCHEMA_SQL_1ed259c16daa

  execute <<~'JRC_SCHEMA_SQL_8f09a7149a65'
    DROP INDEX "idx_jrc_crm_activities_legacy_sales";
  JRC_SCHEMA_SQL_8f09a7149a65

  execute <<~'JRC_SCHEMA_SQL_a370bdbedd16'
    CREATE UNIQUE INDEX idx_jrc_crm_activities_legacy_sales ON public.jrc_crm_activities USING btree (account_id, legacy_sales_activity_id) WHERE (legacy_sales_activity_id IS NOT NULL);
  JRC_SCHEMA_SQL_a370bdbedd16

  execute <<~'JRC_SCHEMA_SQL_9c0f70c88f59'
    DROP INDEX "idx_jrc_crm_audits_legacy_sales";
  JRC_SCHEMA_SQL_9c0f70c88f59

  execute <<~'JRC_SCHEMA_SQL_d4ed2fb2a6e3'
    CREATE UNIQUE INDEX idx_jrc_crm_audits_legacy_sales ON public.jrc_crm_audit_events USING btree (account_id, legacy_sales_stage_history_id) WHERE (legacy_sales_stage_history_id IS NOT NULL);
  JRC_SCHEMA_SQL_d4ed2fb2a6e3

  execute <<~'JRC_SCHEMA_SQL_1ec64744aa37'
    DROP INDEX "idx_jrc_crm_backoffice_order_kind";
  JRC_SCHEMA_SQL_1ec64744aa37

  execute <<~'JRC_SCHEMA_SQL_f5b1a0993cd1'
    CREATE UNIQUE INDEX idx_jrc_crm_backoffice_order_kind ON public.jrc_crm_backoffice_requests USING btree (account_id, sales_order_id, request_kind) WHERE ((request_kind)::text = 'fulfillment'::text);
  JRC_SCHEMA_SQL_f5b1a0993cd1

  execute <<~'JRC_SCHEMA_SQL_a2fc1bfb75bd'
    DROP INDEX "idx_jrc_crm_deals_account_conversion";
  JRC_SCHEMA_SQL_a2fc1bfb75bd

  execute <<~'JRC_SCHEMA_SQL_8c996bc8b937'
    CREATE UNIQUE INDEX idx_jrc_crm_deals_account_conversion ON public.jrc_crm_deals USING btree (account_id, conversion_key) WHERE (conversion_key IS NOT NULL);
  JRC_SCHEMA_SQL_8c996bc8b937

  execute <<~'JRC_SCHEMA_SQL_35997c90d907'
    DROP INDEX "idx_jrc_crm_deals_legacy_sales";
  JRC_SCHEMA_SQL_35997c90d907

  execute <<~'JRC_SCHEMA_SQL_1ec288b8e94d'
    CREATE UNIQUE INDEX idx_jrc_crm_deals_legacy_sales ON public.jrc_crm_deals USING btree (account_id, legacy_sales_opportunity_id) WHERE (legacy_sales_opportunity_id IS NOT NULL);
  JRC_SCHEMA_SQL_1ec288b8e94d

  execute <<~'JRC_SCHEMA_SQL_1b43847b1581'
    DROP INDEX "idx_jrc_crm_leads_account_idempotency";
  JRC_SCHEMA_SQL_1b43847b1581

  execute <<~'JRC_SCHEMA_SQL_3ea4dbb2f20e'
    CREATE UNIQUE INDEX idx_jrc_crm_leads_account_idempotency ON public.jrc_crm_leads USING btree (account_id, idempotency_key) WHERE (idempotency_key IS NOT NULL);
  JRC_SCHEMA_SQL_3ea4dbb2f20e

  execute <<~'JRC_SCHEMA_SQL_8379e3e1a11d'
    DROP INDEX "idx_jrc_crm_order_approval_source";
  JRC_SCHEMA_SQL_8379e3e1a11d

  execute <<~'JRC_SCHEMA_SQL_2ac70e9f6c29'
    CREATE UNIQUE INDEX idx_jrc_crm_order_approval_source ON public.jrc_crm_backoffice_requests USING btree (account_id, sales_order_id) WHERE (((request_kind)::text = 'approval'::text) AND ((metadata ->> 'source'::text) = 'order_approval'::text));
  JRC_SCHEMA_SQL_2ac70e9f6c29

  execute <<~'JRC_SCHEMA_SQL_456ddca85cfd'
    DROP INDEX "idx_jrc_crm_payment_external";
  JRC_SCHEMA_SQL_456ddca85cfd

  execute <<~'JRC_SCHEMA_SQL_2c8f07bd284e'
    CREATE UNIQUE INDEX idx_jrc_crm_payment_external ON public.jrc_crm_payments USING btree (account_id, external_id) WHERE (external_id IS NOT NULL);
  JRC_SCHEMA_SQL_2c8f07bd284e

  execute <<~'JRC_SCHEMA_SQL_b6faac968bba'
    DROP INDEX "idx_jrc_crm_pipelines_legacy_sales";
  JRC_SCHEMA_SQL_b6faac968bba

  execute <<~'JRC_SCHEMA_SQL_ff3d6592c19e'
    CREATE UNIQUE INDEX idx_jrc_crm_pipelines_legacy_sales ON public.jrc_crm_pipelines USING btree (account_id, legacy_sales_pipeline_id) WHERE (legacy_sales_pipeline_id IS NOT NULL);
  JRC_SCHEMA_SQL_ff3d6592c19e

  execute <<~'JRC_SCHEMA_SQL_135a427bc41f'
    DROP INDEX "idx_jrc_crm_reasons_legacy_sales";
  JRC_SCHEMA_SQL_135a427bc41f

  execute <<~'JRC_SCHEMA_SQL_00bea40ea910'
    CREATE UNIQUE INDEX idx_jrc_crm_reasons_legacy_sales ON public.jrc_crm_lost_reasons USING btree (account_id, legacy_sales_loss_reason_id) WHERE (legacy_sales_loss_reason_id IS NOT NULL);
  JRC_SCHEMA_SQL_00bea40ea910

  execute <<~'JRC_SCHEMA_SQL_51e8732c9d7f'
    DROP INDEX "idx_jrc_crm_stages_legacy_sales";
  JRC_SCHEMA_SQL_51e8732c9d7f

  execute <<~'JRC_SCHEMA_SQL_cb778aedf4f4'
    CREATE UNIQUE INDEX idx_jrc_crm_stages_legacy_sales ON public.jrc_crm_stages USING btree (account_id, legacy_sales_stage_id) WHERE (legacy_sales_stage_id IS NOT NULL);
  JRC_SCHEMA_SQL_cb778aedf4f4

  execute <<~'JRC_SCHEMA_SQL_71804501484f'
    DROP INDEX "idx_jrc_crm_team_scope_company_unique";
  JRC_SCHEMA_SQL_71804501484f

  execute <<~'JRC_SCHEMA_SQL_5797a80f046f'
    CREATE UNIQUE INDEX idx_jrc_crm_team_scope_company_unique ON public.jrc_crm_team_scopes USING btree (team_id, company_id) WHERE (((scope)::text = 'COMPANY'::text) AND (active = true));
  JRC_SCHEMA_SQL_5797a80f046f

  execute <<~'JRC_SCHEMA_SQL_cf6d642055b1'
    DROP INDEX "idx_jrc_crm_team_scope_group_unique";
  JRC_SCHEMA_SQL_cf6d642055b1

  execute <<~'JRC_SCHEMA_SQL_6ad6ce0fbdbd'
    CREATE UNIQUE INDEX idx_jrc_crm_team_scope_group_unique ON public.jrc_crm_team_scopes USING btree (team_id) WHERE (((scope)::text = 'GROUP'::text) AND (active = true));
  JRC_SCHEMA_SQL_6ad6ce0fbdbd

  execute <<~'JRC_SCHEMA_SQL_4c78f8395c80'
    DROP INDEX "idx_jrc_crm_team_scope_unit_unique";
  JRC_SCHEMA_SQL_4c78f8395c80

  execute <<~'JRC_SCHEMA_SQL_d5f273d72c45'
    CREATE UNIQUE INDEX idx_jrc_crm_team_scope_unit_unique ON public.jrc_crm_team_scopes USING btree (team_id, business_unit_id) WHERE (((scope)::text = 'BUSINESS_UNIT'::text) AND (active = true));
  JRC_SCHEMA_SQL_d5f273d72c45

  execute <<~'JRC_SCHEMA_SQL_90a30e82b735'
    DROP INDEX "idx_jrc_crm_user_scope_company_unique";
  JRC_SCHEMA_SQL_90a30e82b735

  execute <<~'JRC_SCHEMA_SQL_af75e1b4f0e6'
    CREATE UNIQUE INDEX idx_jrc_crm_user_scope_company_unique ON public.jrc_crm_user_business_units USING btree (account_id, user_id, COALESCE(team_id, (0)::bigint), company_id) WHERE ((structure_managed = true) AND (active = true) AND ((scope)::text = 'COMPANY'::text));
  JRC_SCHEMA_SQL_af75e1b4f0e6

  execute <<~'JRC_SCHEMA_SQL_23e5b3cdda82'
    DROP INDEX "idx_jrc_crm_user_scope_group_unique";
  JRC_SCHEMA_SQL_23e5b3cdda82

  execute <<~'JRC_SCHEMA_SQL_cd6579bd779a'
    CREATE UNIQUE INDEX idx_jrc_crm_user_scope_group_unique ON public.jrc_crm_user_business_units USING btree (account_id, user_id, COALESCE(team_id, (0)::bigint)) WHERE ((structure_managed = true) AND (active = true) AND ((scope)::text = 'GROUP'::text));
  JRC_SCHEMA_SQL_cd6579bd779a

  execute <<~'JRC_SCHEMA_SQL_d97f69f5f085'
    DROP INDEX "idx_jrc_crm_user_scope_unit_unique";
  JRC_SCHEMA_SQL_d97f69f5f085

  execute <<~'JRC_SCHEMA_SQL_bdeeec389ae8'
    CREATE UNIQUE INDEX idx_jrc_crm_user_scope_unit_unique ON public.jrc_crm_user_business_units USING btree (account_id, user_id, COALESCE(team_id, (0)::bigint), business_unit_id) WHERE ((structure_managed = true) AND (active = true) AND ((scope)::text = 'BUSINESS_UNIT'::text));
  JRC_SCHEMA_SQL_bdeeec389ae8

  execute <<~'JRC_SCHEMA_SQL_b97e2f514c80'
    DROP INDEX "idx_jrc_one_live_flow_per_conversation";
  JRC_SCHEMA_SQL_b97e2f514c80

  execute <<~'JRC_SCHEMA_SQL_c9526bce3982'
    CREATE UNIQUE INDEX idx_jrc_one_live_flow_per_conversation ON public.jrc_flow_runs USING btree (conversation_id) WHERE ((status)::text = ANY (ARRAY[('running'::character varying)::text, ('waiting'::character varying)::text, ('delayed'::character varying)::text]));
  JRC_SCHEMA_SQL_c9526bce3982

  execute <<~'JRC_SCHEMA_SQL_e5e1704bae1d'
    DROP INDEX "idx_jrc_ops_project_ticket";
  JRC_SCHEMA_SQL_e5e1704bae1d

  execute <<~'JRC_SCHEMA_SQL_4ac976bf115c'
    CREATE UNIQUE INDEX idx_jrc_ops_project_ticket ON public.jrc_operations_links USING btree (account_id, project_id, ticket_id) WHERE (task_id IS NULL);
  JRC_SCHEMA_SQL_4ac976bf115c

  execute <<~'JRC_SCHEMA_SQL_574de8d04f93'
    DROP INDEX "idx_jrc_ops_project_ticket_task";
  JRC_SCHEMA_SQL_574de8d04f93

  execute <<~'JRC_SCHEMA_SQL_9adaa2dfba80'
    CREATE UNIQUE INDEX idx_jrc_ops_project_ticket_task ON public.jrc_operations_links USING btree (account_id, project_id, ticket_id, task_id) WHERE (task_id IS NOT NULL);
  JRC_SCHEMA_SQL_9adaa2dfba80

  execute <<~'JRC_SCHEMA_SQL_c539fb0c654e'
    DROP INDEX "idx_jrc_project_request";
  JRC_SCHEMA_SQL_c539fb0c654e

  execute <<~'JRC_SCHEMA_SQL_d4ca255c9a88'
    CREATE UNIQUE INDEX idx_jrc_project_request ON public.jrc_projects_projects USING btree (account_id, idempotency_key) WHERE (idempotency_key IS NOT NULL);
  JRC_SCHEMA_SQL_d4ca255c9a88

  execute <<~'JRC_SCHEMA_SQL_ce4ade382dc1'
    DROP INDEX "idx_jrc_test_authorization_available";
  JRC_SCHEMA_SQL_ce4ade382dc1

  execute <<~'JRC_SCHEMA_SQL_c0ad8836faa6'
    CREATE UNIQUE INDEX idx_jrc_test_authorization_available ON public.jrc_campaign_test_authorizations USING btree (account_id, inbox_id, phone_number) WHERE ((consumed_at IS NULL) AND (revoked_at IS NULL));
  JRC_SCHEMA_SQL_c0ad8836faa6

  execute <<~'JRC_SCHEMA_SQL_1c866e81d9b5'
    DROP INDEX "idx_operator_boleto_delivery";
  JRC_SCHEMA_SQL_1c866e81d9b5

  execute <<~'JRC_SCHEMA_SQL_7381fc0a9ea2'
    CREATE UNIQUE INDEX idx_operator_boleto_delivery ON public.jrc_operator_operations USING btree (prepared_operation_id, conversation_id) WHERE ((kind)::text = 'send_boleto'::text);
  JRC_SCHEMA_SQL_7381fc0a9ea2

  execute <<~'JRC_SCHEMA_SQL_510d3b461088'
    DROP INDEX "idx_project_comment_request";
  JRC_SCHEMA_SQL_510d3b461088

  execute <<~'JRC_SCHEMA_SQL_0d7c8c4f864d'
    CREATE UNIQUE INDEX idx_project_comment_request ON public.jrc_projects_task_comments USING btree (account_id, task_id, user_id, request_key) WHERE (request_key IS NOT NULL);
  JRC_SCHEMA_SQL_0d7c8c4f864d

  execute <<~'JRC_SCHEMA_SQL_c107a3424afc'
    DROP INDEX "index_companies_on_account_and_domain";
  JRC_SCHEMA_SQL_c107a3424afc

  execute <<~'JRC_SCHEMA_SQL_bdd265149b69'
    CREATE UNIQUE INDEX index_companies_on_account_and_domain ON public.companies USING btree (account_id, domain) WHERE (domain IS NOT NULL);
  JRC_SCHEMA_SQL_bdd265149b69

  execute <<~'JRC_SCHEMA_SQL_6bb3df6e3c3d'
    DROP INDEX "index_contacts_on_nonempty_fields";
  JRC_SCHEMA_SQL_6bb3df6e3c3d

  execute <<~'JRC_SCHEMA_SQL_511e472098e1'
    CREATE INDEX index_contacts_on_nonempty_fields ON public.contacts USING btree (account_id, email, phone_number, identifier) WHERE (((email)::text <> ''::text) OR ((phone_number)::text <> ''::text) OR ((identifier)::text <> ''::text));
  JRC_SCHEMA_SQL_511e472098e1

  execute <<~'JRC_SCHEMA_SQL_1f517f379c03'
    DROP INDEX "index_conversations_on_pending_auto_assignment";
  JRC_SCHEMA_SQL_1f517f379c03

  execute <<~'JRC_SCHEMA_SQL_f1a589f8a7f6'
    CREATE INDEX index_conversations_on_pending_auto_assignment ON public.conversations USING btree (inbox_id, id) WHERE ((auto_assignment_requested_at IS NOT NULL) AND (assignee_id IS NULL) AND (status = 0));
  JRC_SCHEMA_SQL_f1a589f8a7f6

  execute <<~'JRC_SCHEMA_SQL_34295cdc4791'
    DROP INDEX "index_email_templates_on_account_scope";
  JRC_SCHEMA_SQL_34295cdc4791

  execute <<~'JRC_SCHEMA_SQL_308e3d4c7ca0'
    CREATE UNIQUE INDEX index_email_templates_on_account_scope ON public.email_templates USING btree (account_id, name, template_type, locale) WHERE ((account_id IS NOT NULL) AND (inbox_id IS NULL));
  JRC_SCHEMA_SQL_308e3d4c7ca0

  execute <<~'JRC_SCHEMA_SQL_6d20c6670148'
    DROP INDEX "index_email_templates_on_inbox_scope";
  JRC_SCHEMA_SQL_6d20c6670148

  execute <<~'JRC_SCHEMA_SQL_0ab5db16bf4d'
    CREATE UNIQUE INDEX index_email_templates_on_inbox_scope ON public.email_templates USING btree (inbox_id, name, template_type, locale) WHERE (inbox_id IS NOT NULL);
  JRC_SCHEMA_SQL_0ab5db16bf4d

  execute <<~'JRC_SCHEMA_SQL_07f2cafb3652'
    DROP INDEX "index_email_templates_on_installation_scope";
  JRC_SCHEMA_SQL_07f2cafb3652

  execute <<~'JRC_SCHEMA_SQL_aa87a747fc3f'
    CREATE UNIQUE INDEX index_email_templates_on_installation_scope ON public.email_templates USING btree (name, template_type, locale) WHERE ((account_id IS NULL) AND (inbox_id IS NULL));
  JRC_SCHEMA_SQL_aa87a747fc3f

  execute <<~'JRC_SCHEMA_SQL_91163ff0476f'
    DROP INDEX "index_jrc_campaign_consents_active_phone";
  JRC_SCHEMA_SQL_91163ff0476f

  execute <<~'JRC_SCHEMA_SQL_72fbe63bb397'
    CREATE UNIQUE INDEX index_jrc_campaign_consents_active_phone ON public.jrc_campaign_consents USING btree (account_id, phone_number) WHERE (revoked_at IS NULL);
  JRC_SCHEMA_SQL_72fbe63bb397

  execute <<~'JRC_SCHEMA_SQL_0036b84a0479'
    DROP INDEX "index_jrc_campaign_deliveries_on_external_id";
  JRC_SCHEMA_SQL_0036b84a0479

  execute <<~'JRC_SCHEMA_SQL_ff85e9b3b9fe'
    CREATE UNIQUE INDEX index_jrc_campaign_deliveries_on_external_id ON public.jrc_campaign_deliveries USING btree (external_id) WHERE (external_id IS NOT NULL);
  JRC_SCHEMA_SQL_ff85e9b3b9fe

  execute <<~'JRC_SCHEMA_SQL_e3506b78dfa4'
    DROP INDEX "index_jrc_campaign_recipients_on_execution_id_and_email";
  JRC_SCHEMA_SQL_e3506b78dfa4

  execute <<~'JRC_SCHEMA_SQL_88ebac848c1e'
    CREATE UNIQUE INDEX index_jrc_campaign_recipients_on_execution_id_and_email ON public.jrc_campaign_recipients USING btree (execution_id, email) WHERE (email IS NOT NULL);
  JRC_SCHEMA_SQL_88ebac848c1e

  execute <<~'JRC_SCHEMA_SQL_8f2b2bf82a6d'
    DROP INDEX "index_jrc_campaign_recipients_on_execution_id_and_phone_number";
  JRC_SCHEMA_SQL_8f2b2bf82a6d

  execute <<~'JRC_SCHEMA_SQL_50cfabe80c4f'
    CREATE UNIQUE INDEX index_jrc_campaign_recipients_on_execution_id_and_phone_number ON public.jrc_campaign_recipients USING btree (execution_id, phone_number) WHERE (phone_number IS NOT NULL);
  JRC_SCHEMA_SQL_50cfabe80c4f

  execute <<~'JRC_SCHEMA_SQL_77c23f6eb26a'
    DROP INDEX "index_jrc_flow_effect_receipts_on_message_id";
  JRC_SCHEMA_SQL_77c23f6eb26a

  execute <<~'JRC_SCHEMA_SQL_40f98887adef'
    CREATE UNIQUE INDEX index_jrc_flow_effect_receipts_on_message_id ON public.jrc_flow_effect_receipts USING btree (message_id) WHERE (message_id IS NOT NULL);
  JRC_SCHEMA_SQL_40f98887adef

  execute <<~'JRC_SCHEMA_SQL_e48e849a23a8'
    DROP INDEX "index_resolved_contact_account_id";
  JRC_SCHEMA_SQL_e48e849a23a8

  execute <<~'JRC_SCHEMA_SQL_5c2dc4c3f27e'
    CREATE INDEX index_resolved_contact_account_id ON public.contacts USING btree (account_id) WHERE (((email)::text <> ''::text) OR ((phone_number)::text <> ''::text) OR ((identifier)::text <> ''::text));
  JRC_SCHEMA_SQL_5c2dc4c3f27e

  execute <<~'JRC_SCHEMA_SQL_602ec6931c8a'
    DROP INDEX "index_sales_opportunities_on_account_id_and_idempotency_key";
  JRC_SCHEMA_SQL_602ec6931c8a

  execute <<~'JRC_SCHEMA_SQL_8a093c1ed9da'
    CREATE UNIQUE INDEX index_sales_opportunities_on_account_id_and_idempotency_key ON public.sales_opportunities USING btree (account_id, idempotency_key) WHERE (idempotency_key IS NOT NULL);
  JRC_SCHEMA_SQL_8a093c1ed9da

  execute <<~'JRC_SCHEMA_SQL_f2c8d6f97c4e'
    DROP INDEX "jrc_ap_notice_pending";
  JRC_SCHEMA_SQL_f2c8d6f97c4e

  execute <<~'JRC_SCHEMA_SQL_9d31d270e83a'
    CREATE INDEX jrc_ap_notice_pending ON public.jrc_approvals_notification_outboxes USING btree (id) WHERE (completed_at IS NULL);
  JRC_SCHEMA_SQL_9d31d270e83a

  execute <<~'JRC_SCHEMA_SQL_7bba2fd4bbf8'
    DROP INDEX "jrc_broker_history_message_identity";
  JRC_SCHEMA_SQL_7bba2fd4bbf8

  execute <<~'JRC_SCHEMA_SQL_c02645d93f3f'
    CREATE UNIQUE INDEX jrc_broker_history_message_identity ON public.jrc_broker_history_receipts USING btree (account_id, message_id) WHERE (message_id IS NOT NULL);
  JRC_SCHEMA_SQL_c02645d93f3f

  execute <<~'JRC_SCHEMA_SQL_6e1ce0f9a725'
    DROP INDEX "jrc_cc_agent_state_external";
  JRC_SCHEMA_SQL_6e1ce0f9a725

  execute <<~'JRC_SCHEMA_SQL_a9724bafaed7'
    CREATE UNIQUE INDEX jrc_cc_agent_state_external ON public.jrc_contact_center_agent_state_events USING btree (account_id, external_event_id) WHERE (external_event_id IS NOT NULL);
  JRC_SCHEMA_SQL_a9724bafaed7

  execute <<~'JRC_SCHEMA_SQL_4840270f1d91'
    DROP INDEX "jrc_cc_ivr_external";
  JRC_SCHEMA_SQL_4840270f1d91

  execute <<~'JRC_SCHEMA_SQL_f5058b76b394'
    CREATE UNIQUE INDEX jrc_cc_ivr_external ON public.jrc_contact_center_ivr_events USING btree (account_id, external_event_id) WHERE (external_event_id IS NOT NULL);
  JRC_SCHEMA_SQL_f5058b76b394

  execute <<~'JRC_SCHEMA_SQL_15fbe23ab130'
    DROP INDEX "jrc_cc_leg_external";
  JRC_SCHEMA_SQL_15fbe23ab130

  execute <<~'JRC_SCHEMA_SQL_fdbe1f9d4043'
    CREATE UNIQUE INDEX jrc_cc_leg_external ON public.jrc_contact_center_call_legs USING btree (account_id, external_leg_id) WHERE (external_leg_id IS NOT NULL);
  JRC_SCHEMA_SQL_fdbe1f9d4043

  execute <<~'JRC_SCHEMA_SQL_99eb9115f044'
    DROP INDEX "jrc_cc_qualification_conversation_once";
  JRC_SCHEMA_SQL_99eb9115f044

  execute <<~'JRC_SCHEMA_SQL_8436128ccc4d'
    CREATE UNIQUE INDEX jrc_cc_qualification_conversation_once ON public.jrc_contact_center_qualifications USING btree (account_id, conversation_id, account_user_id, conversation_cycle) WHERE (conversation_id IS NOT NULL);
  JRC_SCHEMA_SQL_8436128ccc4d

  execute <<~'JRC_SCHEMA_SQL_cae5c9c33754'
    DROP INDEX "jrc_cc_qualification_pending";
  JRC_SCHEMA_SQL_cae5c9c33754

  execute <<~'JRC_SCHEMA_SQL_579d2bbcbed1'
    CREATE INDEX jrc_cc_qualification_pending ON public.jrc_contact_center_qualifications USING btree (account_id, account_user_id) WHERE (completed_at IS NULL);
  JRC_SCHEMA_SQL_579d2bbcbed1

  execute <<~'JRC_SCHEMA_SQL_e549204d50ae'
    DROP INDEX "jrc_cc_queues_external";
  JRC_SCHEMA_SQL_e549204d50ae

  execute <<~'JRC_SCHEMA_SQL_1c1b93d4faff'
    CREATE UNIQUE INDEX jrc_cc_queues_external ON public.jrc_contact_center_queues USING btree (account_id, external_ref) WHERE (external_ref IS NOT NULL);
  JRC_SCHEMA_SQL_1c1b93d4faff

  execute <<~'JRC_SCHEMA_SQL_9a214264202f'
    DROP INDEX "jrc_cc_session_external";
  JRC_SCHEMA_SQL_9a214264202f

  execute <<~'JRC_SCHEMA_SQL_6438dadbc3da'
    CREATE UNIQUE INDEX jrc_cc_session_external ON public.jrc_contact_center_call_sessions USING btree (account_id, provider, external_session_id) WHERE (external_session_id IS NOT NULL);
  JRC_SCHEMA_SQL_6438dadbc3da

  execute <<~'JRC_SCHEMA_SQL_e0a679287063'
    DROP INDEX "jrc_flow_active_account_unique";
  JRC_SCHEMA_SQL_e0a679287063

  execute <<~'JRC_SCHEMA_SQL_c55468fab60a'
    CREATE UNIQUE INDEX jrc_flow_active_account_unique ON public.jrc_flow_native_registrations USING btree (account_id) WHERE ((state)::text = 'ACTIVE'::text);
  JRC_SCHEMA_SQL_c55468fab60a

  execute <<~'JRC_SCHEMA_SQL_7ffbb0c0cb79'
    DROP INDEX "jrc_flow_callback_digest_unique";
  JRC_SCHEMA_SQL_7ffbb0c0cb79

  execute <<~'JRC_SCHEMA_SQL_ee642632dea8'
    CREATE UNIQUE INDEX jrc_flow_callback_digest_unique ON public.jrc_flow_native_registrations USING btree (callback_digest) WHERE (callback_digest IS NOT NULL);
  JRC_SCHEMA_SQL_ee642632dea8

  execute <<~'JRC_SCHEMA_SQL_4e0e05fc80d9'
    DROP INDEX "jrc_history_media_message";
  JRC_SCHEMA_SQL_4e0e05fc80d9

  execute <<~'JRC_SCHEMA_SQL_f525e378caf2'
    CREATE UNIQUE INDEX jrc_history_media_message ON public.jrc_broker_history_media USING btree (message_id) WHERE (message_id IS NOT NULL);
  JRC_SCHEMA_SQL_f525e378caf2

  execute <<~'JRC_SCHEMA_SQL_beba835b07ce'
    DROP INDEX "jrc_history_media_pending";
  JRC_SCHEMA_SQL_beba835b07ce

  execute <<~'JRC_SCHEMA_SQL_496ae837519c'
    CREATE INDEX jrc_history_media_pending ON public.jrc_broker_history_media USING btree (next_attempt_at) WHERE ((state)::text = 'ATTACH_PENDING'::text);
  JRC_SCHEMA_SQL_496ae837519c

  execute <<~'JRC_SCHEMA_SQL_ec2e74989f5b'
    DROP INDEX "jrc_sd_case_incident_unique";
  JRC_SCHEMA_SQL_ec2e74989f5b

  execute <<~'JRC_SCHEMA_SQL_6a2d3a2293da'
    CREATE UNIQUE INDEX jrc_sd_case_incident_unique ON public.jrc_service_desk_case_links USING btree (incident_id, related_incident_id) WHERE (related_incident_id IS NOT NULL);
  JRC_SCHEMA_SQL_6a2d3a2293da

  execute <<~'JRC_SCHEMA_SQL_9ce5fd81569a'
    DROP INDEX "jrc_sd_case_resource_approval_request_id_unique";
  JRC_SCHEMA_SQL_9ce5fd81569a

  execute <<~'JRC_SCHEMA_SQL_4542e5cf9233'
    CREATE UNIQUE INDEX jrc_sd_case_resource_approval_request_id_unique ON public.jrc_service_desk_case_resource_links USING btree (incident_id, approval_request_id) WHERE (approval_request_id IS NOT NULL);
  JRC_SCHEMA_SQL_4542e5cf9233

  execute <<~'JRC_SCHEMA_SQL_964b0d5074ca'
    DROP INDEX "jrc_sd_case_resource_article_id_unique";
  JRC_SCHEMA_SQL_964b0d5074ca

  execute <<~'JRC_SCHEMA_SQL_01202516eb73'
    CREATE UNIQUE INDEX jrc_sd_case_resource_article_id_unique ON public.jrc_service_desk_case_resource_links USING btree (incident_id, article_id) WHERE (article_id IS NOT NULL);
  JRC_SCHEMA_SQL_01202516eb73

  execute <<~'JRC_SCHEMA_SQL_303e75a6a60b'
    DROP INDEX "jrc_sd_case_resource_task_id_unique";
  JRC_SCHEMA_SQL_303e75a6a60b

  execute <<~'JRC_SCHEMA_SQL_9a6f2cdfce37'
    CREATE UNIQUE INDEX jrc_sd_case_resource_task_id_unique ON public.jrc_service_desk_case_resource_links USING btree (incident_id, task_id) WHERE (task_id IS NOT NULL);
  JRC_SCHEMA_SQL_9a6f2cdfce37

  execute <<~'JRC_SCHEMA_SQL_14b58da6a99d'
    DROP INDEX "jrc_sd_case_ticket_unique";
  JRC_SCHEMA_SQL_14b58da6a99d

  execute <<~'JRC_SCHEMA_SQL_4960890eb374'
    CREATE UNIQUE INDEX jrc_sd_case_ticket_unique ON public.jrc_service_desk_case_links USING btree (incident_id, ticket_id) WHERE (ticket_id IS NOT NULL);
  JRC_SCHEMA_SQL_4960890eb374

  execute <<~'JRC_SCHEMA_SQL_1f21657c9a06'
    DROP INDEX "jrc_sd_claim_request_unique";
  JRC_SCHEMA_SQL_1f21657c9a06

  execute <<~'JRC_SCHEMA_SQL_326555132e08'
    CREATE UNIQUE INDEX jrc_sd_claim_request_unique ON public.jrc_service_desk_ticket_events USING btree (account_id, unit_id, actor_membership_id, correlation_id) WHERE (((event_type)::text = 'ticket_claimed'::text) AND (correlation_id IS NOT NULL));
  JRC_SCHEMA_SQL_326555132e08

  execute <<~'JRC_SCHEMA_SQL_a38fb677f320'
    DROP INDEX "jrc_sd_delivery_manual_request_unique";
  JRC_SCHEMA_SQL_a38fb677f320

  execute <<~'JRC_SCHEMA_SQL_8e84f3aaad45'
    CREATE UNIQUE INDEX jrc_sd_delivery_manual_request_unique ON public.jrc_service_desk_notification_deliveries USING btree (account_id, unit_id, execution_membership_id, request_key) WHERE (request_key IS NOT NULL);
  JRC_SCHEMA_SQL_8e84f3aaad45

  execute <<~'JRC_SCHEMA_SQL_d23419a01073'
    DROP INDEX "jrc_sd_event_recipient_attempt_unique";
  JRC_SCHEMA_SQL_d23419a01073

  execute <<~'JRC_SCHEMA_SQL_46df6a0984ad'
    CREATE UNIQUE INDEX jrc_sd_event_recipient_attempt_unique ON public.jrc_service_desk_notification_deliveries USING btree (ticket_event_id, channel, COALESCE(recipient, ''::character varying), attempt_number) WHERE (ticket_event_id IS NOT NULL);
  JRC_SCHEMA_SQL_46df6a0984ad

  execute <<~'JRC_SCHEMA_SQL_5aabcd177de7'
    DROP INDEX "jrc_sd_lc_one_pause";
  JRC_SCHEMA_SQL_5aabcd177de7

  execute <<~'JRC_SCHEMA_SQL_d47a37f05256'
    CREATE UNIQUE INDEX jrc_sd_lc_one_pause ON public.jrc_service_desk_lifecycle_pauses USING btree (account_id, unit_id, ticket_id) WHERE (ended_at IS NULL);
  JRC_SCHEMA_SQL_d47a37f05256

  execute <<~'JRC_SCHEMA_SQL_45de894ede36'
    DROP INDEX "jrc_sd_lc_service_policy";
  JRC_SCHEMA_SQL_45de894ede36

  execute <<~'JRC_SCHEMA_SQL_96f418374321'
    CREATE UNIQUE INDEX jrc_sd_lc_service_policy ON public.jrc_service_desk_lifecycle_policies USING btree (account_id, unit_id, service_id) WHERE (service_id IS NOT NULL);
  JRC_SCHEMA_SQL_96f418374321

  execute <<~'JRC_SCHEMA_SQL_d65f3397c9a3'
    DROP INDEX "jrc_sd_lc_unit_policy";
  JRC_SCHEMA_SQL_d65f3397c9a3

  execute <<~'JRC_SCHEMA_SQL_6887d5ca2f3f'
    CREATE UNIQUE INDEX jrc_sd_lc_unit_policy ON public.jrc_service_desk_lifecycle_policies USING btree (account_id, unit_id) WHERE (service_id IS NULL);
  JRC_SCHEMA_SQL_6887d5ca2f3f

  execute <<~'JRC_SCHEMA_SQL_2eee41003629'
    DROP INDEX "jrc_sd_note_recipient_attempt_unique";
  JRC_SCHEMA_SQL_2eee41003629

  execute <<~'JRC_SCHEMA_SQL_b616fd31b38c'
    CREATE UNIQUE INDEX jrc_sd_note_recipient_attempt_unique ON public.jrc_service_desk_notification_deliveries USING btree (ticket_note_id, channel, COALESCE(recipient_contact_id, (0)::bigint), attempt_number) WHERE (ticket_note_id IS NOT NULL);
  JRC_SCHEMA_SQL_b616fd31b38c

  execute <<~'JRC_SCHEMA_SQL_9d9b37c4529c'
    DROP INDEX "jrc_sd_ola_active_kind_unique";
  JRC_SCHEMA_SQL_9d9b37c4529c

  execute <<~'JRC_SCHEMA_SQL_d8a0863f614c'
    CREATE UNIQUE INDEX jrc_sd_ola_active_kind_unique ON public.jrc_service_desk_ola_clocks USING btree (account_id, unit_id, ticket_id, kind) WHERE ((state)::text = ANY (ARRAY[('running'::character varying)::text, ('paused'::character varying)::text]));
  JRC_SCHEMA_SQL_d8a0863f614c

  execute <<~'JRC_SCHEMA_SQL_55dbdcbcc29f'
    DROP INDEX "jrc_sd_pending_deadline_scan";
  JRC_SCHEMA_SQL_55dbdcbcc29f

  execute <<~'JRC_SCHEMA_SQL_47981a5f1948'
    CREATE INDEX jrc_sd_pending_deadline_scan ON public.jrc_service_desk_ticket_approvals USING btree (due_at, id) WHERE (((status)::text = 'pending'::text) AND (deadline_rule_version_id IS NOT NULL));
  JRC_SCHEMA_SQL_47981a5f1948

  execute <<~'JRC_SCHEMA_SQL_11b0871158c1'
    DROP INDEX "jrc_sd_r3_resource_code";
  JRC_SCHEMA_SQL_11b0871158c1

  execute <<~'JRC_SCHEMA_SQL_43507640a6a0'
    CREATE UNIQUE INDEX jrc_sd_r3_resource_code ON public.jrc_service_desk_operational_resources USING btree (account_id, unit_id, resource_kind, code) WHERE (code IS NOT NULL);
  JRC_SCHEMA_SQL_43507640a6a0

  execute <<~'JRC_SCHEMA_SQL_707596a9b74b'
    DROP INDEX "jrc_sd_status_initial";
  JRC_SCHEMA_SQL_707596a9b74b

  execute <<~'JRC_SCHEMA_SQL_95c52b17a4d0'
    CREATE UNIQUE INDEX jrc_sd_status_initial ON public.jrc_service_desk_ticket_statuses USING btree (account_id, unit_id) WHERE (initial AND active);
  JRC_SCHEMA_SQL_95c52b17a4d0

  execute <<~'JRC_SCHEMA_SQL_2851322b0b5c'
    DROP INDEX "nico_broker_send_recovery";
  JRC_SCHEMA_SQL_2851322b0b5c

  execute <<~'JRC_SCHEMA_SQL_21976b7fed80'
    CREATE INDEX nico_broker_send_recovery ON public.jrc_nico_broker_send_operations USING btree (next_attempt_at, id) WHERE ((state)::text = ANY (ARRAY[('PAUSING'::character varying)::text, ('DRAINING'::character varying)::text, ('UNKNOWN'::character varying)::text, ('MESSAGE_CREATED'::character varying)::text, ('CANCELING'::character varying)::text]));
  JRC_SCHEMA_SQL_21976b7fed80

  execute <<~'JRC_SCHEMA_SQL_e6cd0333c70a'
    DROP INDEX "rel_action_return_queue";
  JRC_SCHEMA_SQL_e6cd0333c70a

  execute <<~'JRC_SCHEMA_SQL_5d6e52e9d9d0'
    CREATE INDEX rel_action_return_queue ON public.jrc_relationship_actions USING btree (account_id, owner_id, return_at) WHERE ((status)::text = ANY (ARRAY[('open'::character varying)::text, ('in_progress'::character varying)::text, ('waiting_customer'::character varying)::text, ('waiting_finance'::character varying)::text]));
  JRC_SCHEMA_SQL_5d6e52e9d9d0

  execute <<~'JRC_SCHEMA_SQL_92cc7fc579f0'
    DROP INDEX "rel_cadence_due";
  JRC_SCHEMA_SQL_92cc7fc579f0

  execute <<~'JRC_SCHEMA_SQL_99106d1a608e'
    CREATE INDEX rel_cadence_due ON public.jrc_relationship_cadence_steps USING btree (due_at) WHERE ((state)::text = 'pending'::text);
  JRC_SCHEMA_SQL_99106d1a608e

  execute <<~'JRC_SCHEMA_SQL_67761bc345f7'
    DROP INDEX "rel_doc_active_requirement";
  JRC_SCHEMA_SQL_67761bc345f7

  execute <<~'JRC_SCHEMA_SQL_25410bb2436d'
    CREATE UNIQUE INDEX rel_doc_active_requirement ON public.jrc_relationship_customer_documents USING btree (account_id, assignment_id, requirement_key) WHERE (((status)::text = 'active'::text) AND (requirement_key IS NOT NULL));
  JRC_SCHEMA_SQL_25410bb2436d

  execute <<~'JRC_SCHEMA_SQL_8dda31ee5c9b'
    DROP INDEX "rel_survey_origin_cycle_rule";
  JRC_SCHEMA_SQL_8dda31ee5c9b

  execute <<~'JRC_SCHEMA_SQL_480b59dc17ee'
    CREATE UNIQUE INDEX rel_survey_origin_cycle_rule ON public.jrc_relationship_surveys USING btree (account_id, source_type, source_id, cycle_key, rule_id, rule_version) WHERE (source_type IS NOT NULL);
  JRC_SCHEMA_SQL_480b59dc17ee

  execute <<~'JRC_SCHEMA_SQL_27227b46ed07'
    DROP INDEX "rel_unique_company";
  JRC_SCHEMA_SQL_27227b46ed07

  execute <<~'JRC_SCHEMA_SQL_d5ce4bcf92ef'
    CREATE UNIQUE INDEX rel_unique_company ON public.jrc_relationship_assignments USING btree (account_id, company_id) WHERE (company_id IS NOT NULL);
  JRC_SCHEMA_SQL_d5ce4bcf92ef

  execute <<~'JRC_SCHEMA_SQL_7b5c27de6e1b'
    DROP INDEX "rel_unique_contact";
  JRC_SCHEMA_SQL_7b5c27de6e1b

  execute <<~'JRC_SCHEMA_SQL_9cf9b1233ad8'
    CREATE UNIQUE INDEX rel_unique_contact ON public.jrc_relationship_assignments USING btree (account_id, contact_id) WHERE (contact_id IS NOT NULL);
  JRC_SCHEMA_SQL_9cf9b1233ad8

  execute <<~'JRC_SCHEMA_SQL_f0cb2e035533'
    CREATE OR REPLACE FUNCTION public.accounts_after_insert_row_tr()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
        execute format('create sequence IF NOT EXISTS conv_dpid_seq_%s', NEW.id);
        RETURN NULL;
    END;
    $function$
  JRC_SCHEMA_SQL_f0cb2e035533

  execute <<~'JRC_SCHEMA_SQL_83262cb55817'
    CREATE OR REPLACE FUNCTION public.camp_dpid_before_insert()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
        execute format('create sequence IF NOT EXISTS camp_dpid_seq_%s', NEW.id);
        RETURN NULL;
    END;
    $function$
  JRC_SCHEMA_SQL_83262cb55817

  execute <<~'JRC_SCHEMA_SQL_b951e14fffe2'
    CREATE OR REPLACE FUNCTION public.campaigns_before_insert_row_tr()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
        NEW.display_id := nextval('camp_dpid_seq_' || NEW.account_id);
        RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_b951e14fffe2

  execute <<~'JRC_SCHEMA_SQL_58e7d881b840'
    CREATE OR REPLACE FUNCTION public.cc_acw_form_first_version_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF EXISTS (SELECT 1 FROM jrc_contact_center_acw_form_templates WHERE id = NEW.id) AND NOT EXISTS (SELECT 1 FROM jrc_contact_center_acw_form_versions WHERE acw_form_template_id = NEW.id AND account_id = NEW.account_id) THEN RAISE EXCEPTION 'ACW form requires its initial revision'; END IF; RETURN NULL; END $function$
  JRC_SCHEMA_SQL_58e7d881b840

  execute <<~'JRC_SCHEMA_SQL_fcfee4020f7c'
    CREATE OR REPLACE FUNCTION public.cc_acw_form_template_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF; IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'ACW form identity is immutable'; END IF; NEW.scope_snapshot = jsonb_build_object('account_id', NEW.account_id::text); RETURN NEW; END $function$
  JRC_SCHEMA_SQL_fcfee4020f7c

  execute <<~'JRC_SCHEMA_SQL_df7537b80bce'
    CREATE OR REPLACE FUNCTION public.cc_acw_form_version_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE last_revision integer; BEGIN IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF; IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'ACW form revisions are immutable'; END IF; PERFORM 1 FROM jrc_contact_center_acw_form_templates WHERE id = NEW.acw_form_template_id AND account_id = NEW.account_id FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'ACW form unavailable'; END IF; IF NOT EXISTS (SELECT 1 FROM account_users WHERE id = NEW.actor_account_user_id AND account_id = NEW.account_id AND user_id = NEW.actor_user_id) THEN RAISE EXCEPTION 'ACW form revision actor unavailable'; END IF; SELECT COALESCE(MAX(revision), 0) INTO last_revision FROM jrc_contact_center_acw_form_versions WHERE acw_form_template_id = NEW.acw_form_template_id AND account_id = NEW.account_id; IF NEW.revision <> last_revision + 1 THEN RAISE EXCEPTION 'ACW form revision sequence conflict'; END IF; NEW.integrity_sha256 = encode(sha256(convert_to(jsonb_build_object( 'name', NEW.name, 'description', NEW.description, 'status', NEW.status, 'definition', NEW.definition)::text, 'UTF8')), 'hex'); RETURN NEW; END $function$
  JRC_SCHEMA_SQL_df7537b80bce

  execute <<~'JRC_SCHEMA_SQL_49a9b1377e91'
    CREATE OR REPLACE FUNCTION public.cc_audio_catalog_retirement_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Audio catalogue retirement history is immutable'; END IF;
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Audio catalogue account unavailable'; END IF;
      PERFORM 1 FROM jrc_contact_center_audio_assets
        WHERE id = NEW.audio_asset_id AND account_id = NEW.account_id AND unit_id = NEW.unit_id FOR UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Audio catalogue asset origin unavailable'; END IF;
      IF NOT EXISTS (SELECT 1 FROM account_users WHERE account_id = NEW.account_id AND user_id = NEW.created_by_id) THEN
        RAISE EXCEPTION 'Audio catalogue actor account unavailable';
      END IF;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_49a9b1377e91

  execute <<~'JRC_SCHEMA_SQL_c16ee5bf6c50'
    CREATE OR REPLACE FUNCTION public.cc_audio_catalog_version_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE;
      IF EXISTS (SELECT 1 FROM jrc_contact_center_audio_catalog_retirements
        WHERE account_id = NEW.account_id AND unit_id = NEW.unit_id AND audio_asset_id = NEW.audio_asset_id) THEN
        RAISE EXCEPTION 'A retired catalogue asset cannot receive new audio versions';
      END IF;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_c16ee5bf6c50

  execute <<~'JRC_SCHEMA_SQL_402270c88695'
    CREATE OR REPLACE FUNCTION public.cc_audio_synthesis_origin_required()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF NEW.source_kind = 'nico_synthesis' AND NOT EXISTS (
        SELECT 1 FROM jrc_contact_center_audio_synthesis_versions origins
        WHERE origins.audio_version_id = NEW.id AND origins.account_id = NEW.account_id AND origins.unit_id = NEW.unit_id) THEN
        RAISE EXCEPTION 'Nico audio requires durable synthesis provenance';
      END IF;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_402270c88695

  execute <<~'JRC_SCHEMA_SQL_2d4eeaead6e6'
    CREATE OR REPLACE FUNCTION public.cc_audio_synthesis_request_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE stored active_storage_blobs%ROWTYPE;
    BEGIN
      IF TG_OP = 'DELETE' THEN RAISE EXCEPTION 'Institutional synthesis receipts are historical'; END IF;
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Synthesis account unavailable'; END IF;
      IF TG_OP = 'INSERT' THEN
        IF NOT EXISTS (SELECT 1 FROM jrc_ai_providers WHERE id = NEW.provider_id AND account_id = NEW.account_id)
          OR NEW.configuration ->> 'provider_id' IS DISTINCT FROM NEW.provider_id::text
          OR NEW.configuration ->> 'adapter' IS DISTINCT FROM 'openai_speech_v1' THEN
          RAISE EXCEPTION 'Synthesis provider account unavailable';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM jrc_contact_center_units units WHERE units.id = NEW.unit_id
          AND units.account_id = NEW.account_id
          AND NULLIF(units.settings ->> 'issuer_company_id', '') IS NOT DISTINCT FROM NEW.scope_snapshot ->> 'issuer_company_id'
          AND NULLIF(units.settings ->> 'business_unit_id', '') IS NOT DISTINCT FROM NEW.scope_snapshot ->> 'business_unit_id') THEN
          RAISE EXCEPTION 'Synthesis corporate origin changed';
        END IF;
        IF NEW.state <> 'processing' OR NEW.blob_id IS NOT NULL OR NEW.saved_version_id IS NOT NULL
          OR NEW.output_sha256 IS NOT NULL OR NEW.byte_size IS NOT NULL OR NEW.provenance <> '{}'::jsonb
          OR NEW.observation <> '{}'::jsonb OR NEW.result_code IS NOT NULL THEN
          RAISE EXCEPTION 'Synthesis starts with one durable unconfirmed request';
        END IF;
        IF NOT EXISTS (SELECT 1 FROM account_users WHERE id = NEW.actor_account_user_id
          AND account_id = NEW.account_id AND user_id = NEW.actor_user_id) THEN
          RAISE EXCEPTION 'Synthesis author account unavailable';
        END IF;
      ELSE
        IF (NEW.id, NEW.account_id, NEW.unit_id, NEW.actor_user_id, NEW.actor_account_user_id,
            NEW.provider_id, NEW.idempotency_key, NEW.input_digest,
            NEW.configuration, NEW.configuration_fingerprint, NEW.scope_snapshot, NEW.created_at)
          IS DISTINCT FROM
           (OLD.id, OLD.account_id, OLD.unit_id, OLD.actor_user_id, OLD.actor_account_user_id,
            OLD.provider_id, OLD.idempotency_key, OLD.input_digest,
            OLD.configuration, OLD.configuration_fingerprint, OLD.scope_snapshot, OLD.created_at) THEN
          RAISE EXCEPTION 'Synthesis request identity and input are immutable';
        END IF;
        IF NEW.input_parameters IS DISTINCT FROM OLD.input_parameters
          AND NOT (NEW.state = 'cancelled' AND NEW.input_parameters = '{}'::jsonb) THEN
          RAISE EXCEPTION 'Synthesis request identity and input are immutable';
        END IF;
        IF NOT (NEW.state = OLD.state
          OR (OLD.state = 'processing' AND NEW.state IN ('ready', 'failed', 'uncertain', 'cancelled'))
          OR (OLD.state = 'ready' AND NEW.state IN ('saved', 'cancelled'))
          OR (OLD.state IN ('failed', 'uncertain') AND NEW.state = 'cancelled')) THEN
          RAISE EXCEPTION 'Synthesis requests cannot be automatically retried';
        END IF;
        IF OLD.state <> 'processing' AND (
          (NEW.output_sha256, NEW.byte_size, NEW.observation) IS DISTINCT FROM (OLD.output_sha256, OLD.byte_size, OLD.observation)
          OR (NEW.provenance IS DISTINCT FROM OLD.provenance
            AND NOT (NEW.state = 'cancelled' AND NEW.provenance = '{}'::jsonb))) THEN
          RAISE EXCEPTION 'Received synthesis identity is immutable';
        END IF;
        IF OLD.state = 'processing' AND NEW.state <> 'ready' AND
          (NEW.output_sha256, NEW.byte_size, NEW.provenance, NEW.observation)
          IS DISTINCT FROM (OLD.output_sha256, OLD.byte_size, OLD.provenance, OLD.observation) THEN
          RAISE EXCEPTION 'Unconfirmed synthesis cannot claim received bytes';
        END IF;
        IF OLD.state IN ('saved', 'cancelled', 'failed', 'uncertain') AND
          (NEW.blob_id, NEW.saved_version_id, NEW.result_code)
          IS DISTINCT FROM (OLD.blob_id, OLD.saved_version_id, OLD.result_code) THEN
          RAISE EXCEPTION 'Terminal synthesis receipt cannot be replaced';
        END IF;
      END IF;
      IF NEW.state = 'ready' THEN
        SELECT * INTO stored FROM active_storage_blobs WHERE id = NEW.blob_id FOR KEY SHARE;
        IF NOT FOUND OR stored.byte_size IS DISTINCT FROM NEW.byte_size
          OR stored.content_type IS DISTINCT FROM 'audio/wav'
          OR NOT cc_institutional_audio_owned(stored.metadata::text)
          OR EXISTS (SELECT 1 FROM active_storage_attachments WHERE blob_id = stored.id) THEN
          RAISE EXCEPTION 'Private synthesis bytes unavailable';
        END IF;
        IF NEW.provenance ->> 'source_kind' IS DISTINCT FROM 'nico_synthesis'
          OR NEW.provenance ->> 'account_id' IS DISTINCT FROM NEW.account_id::text
          OR NEW.provenance ->> 'unit_id' IS DISTINCT FROM NEW.unit_id::text
          OR NEW.provenance ->> 'provider_id' IS DISTINCT FROM NEW.provider_id::text
          OR NEW.provenance ->> 'requested_model' IS DISTINCT FROM NEW.configuration ->> 'model'
          OR NEW.provenance ->> 'source_text' IS DISTINCT FROM NEW.input_parameters ->> 'text'
          OR NEW.provenance ->> 'voice' IS DISTINCT FROM NEW.input_parameters ->> 'voice'
          OR NEW.provenance -> 'speed' IS DISTINCT FROM NEW.input_parameters -> 'speed'
          OR NEW.provenance ->> 'instructions' IS DISTINCT FROM NEW.input_parameters ->> 'instructions'
          OR NEW.provenance ->> 'response_format' IS DISTINCT FROM 'wav'
          OR NEW.provenance ->> 'byte_size' IS DISTINCT FROM NEW.byte_size::text
          OR NEW.provenance ->> 'audio_sha256' IS DISTINCT FROM NEW.output_sha256
          OR NEW.observation ->> 'state' IS DISTINCT FROM 'clean'
          OR NEW.observation ->> 'probe_state' IS DISTINCT FROM 'valid'
          OR NEW.observation ->> 'observed_sha256' IS DISTINCT FROM NEW.output_sha256 THEN
          RAISE EXCEPTION 'Synthesis requires its actual native inspected output';
        END IF;
      END IF;
      IF NEW.state = 'saved' AND NOT EXISTS (
        SELECT 1 FROM jrc_contact_center_audio_synthesis_versions origins
        WHERE origins.audio_synthesis_request_id = NEW.id AND origins.audio_version_id = NEW.saved_version_id
          AND origins.account_id = NEW.account_id AND origins.unit_id = NEW.unit_id
          AND origins.copied_from_version_id IS NULL) THEN
        RAISE EXCEPTION 'Synthesis save requires the exact immutable native version';
      END IF;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_2d4eeaead6e6

  execute <<~'JRC_SCHEMA_SQL_9b37655a4e58'
    CREATE OR REPLACE FUNCTION public.cc_audio_synthesis_version_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE request jrc_contact_center_audio_synthesis_requests%ROWTYPE; version jrc_contact_center_audio_versions%ROWTYPE;
    BEGIN
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Synthesis version origins are immutable'; END IF;
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE;
      SELECT * INTO request FROM jrc_contact_center_audio_synthesis_requests WHERE id = NEW.audio_synthesis_request_id
        AND account_id = NEW.account_id AND unit_id = NEW.unit_id FOR UPDATE;
      IF NOT FOUND OR request.state NOT IN ('ready', 'saved') THEN RAISE EXCEPTION 'Synthesis source unavailable'; END IF;
      SELECT * INTO version FROM jrc_contact_center_audio_versions WHERE id = NEW.audio_version_id
        AND account_id = NEW.account_id AND unit_id = NEW.unit_id;
      IF NOT FOUND OR version.source_kind <> 'nico_synthesis'
        OR version.sha256 IS DISTINCT FROM request.output_sha256 OR version.byte_size IS DISTINCT FROM request.byte_size THEN
        RAISE EXCEPTION 'Synthesis cannot claim another output';
      END IF;
      IF NEW.copied_from_version_id IS NULL THEN
        IF request.state <> 'ready' OR version.created_by_id <> request.actor_user_id THEN
          RAISE EXCEPTION 'Synthesis direct save requires the original authorized actor';
        END IF;
      ELSIF NOT EXISTS (SELECT 1 FROM jrc_contact_center_audio_synthesis_versions source
        WHERE source.audio_version_id = NEW.copied_from_version_id AND source.account_id = NEW.account_id
          AND source.unit_id = NEW.unit_id AND source.audio_synthesis_request_id = request.id) THEN
        RAISE EXCEPTION 'A synthesis copy requires its existing exact source';
      END IF;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_9b37655a4e58

  execute <<~'JRC_SCHEMA_SQL_05996926ebc8'
    CREATE OR REPLACE FUNCTION public.cc_deferred_pause_request_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF TG_OP = 'DELETE' THEN IF NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) OR NOT EXISTS (SELECT 1 FROM account_users WHERE id = OLD.account_user_id AND account_id = OLD.account_id) THEN RETURN OLD; END IF; RAISE EXCEPTION 'Deferred pause history is immutable'; END IF; IF TG_OP = 'INSERT' THEN IF NEW.state <> 'pending' OR NOT EXISTS (SELECT 1 FROM account_users WHERE id = NEW.account_user_id AND account_id = NEW.account_id AND user_id = NEW.actor_user_id) THEN RAISE EXCEPTION 'Deferred pause actor unavailable'; END IF; IF NEW.queue_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM jrc_contact_center_queues WHERE id = NEW.queue_id AND account_id = NEW.account_id) THEN RAISE EXCEPTION 'Deferred pause queue unavailable'; END IF; RETURN NEW; END IF; IF to_jsonb(NEW) - ARRAY['state','failure_code','finished_at','updated_at'] IS DISTINCT FROM to_jsonb(OLD) - ARRAY['state','failure_code','finished_at','updated_at'] OR NOT ((OLD.state = 'pending' AND NEW.state IN ('applied', 'blocked', 'cancelled')) OR (OLD.state = 'blocked' AND NEW.state = 'cancelled')) THEN RAISE EXCEPTION 'Deferred pause request is immutable'; END IF; IF NEW.state = 'applied' AND NOT EXISTS (SELECT 1 FROM jrc_contact_center_agent_state_events WHERE account_id = NEW.account_id AND account_user_id = NEW.account_user_id AND state = 'paused' AND source = 'jrc_conversas' AND reason_code = NEW.reason_code AND external_event_id = 'operator:deferred-pause:' || NEW.request_id::text AND metadata -> 'provider_confirmed' = 'false'::jsonb) THEN RAISE EXCEPTION 'Deferred pause native event required'; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_05996926ebc8

  execute <<~'JRC_SCHEMA_SQL_92d5fb7e7cd6'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_capture_completion()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE origin_key bigint;
    BEGIN
      IF OLD.completed_at IS NOT NULL OR NEW.completed_at IS NULL OR NEW.channel IS DISTINCT FROM 'voice' THEN RETURN NEW; END IF;
      SELECT id INTO origin_key FROM jrc_contact_center_ending_action_origins
        WHERE account_id = NEW.account_id AND source_qualification_id = NEW.id
          AND actor_account_user_id = NEW.account_user_id AND call_session_id = NEW.call_session_id;
      IF NOT FOUND THEN RETURN NEW; END IF;
      INSERT INTO jrc_contact_center_ending_action_completions (account_id, origin_id)
        VALUES (NEW.account_id, origin_key) ON CONFLICT (account_id, origin_id) DO NOTHING;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_92d5fb7e7cd6

  execute <<~'JRC_SCHEMA_SQL_327493a33ab4'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_capture_pending()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF NEW.state IS DISTINCT FROM 'acw' OR NEW.source IS DISTINCT FROM 'jrc_conversas'
        OR NOT (NEW.metadata ? 'qualification_id') THEN RETURN NEW; END IF;
      -- Do not acquire a late Account FOR UPDATE after an event's native FK check.
      -- Native pending creation already holds its account mutex; independent writes
      -- must retain the same uniqueness semantics and cannot mutate an old origin.
      INSERT INTO jrc_contact_center_ending_action_origins (account_id, origin_event_id)
        VALUES (NEW.account_id, NEW.id) ON CONFLICT (account_id, origin_event_id) DO NOTHING;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_327493a33ab4

  execute <<~'JRC_SCHEMA_SQL_f65533851733'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_capture_queue_scope(queue_key bigint)
     RETURNS bigint
     LANGUAGE plpgsql
    AS $function$
    DECLARE native_queue jrc_contact_center_queues%ROWTYPE;
      previous jrc_contact_center_ending_action_queue_scopes%ROWTYPE;
      document jsonb; digest text; captured_key bigint;
    BEGIN
      SELECT * INTO native_queue FROM jrc_contact_center_queues WHERE id = queue_key FOR UPDATE;
      IF NOT FOUND OR NOT EXISTS (SELECT 1 FROM accounts WHERE id = native_queue.account_id) THEN RETURN NULL; END IF;
      document = cc_ending_action_queue_scope_document(native_queue.id);
      digest = encode(sha256(convert_to(document::text, 'UTF8')), 'hex');
      SELECT * INTO previous FROM jrc_contact_center_ending_action_queue_scopes
        WHERE account_id = native_queue.account_id AND source_queue_id = native_queue.id ORDER BY revision DESC LIMIT 1;
      IF previous.id IS NOT NULL AND previous.scope_digest = digest THEN RETURN previous.id; END IF;
      INSERT INTO jrc_contact_center_ending_action_queue_scopes(account_id, source_queue_id)
        VALUES(native_queue.account_id, native_queue.id) RETURNING id INTO captured_key;
      RETURN captured_key;
    END $function$
  JRC_SCHEMA_SQL_f65533851733

  execute <<~'JRC_SCHEMA_SQL_5b136167fbcf'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_completion_document(origin_key bigint)
     RETURNS jsonb
     LANGUAGE plpgsql
     STABLE
    AS $function$
    DECLARE origin jrc_contact_center_ending_action_origins%ROWTYPE;
      qualification jrc_contact_center_qualifications%ROWTYPE;
      form_key bigint;
    BEGIN
      SELECT * INTO origin FROM jrc_contact_center_ending_action_origins WHERE id = origin_key;
      IF NOT FOUND THEN RETURN NULL; END IF;
      SELECT * INTO qualification FROM jrc_contact_center_qualifications
        WHERE id = origin.source_qualification_id AND account_id = origin.account_id
          AND account_user_id = origin.actor_account_user_id AND call_session_id = origin.call_session_id
          AND channel = 'voice' AND completed_at IS NOT NULL AND started_at IS NOT NULL;
      IF NOT FOUND THEN RETURN NULL; END IF;
      SELECT id INTO form_key FROM jrc_contact_center_qualification_forms
        WHERE account_id = origin.account_id AND qualification_id = qualification.id;
      RETURN jsonb_build_object('version', 1, 'origin_id', origin.id, 'account_id', origin.account_id,
        'source_qualification_id', qualification.id, 'call_session_id', origin.call_session_id,
        'actor_account_user_id', origin.actor_account_user_id, 'actor_user_id', origin.actor_user_id,
        'rule_version_id', origin.version_id, 'queue_scope_version_id', origin.queue_scope_version_id,
        'reason_code', qualification.reason_code, 'outcome_code', qualification.outcome_code,
        'started_at', qualification.started_at, 'completed_at', qualification.completed_at,
        'qualification_form_id', form_key);
    END $function$
  JRC_SCHEMA_SQL_5b136167fbcf

  execute <<~'JRC_SCHEMA_SQL_068dc3c06ba7'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_completion_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE origin jrc_contact_center_ending_action_origins%ROWTYPE;
      document jsonb;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Ending action completion evidence is immutable'; END IF;
      IF NEW.source_qualification_id IS NOT NULL OR NEW.reason_code IS NOT NULL OR NEW.outcome_code IS NOT NULL
        OR NEW.completed_at IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL
        OR NEW.private_completion_evidence IS DISTINCT FROM '{}'::jsonb THEN
        RAISE EXCEPTION 'Ending action completion provenance is server generated';
      END IF;
      SELECT * INTO origin FROM jrc_contact_center_ending_action_origins
        WHERE id = NEW.origin_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending action completion origin unavailable'; END IF;
      PERFORM 1 FROM jrc_contact_center_qualifications
        WHERE id = origin.source_qualification_id AND account_id = origin.account_id FOR UPDATE;
      document = cc_ending_action_completion_document(origin.id);
      IF document IS NULL OR COALESCE(btrim(document ->> 'reason_code'), '') = ''
        OR COALESCE(btrim(document ->> 'outcome_code'), '') = '' THEN
        RAISE EXCEPTION 'Ending action native completion unavailable';
      END IF;
      -- The configuration writer will require registered reasons for armed queues.
      -- Prove this exact historical catalogue, never a replacement current setting.
      IF NOT EXISTS (
        SELECT 1 FROM jrc_contact_center_ending_reason_versions catalog,
          LATERAL jsonb_array_elements(catalog.definition -> 'entries') reason
        WHERE catalog.id = origin.ending_reason_catalog_id AND catalog.account_id = origin.account_id
          AND reason ->> 'code' = document ->> 'reason_code' AND reason -> 'active' = 'true'::jsonb
          AND catalog.definition -> 'required_queue_ids' @> to_jsonb(ARRAY[origin.queue_id::text])
      ) THEN RAISE EXCEPTION 'Ending action original registered classification unavailable'; END IF;
      NEW.source_qualification_id = origin.source_qualification_id;
      NEW.reason_code = document ->> 'reason_code';
      NEW.outcome_code = document ->> 'outcome_code';
      NEW.completed_at = (document ->> 'completed_at')::timestamp;
      NEW.private_completion_evidence = document;
      NEW.created_at = timezone('UTC', clock_timestamp());
      NEW.integrity_sha256 = encode(sha256(convert_to(jsonb_build_object('account_id', NEW.account_id,
        'origin_id', NEW.origin_id, 'payload', NEW.private_completion_evidence, 'created_at', NEW.created_at)::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_068dc3c06ba7

  execute <<~'JRC_SCHEMA_SQL_af69e0a9b207'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_completion_matches(origin_key bigint, qualification_key bigint)
     RETURNS boolean
     LANGUAGE sql
     STABLE
    AS $function$
      SELECT EXISTS (
        SELECT 1 FROM jrc_contact_center_ending_action_completions completed
        WHERE completed.origin_id = origin_key AND completed.source_qualification_id = qualification_key
          AND completed.private_completion_evidence = cc_ending_action_completion_document(origin_key)
          AND completed.integrity_sha256 = encode(sha256(convert_to(jsonb_build_object('account_id', completed.account_id,
            'origin_id', completed.origin_id, 'payload', completed.private_completion_evidence, 'created_at', completed.created_at)::text, 'UTF8')), 'hex')
      )
    $function$
  JRC_SCHEMA_SQL_af69e0a9b207

  execute <<~'JRC_SCHEMA_SQL_eea6ec829986'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_corporate_scope_changed()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE resource_key bigint; setting_key text; queue_key bigint;
    BEGIN
      resource_key = CASE WHEN TG_OP = 'DELETE' THEN OLD.id ELSE NEW.id END;
      IF TG_TABLE_NAME = 'companies' THEN setting_key = 'issuer_company_id';
      ELSIF TG_TABLE_NAME = 'jrc_crm_business_units' THEN setting_key = 'business_unit_id';
      ELSE RAISE EXCEPTION 'Unknown ending action scope source'; END IF;
      FOR queue_key IN SELECT queues.id FROM jrc_contact_center_queues queues
        JOIN jrc_contact_center_units units ON units.id = queues.unit_id AND units.account_id = queues.account_id
        WHERE units.settings ->> setting_key = resource_key::text ORDER BY queues.id LOOP
        PERFORM cc_ending_action_capture_queue_scope(queue_key);
      END LOOP;
      IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_eea6ec829986

  execute <<~'JRC_SCHEMA_SQL_4fc7a02e032f'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_definition_digest(document jsonb)
     RETURNS text
     LANGUAGE sql
     IMMUTABLE STRICT
    AS $function$
      SELECT encode(sha256(convert_to(document::text, 'UTF8')), 'hex')
    $function$
  JRC_SCHEMA_SQL_4fc7a02e032f

  execute <<~'JRC_SCHEMA_SQL_a6ef0edc67a0'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_leg_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE selected_id bigint;
      started timestamp without time zone;
      definition jsonb;
    BEGIN
      IF TG_OP = 'UPDATE' THEN
        IF NEW.ending_action_scope_version_id IS DISTINCT FROM OLD.ending_action_scope_version_id
          OR NEW.ending_action_captured_started_at IS DISTINCT FROM OLD.ending_action_captured_started_at
          OR (OLD.ending_action_scope_version_id IS NOT NULL AND
            (NEW.account_id, NEW.call_session_id) IS DISTINCT FROM (OLD.account_id, OLD.call_session_id)) THEN
          RAISE EXCEPTION 'Call leg ending action origin is immutable';
        END IF;
        RETURN NEW;
      END IF;
      IF NEW.ending_action_scope_version_id IS NOT NULL OR NEW.ending_action_captured_started_at IS NOT NULL THEN
        RAISE EXCEPTION 'Call leg ending action origin is server generated';
      END IF;
      SELECT ending_reason_captured_started_at INTO started FROM jrc_contact_center_call_sessions
        WHERE id = NEW.call_session_id AND account_id = NEW.account_id AND ending_reason_version_id IS NOT NULL;
      IF NOT FOUND OR started IS NULL THEN RETURN NEW; END IF;
      SELECT private_definition INTO definition FROM jrc_contact_center_ending_action_versions
        WHERE account_id = NEW.account_id AND created_at <= started ORDER BY created_at DESC, revision DESC LIMIT 1;
      IF NOT FOUND OR NOT EXISTS (SELECT 1 FROM jsonb_array_elements(definition -> 'entries') rule
        WHERE rule -> 'active' = 'true'::jsonb
          AND rule ->> 'execution_mode' IN ('automatic', 'agent_confirmation')) THEN
        RETURN NEW;
      END IF;
      -- Capturing evidence does not enable effects; a future executor still needs
      -- its explicit server-issued readiness in this exact pinned version.
      -- Unknown queue at the observed leg creation stays without evidence. Do not fill it
      -- from the session's later current queue or from a provider correction.
      SELECT id INTO selected_id FROM jrc_contact_center_ending_action_queue_scopes
        WHERE account_id = NEW.account_id AND source_queue_id = NEW.queue_id AND created_at <= NEW.started_at
        ORDER BY created_at DESC, revision DESC LIMIT 1;
      NEW.ending_action_scope_version_id = selected_id;
      NEW.ending_action_captured_started_at = CASE WHEN selected_id IS NULL THEN NULL ELSE NEW.started_at END;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_a6ef0edc67a0

  execute <<~'JRC_SCHEMA_SQL_8af3bd6ff54e'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_origin_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE source jrc_contact_center_agent_state_events%ROWTYPE;
      qualification jrc_contact_center_qualifications%ROWTYPE;
      session jrc_contact_center_call_sessions%ROWTYPE;
      leg jrc_contact_center_call_legs%ROWTYPE;
      scope jrc_contact_center_ending_action_queue_scopes%ROWTYPE;
      version jrc_contact_center_ending_action_versions%ROWTYPE;
      person account_users%ROWTYPE;
      snapshot jsonb;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP = 'UPDATE' AND OLD.qualification_id IS NOT NULL AND NEW.qualification_id IS NULL
        AND (to_jsonb(NEW) - 'qualification_id') = (to_jsonb(OLD) - 'qualification_id')
        AND NOT EXISTS (SELECT 1 FROM jrc_contact_center_qualifications WHERE id = OLD.qualification_id) THEN
        RETURN NEW;
      END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Ending action original evidence is immutable'; END IF;
      IF NEW.source_qualification_id IS NOT NULL OR NEW.qualification_id IS NOT NULL
        OR NEW.call_session_id IS NOT NULL OR NEW.call_leg_id IS NOT NULL
        OR NEW.actor_account_user_id IS NOT NULL OR NEW.actor_user_id IS NOT NULL
        OR NEW.version_id IS NOT NULL OR NEW.ending_reason_catalog_id IS NOT NULL
        OR NEW.queue_scope_version_id IS NOT NULL OR NEW.queue_id IS NOT NULL OR NEW.unit_id IS NOT NULL
        OR NEW.issuer_company_id IS NOT NULL OR NEW.business_unit_id IS NOT NULL
        OR NEW.integrity_sha256 IS NOT NULL OR NEW.created_at IS NOT NULL OR NEW.private_origin_evidence IS DISTINCT FROM '{}'::jsonb THEN
        RAISE EXCEPTION 'Ending action original evidence is server generated';
      END IF;
      SELECT * INTO source FROM jrc_contact_center_agent_state_events
        WHERE id = NEW.origin_event_id AND account_id = NEW.account_id;
      IF NOT FOUND OR source.state IS DISTINCT FROM 'acw' OR source.source IS DISTINCT FROM 'jrc_conversas' THEN
        RAISE EXCEPTION 'Ending action native origin event unavailable';
      END IF;
      snapshot = source.metadata -> 'ending_reason_snapshot_v1';
      IF snapshot IS NULL OR snapshot -> 'required' IS DISTINCT FROM 'true'::jsonb THEN RETURN NULL; END IF;
      SELECT * INTO qualification FROM jrc_contact_center_qualifications
        WHERE id::text = source.metadata ->> 'qualification_id' AND account_id = source.account_id
          AND account_user_id = source.account_user_id AND channel = 'voice' AND completed_at IS NULL;
      IF NOT FOUND OR source.external_event_id IS DISTINCT FROM 'qualification:' || qualification.id::text || ':pending' THEN
        RETURN NULL;
      END IF;
      SELECT * INTO session FROM jrc_contact_center_call_sessions
        WHERE id = qualification.call_session_id AND account_id = source.account_id;
      IF NOT FOUND OR session.ending_reason_captured_started_at IS NULL OR session.ending_reason_version_id IS NULL THEN RETURN NULL; END IF;
      SELECT * INTO leg FROM jrc_contact_center_call_legs
        WHERE id::text = snapshot ->> 'call_leg_id' AND account_id = source.account_id
          AND call_session_id = session.id AND account_user_id = qualification.account_user_id AND answered_at IS NOT NULL;
      IF NOT FOUND OR leg.ending_action_scope_version_id IS NULL THEN RETURN NULL; END IF;
      IF session.status NOT IN ('ended', 'failed') AND leg.status NOT IN ('ended', 'failed', 'transferred') THEN RETURN NULL; END IF;
      SELECT * INTO scope FROM jrc_contact_center_ending_action_queue_scopes
        WHERE id = leg.ending_action_scope_version_id AND account_id = source.account_id;
      IF NOT FOUND OR scope.scope_state IS DISTINCT FROM 'mapped' OR scope.issuer_company_id IS NULL THEN RETURN NULL; END IF;
      IF scope.source_queue_id IS DISTINCT FROM leg.queue_id
        OR snapshot ->> 'queue_id' IS DISTINCT FROM scope.source_queue_id::text
        OR snapshot ->> 'unit_id' IS DISTINCT FROM scope.unit_id::text
        OR snapshot ->> 'catalogue_id' IS DISTINCT FROM session.ending_reason_version_id::text THEN
        RETURN NULL;
      END IF;
      -- Reuse the existing database-immutable first-observed call start. Effective
      -- rule times are generated by the private ledger's database guard; no caller
      -- date, current mutable call timestamp or retrospective permission is used.
      SELECT * INTO version FROM jrc_contact_center_ending_action_versions
        WHERE account_id = source.account_id AND created_at <= session.ending_reason_captured_started_at
        ORDER BY created_at DESC, revision DESC LIMIT 1;
      IF NOT FOUND THEN RETURN NULL; END IF;
      IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(version.private_definition -> 'entries') rule
        WHERE rule -> 'active' = 'true'::jsonb AND rule ->> 'queue_id' = scope.source_queue_id::text
          AND rule ->> 'execution_mode' IN ('automatic', 'agent_confirmation')
          AND rule #>> '{scope,queue_scope_version_id}' = scope.id::text
          AND rule #>> '{scope,integrity_sha256}' = scope.integrity_sha256) THEN
        RETURN NULL;
      END IF;
      SELECT * INTO person FROM account_users WHERE id = qualification.account_user_id AND account_id = source.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending action original actor unavailable'; END IF;
      NEW.qualification_id = qualification.id;
      NEW.source_qualification_id = qualification.id;
      NEW.call_session_id = session.id;
      NEW.call_leg_id = leg.id;
      NEW.actor_account_user_id = person.id;
      NEW.actor_user_id = person.user_id;
      NEW.version_id = version.id;
      NEW.ending_reason_catalog_id = session.ending_reason_version_id;
      NEW.queue_scope_version_id = scope.id;
      NEW.queue_id = scope.source_queue_id;
      NEW.unit_id = scope.unit_id;
      NEW.issuer_company_id = scope.issuer_company_id;
      NEW.business_unit_id = scope.business_unit_id;
      NEW.created_at = timezone('UTC', clock_timestamp());
      NEW.private_origin_evidence = jsonb_build_object('version', 1, 'source_qualification_id', qualification.id,
        'call_session_id', session.id, 'call_leg_id', leg.id, 'origin_event_id', source.id,
        'leg_terminal_state', leg.status, 'session_state_at_capture', session.status,
        'actor_account_user_id', person.id, 'actor_user_id', person.user_id,
        'contact_id', session.contact_id, 'company_id', session.company_id,
        'rule_version_id', version.id, 'ending_reason_catalog_id', session.ending_reason_version_id,
        'queue_scope_version_id', scope.id, 'scope_integrity_sha256', scope.integrity_sha256,
        'queue_id', scope.source_queue_id, 'unit_id', scope.unit_id,
        'issuer_company_id', scope.issuer_company_id, 'business_unit_id', scope.business_unit_id,
        'captured_call_started_at', session.ending_reason_captured_started_at,
        'captured_leg_started_at', leg.ending_action_captured_started_at);
      NEW.integrity_sha256 = encode(sha256(convert_to(jsonb_build_object('account_id', NEW.account_id,
        'origin_event_id', NEW.origin_event_id, 'payload', NEW.private_origin_evidence, 'created_at', NEW.created_at)::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_8af3bd6ff54e

  execute <<~'JRC_SCHEMA_SQL_eac4b3a9c481'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_queue_changed()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      PERFORM cc_ending_action_capture_queue_scope(NEW.id);
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_eac4b3a9c481

  execute <<~'JRC_SCHEMA_SQL_24f8c4506869'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_queue_scope_at(account_key bigint, queue_key bigint, observed_at timestamp without time zone)
     RETURNS bigint
     LANGUAGE sql
     STABLE
    AS $function$
      SELECT id FROM jrc_contact_center_ending_action_queue_scopes
      WHERE account_id = account_key AND source_queue_id = queue_key AND created_at <= observed_at
      ORDER BY created_at DESC, revision DESC LIMIT 1
    $function$
  JRC_SCHEMA_SQL_24f8c4506869

  execute <<~'JRC_SCHEMA_SQL_857b2aeae28c'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_queue_scope_document(queue_key bigint)
     RETURNS jsonb
     LANGUAGE plpgsql
    AS $function$
    DECLARE native_queue jrc_contact_center_queues%ROWTYPE;
      native_unit jrc_contact_center_units%ROWTYPE;
      issuer_value jsonb; business_value jsonb; issuer_key bigint; business_key bigint;
      scope_state text := 'unmapped'; scope_reason text := 'unmapped'; source_hash text;
    BEGIN
      SELECT * INTO native_queue FROM jrc_contact_center_queues WHERE id = queue_key;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending action queue unavailable'; END IF;
      SELECT * INTO native_unit FROM jrc_contact_center_units
        WHERE id = native_queue.unit_id AND account_id = native_queue.account_id;
      IF NOT FOUND THEN
        scope_state = 'invalid'; scope_reason = 'operational_unit_unavailable';
      ELSE
        issuer_value = native_unit.settings -> 'issuer_company_id';
        business_value = native_unit.settings -> 'business_unit_id';
        issuer_key = cc_ending_action_scope_id(issuer_value);
        business_key = cc_ending_action_scope_id(business_value);
        IF jsonb_typeof(native_unit.settings) IS DISTINCT FROM 'object' THEN
          scope_state = 'invalid'; scope_reason = 'invalid_scope_shape';
        ELSIF (issuer_value IS NULL OR issuer_value = 'null'::jsonb)
          AND (business_value IS NULL OR business_value = 'null'::jsonb) THEN
          scope_state = 'unmapped'; scope_reason = 'unmapped';
        ELSIF issuer_key IS NULL OR (business_value IS NOT NULL AND business_value <> 'null'::jsonb AND business_key IS NULL) THEN
          scope_state = 'invalid'; scope_reason = 'invalid_scope_identity';
          issuer_key = NULL; business_key = NULL;
        ELSIF NOT EXISTS (SELECT 1 FROM companies WHERE id = issuer_key AND account_id = native_queue.account_id
          AND relationship_type = 'internal' AND active IS TRUE) THEN
          scope_state = 'invalid'; scope_reason = 'issuer_unavailable'; issuer_key = NULL; business_key = NULL;
        ELSIF business_key IS NOT NULL AND NOT EXISTS (SELECT 1 FROM jrc_crm_business_units
          WHERE id = business_key AND account_id = native_queue.account_id AND company_id = issuer_key AND active IS TRUE) THEN
          scope_state = 'invalid'; scope_reason = 'business_unit_unavailable'; business_key = NULL;
        ELSE
          scope_state = 'mapped'; scope_reason = 'mapped';
        END IF;
      END IF;
      -- Hash only scope keys, never full operational settings or credentials.
      source_hash = encode(sha256(convert_to(jsonb_build_object('issuer', issuer_value, 'business', business_value,
        'settings_kind', jsonb_typeof(native_unit.settings))::text, 'UTF8')), 'hex');
      RETURN jsonb_build_object('version', 1, 'account_id', native_queue.account_id, 'source_queue_id', native_queue.id,
        'unit_id', native_queue.unit_id, 'issuer_company_id', issuer_key, 'business_unit_id', business_key,
        'scope_state', scope_state, 'scope_reason', scope_reason, 'raw_scope_sha256', source_hash);
    END $function$
  JRC_SCHEMA_SQL_857b2aeae28c

  execute <<~'JRC_SCHEMA_SQL_6ab5896f3014'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_queue_scope_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE native_queue jrc_contact_center_queues%ROWTYPE;
      previous jrc_contact_center_ending_action_queue_scopes%ROWTYPE;
      document jsonb; captured timestamp without time zone;
    BEGIN
      IF TG_OP = 'DELETE' THEN
        IF EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN
          RAISE EXCEPTION 'Ending action queue scope history is immutable';
        END IF;
        RETURN OLD;
      END IF;
      IF TG_OP = 'UPDATE' THEN
        IF OLD.queue_id = OLD.source_queue_id AND NEW.queue_id IS NULL
          AND (to_jsonb(NEW) - 'queue_id') = (to_jsonb(OLD) - 'queue_id')
          AND NOT EXISTS (SELECT 1 FROM jrc_contact_center_queues WHERE id = OLD.queue_id) THEN RETURN NEW; END IF;
        RAISE EXCEPTION 'Ending action queue scope history is immutable';
      END IF;
      IF NEW.queue_id IS NOT NULL OR NEW.unit_id IS NOT NULL OR NEW.revision IS NOT NULL
        OR NEW.issuer_company_id IS NOT NULL OR NEW.business_unit_id IS NOT NULL OR NEW.scope_state IS NOT NULL
        OR NEW.scope_digest IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL OR NEW.created_at IS NOT NULL
        OR NEW.payload IS DISTINCT FROM '{}'::jsonb THEN RAISE EXCEPTION 'Ending action scope provenance is server generated'; END IF;
      SELECT * INTO native_queue FROM jrc_contact_center_queues
        WHERE id = NEW.source_queue_id AND account_id = NEW.account_id FOR UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending action queue identity mismatch'; END IF;
      SELECT * INTO previous FROM jrc_contact_center_ending_action_queue_scopes
        WHERE account_id = NEW.account_id AND source_queue_id = NEW.source_queue_id ORDER BY revision DESC LIMIT 1;
      captured = timezone('UTC', clock_timestamp());
      IF previous.id IS NOT NULL AND captured <= previous.created_at THEN
        RAISE EXCEPTION 'Ending action scope clock order unavailable';
      END IF;
      document = cc_ending_action_queue_scope_document(native_queue.id);
      NEW.queue_id = native_queue.id;
      NEW.unit_id = (document ->> 'unit_id')::bigint;
      NEW.revision = COALESCE(previous.revision, 0) + 1;
      NEW.issuer_company_id = (document ->> 'issuer_company_id')::bigint;
      NEW.business_unit_id = (document ->> 'business_unit_id')::bigint;
      NEW.scope_state = document ->> 'scope_state';
      NEW.scope_digest = encode(sha256(convert_to(document::text, 'UTF8')), 'hex');
      NEW.payload = document;
      NEW.created_at = captured;
      NEW.integrity_sha256 = encode(sha256(convert_to(jsonb_build_object('account_id', NEW.account_id,
        'source_queue_id', NEW.source_queue_id, 'revision', NEW.revision, 'payload', NEW.payload,
        'created_at', NEW.created_at)::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_6ab5896f3014

  execute <<~'JRC_SCHEMA_SQL_a75033b504b7'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_readiness_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE version jrc_contact_center_ending_action_versions%ROWTYPE;
      member account_users%ROWTYPE;
      queue jrc_contact_center_queues%ROWTYPE;
      unit jrc_contact_center_units%ROWTYPE;
      scope jrc_contact_center_ending_action_queue_scopes%ROWTYPE;
      rule jsonb;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Ending execution readiness is immutable'; END IF;
      IF NEW.actor_user_id IS NOT NULL OR NEW.rule_sha256 IS NOT NULL OR NEW.source_timezone IS NOT NULL
        OR NEW.cutoff_call_id IS NOT NULL OR NEW.cutoff_leg_id IS NOT NULL OR NEW.created_at IS NOT NULL THEN
        RAISE EXCEPTION 'Ending execution readiness evidence is server generated';
      END IF;
      -- Serialize with native configuration writers even for a direct database
      -- insert. This mutex is not a substitute for the caller's native policies.
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending readiness account unavailable'; END IF;
      SELECT * INTO version FROM jrc_contact_center_ending_action_versions
        WHERE id = NEW.version_id AND account_id = NEW.account_id;
      IF NOT FOUND OR version.revision IS DISTINCT FROM (SELECT max(revision)
        FROM jrc_contact_center_ending_action_versions WHERE account_id = NEW.account_id) THEN
        RAISE EXCEPTION 'Current ending rule version required';
      END IF;
      SELECT entry INTO rule FROM jsonb_array_elements(version.private_definition -> 'entries') entry
        WHERE entry ->> 'code' = NEW.rule_code;
      IF rule IS NULL OR rule -> 'active' IS DISTINCT FROM 'true'::jsonb
        OR rule ->> 'execution_mode' NOT IN ('automatic', 'agent_confirmation')
        OR rule ->> 'execution_mode' IS NULL THEN
        RAISE EXCEPTION 'Explicit active ending rule required';
      END IF;
      SELECT * INTO member FROM account_users WHERE id = NEW.actor_account_user_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending readiness actor unavailable'; END IF;
      SELECT * INTO queue FROM jrc_contact_center_queues WHERE id::text = rule ->> 'queue_id' AND account_id = NEW.account_id;
      IF NOT FOUND OR queue.status IS DISTINCT FROM 'active' THEN RAISE EXCEPTION 'Ending readiness source unavailable'; END IF;
      SELECT * INTO unit FROM jrc_contact_center_units WHERE id = queue.unit_id AND account_id = NEW.account_id;
      IF NOT FOUND OR unit.status IS DISTINCT FROM 'active' THEN RAISE EXCEPTION 'Ending readiness source unavailable'; END IF;
      SELECT * INTO scope FROM jrc_contact_center_ending_action_queue_scopes
        WHERE source_queue_id = queue.id AND account_id = NEW.account_id ORDER BY revision DESC LIMIT 1;
      IF NOT FOUND OR scope.scope_state IS DISTINCT FROM 'mapped' OR scope.unit_id IS DISTINCT FROM unit.id
        OR rule #>> '{scope,queue_scope_version_id}' IS DISTINCT FROM scope.id::text
        OR rule #>> '{scope,integrity_sha256}' IS DISTINCT FROM scope.integrity_sha256 THEN
        RAISE EXCEPTION 'Ending readiness source scope changed';
      END IF;
      NEW.actor_user_id = member.user_id;
      NEW.rule_sha256 = encode(sha256(convert_to(rule::text, 'UTF8')), 'hex');
      NEW.source_timezone = unit.timezone;
      -- Sequence high-water marks include allocated but uncommitted IDs. MAX also
      -- covers explicit imported IDs. Conservative cached IDs may be excluded;
      -- no previously observed call/leg may become eligible retrospectively.
      NEW.cutoff_call_id = greatest(coalesce(pg_sequence_last_value(pg_get_serial_sequence('jrc_contact_center_call_sessions', 'id')::regclass), 0),
        coalesce((SELECT max(id) FROM jrc_contact_center_call_sessions), 0));
      NEW.cutoff_leg_id = greatest(coalesce(pg_sequence_last_value(pg_get_serial_sequence('jrc_contact_center_call_legs', 'id')::regclass), 0),
        coalesce((SELECT max(id) FROM jrc_contact_center_call_legs), 0));
      NEW.created_at = timezone('UTC', clock_timestamp());
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_a75033b504b7

  execute <<~'JRC_SCHEMA_SQL_ab5a4a5e3624'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_readiness_matches(readiness_id bigint, origin_id bigint)
     RETURNS boolean
     LANGUAGE sql
     STABLE
    AS $function$
      SELECT EXISTS (
        SELECT 1 FROM jrc_contact_center_ending_action_readinesses ready
        JOIN jrc_contact_center_ending_action_origins origin ON origin.id = origin_id AND origin.account_id = ready.account_id
        JOIN jrc_contact_center_ending_action_versions activation ON activation.id = ready.version_id AND activation.account_id = ready.account_id
        JOIN jrc_contact_center_ending_action_versions pinned ON pinned.id = origin.version_id AND pinned.account_id = ready.account_id
        JOIN jrc_contact_center_units unit ON unit.id = origin.unit_id AND unit.account_id = ready.account_id
        CROSS JOIN LATERAL jsonb_array_elements(activation.private_definition -> 'entries') activated
        WHERE ready.id = readiness_id AND activated ->> 'code' = ready.rule_code
          AND unit.timezone = ready.source_timezone AND origin.call_session_id > ready.cutoff_call_id
          AND origin.call_leg_id > ready.cutoff_leg_id AND origin.created_at >= ready.created_at
          AND (origin.private_origin_evidence ->> 'captured_call_started_at')::timestamp >= ready.created_at
          AND activation.revision <= pinned.revision
          AND NOT EXISTS (
            SELECT 1 FROM jrc_contact_center_ending_action_versions intermediate
            WHERE intermediate.account_id = ready.account_id AND intermediate.revision BETWEEN activation.revision AND pinned.revision
              AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(intermediate.private_definition -> 'entries') entry
                WHERE entry ->> 'code' = ready.rule_code AND entry = activated)
          )
      );
    $function$
  JRC_SCHEMA_SQL_ab5a4a5e3624

  execute <<~'JRC_SCHEMA_SQL_73c0dfb5f798'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_scope_account_created()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      INSERT INTO jrc_contact_center_ending_scope_accounts(account_id) VALUES(NEW.id);
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_73c0dfb5f798

  execute <<~'JRC_SCHEMA_SQL_64eab52c0cd4'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_scope_account_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      RAISE EXCEPTION 'Ending scope account reference is immutable';
    END $function$
  JRC_SCHEMA_SQL_64eab52c0cd4

  execute <<~'JRC_SCHEMA_SQL_d9a6d55bca5b'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_scope_id(value jsonb)
     RETURNS bigint
     LANGUAGE plpgsql
     IMMUTABLE
    AS $function$
    DECLARE identifier text;
    BEGIN
      IF value IS NULL OR value = 'null'::jsonb THEN RETURN NULL; END IF;
      IF jsonb_typeof(value) NOT IN ('string', 'number') THEN RETURN NULL; END IF;
      identifier = value #>> '{}';
      IF identifier !~ '^[1-9][0-9]{0,18}$' THEN RETURN NULL; END IF;
      IF identifier::numeric > 9223372036854775807 THEN RETURN NULL; END IF;
      RETURN identifier::bigint;
    END $function$
  JRC_SCHEMA_SQL_d9a6d55bca5b

  execute <<~'JRC_SCHEMA_SQL_39d2cbb93f31'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_unit_scope_changed()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE queue_key bigint; unit_key bigint;
    BEGIN
      unit_key = CASE WHEN TG_OP = 'DELETE' THEN OLD.id ELSE NEW.id END;
      FOR queue_key IN SELECT id FROM jrc_contact_center_queues WHERE unit_id = unit_key ORDER BY id LOOP
        PERFORM cc_ending_action_capture_queue_scope(queue_key);
      END LOOP;
      IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_39d2cbb93f31

  execute <<~'JRC_SCHEMA_SQL_ff58f50d6df2'
    CREATE OR REPLACE FUNCTION public.cc_ending_action_version_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE source audits%ROWTYPE;
      previous jrc_contact_center_ending_action_versions%ROWTYPE;
      configured jsonb; previous_head jsonb; next_head jsonb; digest_value text;
      captured timestamp without time zone;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Ending action versions are immutable'; END IF;
      SELECT settings #> '{jrc_contact_center_acw,voice_ending_automations}' INTO configured
        FROM accounts WHERE id = NEW.account_id FOR UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending action account unavailable'; END IF;
      SELECT * INTO previous FROM jrc_contact_center_ending_action_versions
        WHERE account_id = NEW.account_id ORDER BY revision DESC LIMIT 1;
      IF NEW.revision IS DISTINCT FROM COALESCE(previous.revision, 0) + 1
        OR jsonb_typeof(NEW.private_definition) IS DISTINCT FROM 'object'
        OR NEW.private_definition -> 'version' IS DISTINCT FROM to_jsonb(NEW.revision)
        OR jsonb_typeof(NEW.private_definition -> 'entries') IS DISTINCT FROM 'array'
        OR NEW.head_nonce IS NULL
        OR NEW.head_nonce::text !~ '^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$' THEN
        RAISE EXCEPTION 'Ending action definition sequence conflict';
      END IF;
      IF jsonb_array_length(NEW.private_definition -> 'entries') > 100
        OR octet_length(NEW.private_definition::text) > 524288 THEN
        RAISE EXCEPTION 'Ending action definition bounds unavailable';
      END IF;
      IF EXISTS (SELECT 1 FROM jrc_contact_center_ending_action_versions
        WHERE account_id = NEW.account_id AND head_nonce = NEW.head_nonce) THEN
        RAISE EXCEPTION 'Ending action definition head already used';
      END IF;
      digest_value = cc_ending_action_definition_digest(NEW.private_definition);
      next_head = jsonb_build_object('version', NEW.revision, 'nonce', NEW.head_nonce);
      IF configured IS DISTINCT FROM next_head THEN RAISE EXCEPTION 'Ending action private definition head mismatch'; END IF;
      IF previous.id IS NOT NULL THEN
        previous_head = jsonb_build_object('version', previous.revision, 'nonce', previous.head_nonce);
      END IF;
      SELECT * INTO source FROM audits WHERE id = NEW.source_audit_id;
      IF NOT FOUND OR source.auditable_type IS DISTINCT FROM 'Account' OR source.auditable_id IS DISTINCT FROM NEW.account_id
        OR source.associated_type IS DISTINCT FROM 'Account' OR source.associated_id IS DISTINCT FROM NEW.account_id
        OR source.action IS DISTINCT FROM 'update' OR source.comment IS DISTINCT FROM 'jrc_contact_center_acw_policy_v1'
        OR source.user_type IS DISTINCT FROM 'User' OR source.user_id IS NULL
        OR source.audited_changes #> '{cc_scope,before,account_id}' IS DISTINCT FROM to_jsonb(NEW.account_id::text)
        OR source.audited_changes #> '{cc_scope,after,account_id}' IS DISTINCT FROM to_jsonb(NEW.account_id::text)
        OR source.audited_changes #> '{attributes,0,voice_ending_automations}' IS DISTINCT FROM previous_head
        OR source.audited_changes #> '{attributes,1,voice_ending_automations}' IS DISTINCT FROM next_head THEN
        RAISE EXCEPTION 'Ending action audit provenance unavailable';
      END IF;
      IF NOT EXISTS (SELECT 1 FROM account_users members JOIN users actors ON actors.id = members.user_id
        WHERE members.account_id = NEW.account_id AND members.user_id = source.user_id AND actors.id = source.user_id) THEN
        RAISE EXCEPTION 'Ending action configuration actor unavailable';
      END IF;
      -- No existing automation is being backfilled. Effective time is the real server capture, never a client/audit-supplied date.
      captured = timezone('UTC', clock_timestamp());
      IF previous.id IS NOT NULL AND captured <= previous.created_at THEN
        RAISE EXCEPTION 'Ending action version clock order unavailable';
      END IF;
      NEW.actor_user_id = source.user_id;
      NEW.actor_user_type = source.user_type;
      NEW.definition_sha256 = digest_value;
      NEW.created_at = captured;
      NEW.integrity_sha256 = encode(sha256(convert_to(jsonb_build_object('account_id', NEW.account_id, 'revision', NEW.revision,
        'source_audit_id', NEW.source_audit_id, 'actor_user_id', NEW.actor_user_id, 'head_nonce', NEW.head_nonce,
        'definition_sha256', NEW.definition_sha256,
        'created_at', NEW.created_at)::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_ff58f50d6df2

  execute <<~'JRC_SCHEMA_SQL_67db932cc69e'
    CREATE OR REPLACE FUNCTION public.cc_ending_attempt_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE origin jrc_contact_center_ending_action_origins%ROWTYPE;
      ready jrc_contact_center_ending_action_readinesses%ROWTYPE;
      version jrc_contact_center_ending_action_versions%ROWTYPE;
      rule jsonb;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Ending attempts are immutable'; END IF;
      IF NEW.version_id IS NOT NULL OR NEW.actor_account_user_id IS NOT NULL OR NEW.actor_user_id IS NOT NULL
        OR NEW.created_at IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL THEN
        RAISE EXCEPTION 'Ending attempt identity is server generated';
      END IF;
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR NO KEY UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending attempt account unavailable'; END IF;
      SELECT * INTO origin FROM jrc_contact_center_ending_action_origins WHERE id = NEW.origin_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending attempt original unavailable'; END IF;
      SELECT * INTO ready FROM jrc_contact_center_ending_action_readinesses WHERE id = NEW.readiness_id AND account_id = NEW.account_id;
      IF NOT FOUND OR ready.rule_code IS DISTINCT FROM NEW.rule_code OR NOT cc_ending_action_readiness_matches(ready.id, origin.id) THEN
        RAISE EXCEPTION 'Ending attempt prospective readiness unavailable';
      END IF;
      SELECT * INTO version FROM jrc_contact_center_ending_action_versions WHERE id = origin.version_id AND account_id = origin.account_id;
      SELECT entry INTO rule FROM jsonb_array_elements(version.private_definition -> 'entries') entry WHERE entry ->> 'code' = NEW.rule_code;
      IF rule IS NULL OR rule -> 'active' IS DISTINCT FROM 'true'::jsonb OR rule ->> 'execution_mode' IS DISTINCT FROM 'automatic' THEN
        RAISE EXCEPTION 'Explicit automatic ending rule required';
      END IF;
      IF NEW.destination_kind IS DISTINCT FROM 'project_task' OR NOT EXISTS (
        SELECT 1 FROM jsonb_array_elements(rule -> 'actions') entry WHERE entry ->> 'kind' = NEW.destination_kind
      ) THEN RAISE EXCEPTION 'Ending attempt destination unavailable'; END IF;
      IF EXISTS (SELECT 1 FROM jrc_contact_center_ending_action_versions later WHERE later.account_id = origin.account_id
        AND later.revision > version.revision AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(later.private_definition -> 'entries') entry
          WHERE entry ->> 'code' = NEW.rule_code AND entry -> 'active' = 'true'::jsonb)) THEN
        RAISE EXCEPTION 'Ending attempt permanently blocked by deactivation';
      END IF;
      NEW.version_id = origin.version_id;
      NEW.actor_account_user_id = origin.actor_account_user_id;
      NEW.actor_user_id = origin.actor_user_id;
      NEW.created_at = timezone('UTC', clock_timestamp());
      NEW.integrity_sha256 = encode(sha256(convert_to((to_jsonb(NEW) - 'integrity_sha256')::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_67db932cc69e

  execute <<~'JRC_SCHEMA_SQL_8fbad608546e'
    CREATE OR REPLACE FUNCTION public.cc_ending_attempt_outcome_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE attempt jrc_contact_center_ending_action_attempts%ROWTYPE;
      execution jrc_contact_center_ending_action_executions%ROWTYPE;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Ending attempt outcomes are immutable'; END IF;
      IF NEW.created_at IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL THEN
        RAISE EXCEPTION 'Ending attempt outcome time and digest are server generated';
      END IF;
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR NO KEY UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending attempt outcome account unavailable'; END IF;
      SELECT * INTO attempt FROM jrc_contact_center_ending_action_attempts WHERE id = NEW.attempt_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending attempt outcome original unavailable'; END IF;
      IF NEW.outcome = 'succeeded' THEN
        SELECT * INTO execution FROM jrc_contact_center_ending_action_executions WHERE id = NEW.execution_id AND account_id = NEW.account_id;
        IF NOT FOUND OR execution.origin_id IS DISTINCT FROM attempt.origin_id OR execution.rule_code IS DISTINCT FROM attempt.rule_code
          OR execution.readiness_id IS DISTINCT FROM attempt.readiness_id OR execution.destination_kind IS DISTINCT FROM attempt.destination_kind THEN
          RAISE EXCEPTION 'Ending attempt success identity mismatch';
        END IF;
      END IF;
      NEW.created_at = timezone('UTC', clock_timestamp());
      NEW.integrity_sha256 = encode(sha256(convert_to((to_jsonb(NEW) - 'integrity_sha256')::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_8fbad608546e

  execute <<~'JRC_SCHEMA_SQL_9b387911c9c0'
    CREATE OR REPLACE FUNCTION public.cc_ending_confirmation_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE qualification jrc_contact_center_qualifications%ROWTYPE;
      membership account_users%ROWTYPE;
      source_event jrc_contact_center_agent_state_events%ROWTYPE;
      catalogue jrc_contact_center_ending_reason_versions%ROWTYPE;
      capture jsonb;
      label text;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN
        RETURN OLD;
      END IF;
      IF TG_OP = 'UPDATE' AND NEW.qualification_id IS NULL AND OLD.qualification_id IS NOT NULL
        AND NOT EXISTS (SELECT 1 FROM jrc_contact_center_qualifications WHERE id = OLD.qualification_id)
        AND (to_jsonb(NEW) - 'qualification_id') = (to_jsonb(OLD) - 'qualification_id') THEN
        RETURN NEW;
      END IF;
      IF TG_OP <> 'INSERT' THEN
        RAISE EXCEPTION 'Ending reason confirmation is immutable';
      END IF;
      IF NEW.actor_account_user_id IS NOT NULL OR NEW.actor_user_id IS NOT NULL OR NEW.catalogue_id IS NOT NULL
        OR NEW.reason_label IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL OR NEW.payload <> '{}'::jsonb THEN
        RAISE EXCEPTION 'Ending reason confirmation provenance is server generated';
      END IF;
      SELECT * INTO qualification FROM jrc_contact_center_qualifications
        WHERE id = NEW.qualification_id AND account_id = NEW.account_id FOR UPDATE;
      IF NOT FOUND OR qualification.completed_at IS NOT NULL OR qualification.started_at IS NULL
        OR qualification.channel <> 'voice' OR qualification.reason_code IS DISTINCT FROM NEW.reason_code
        OR (NEW.source_qualification_id IS NOT NULL AND NEW.source_qualification_id <> qualification.id) THEN
        RAISE EXCEPTION 'Ending reason pending qualification unavailable';
      END IF;
      SELECT * INTO membership FROM account_users
        WHERE id = qualification.account_user_id AND account_id = NEW.account_id FOR KEY SHARE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending reason original actor unavailable'; END IF;
      SELECT * INTO source_event FROM jrc_contact_center_agent_state_events
        WHERE account_id = NEW.account_id AND account_user_id = membership.id AND source = 'jrc_conversas'
          AND state = 'acw' AND external_event_id = 'qualification:' || qualification.id::text || ':pending';
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending reason native origin unavailable'; END IF;
      capture = source_event.metadata -> 'ending_reason_snapshot_v1';
      IF capture IS NULL OR capture ->> 'qualification_id' IS DISTINCT FROM qualification.id::text
        OR capture ->> 'account_id' IS DISTINCT FROM NEW.account_id::text
        OR capture ->> 'account_user_id' IS DISTINCT FROM membership.id::text
        OR capture ->> 'call_session_id' IS DISTINCT FROM qualification.call_session_id::text THEN
        RAISE EXCEPTION 'Ending reason native origin mismatch';
      END IF;
      SELECT * INTO catalogue FROM jrc_contact_center_ending_reason_versions
        WHERE id::text = capture ->> 'catalogue_id' AND account_id = NEW.account_id
          AND integrity_sha256 = capture ->> 'integrity_sha256';
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending reason frozen catalogue unavailable'; END IF;
      IF NOT EXISTS (
        SELECT 1 FROM jrc_contact_center_call_sessions session JOIN jrc_contact_center_call_legs leg
          ON leg.call_session_id = session.id AND leg.account_id = session.account_id
        WHERE session.id = qualification.call_session_id AND session.account_id = NEW.account_id
          AND session.ending_reason_version_id = catalogue.id AND leg.id::text = capture ->> 'call_leg_id'
          AND leg.account_user_id = membership.id AND leg.answered_at IS NOT NULL
          AND (session.status IN ('ended', 'failed') OR leg.status IN ('ended', 'failed', 'transferred'))
      ) THEN RAISE EXCEPTION 'Ending reason attended call has not ended'; END IF;
      SELECT entry ->> 'name' INTO label FROM jsonb_array_elements(catalogue.definition -> 'entries') entry
        WHERE entry ->> 'code' = NEW.reason_code AND entry -> 'active' = 'true'::jsonb;
      IF label IS NULL THEN RAISE EXCEPTION 'Registered ending reason required'; END IF;
      NEW.source_qualification_id = qualification.id;
      NEW.actor_account_user_id = membership.id;
      NEW.actor_user_id = membership.user_id;
      NEW.catalogue_id = catalogue.id;
      NEW.reason_label = label;
      NEW.created_at = timezone('UTC', statement_timestamp());
      NEW.payload = jsonb_build_object('version', 1, 'origin', capture, 'source_event_id', source_event.id,
        'actor_user_id', membership.user_id, 'reason_code', NEW.reason_code, 'reason_label', label,
        'catalogue_revision', catalogue.revision, 'confirms_classification_only', true);
      NEW.integrity_sha256 = encode(sha256(convert_to(jsonb_build_object('account_id', NEW.account_id,
        'source_qualification_id', NEW.source_qualification_id, 'request_key', NEW.request_key,
        'input_digest', NEW.input_digest, 'payload', NEW.payload, 'created_at', NEW.created_at)::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_9b387911c9c0

  execute <<~'JRC_SCHEMA_SQL_efe4b2d14538'
    CREATE OR REPLACE FUNCTION public.cc_ending_confirmation_qualification_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF NEW.reason_code IS DISTINCT FROM OLD.reason_code AND EXISTS (
        SELECT 1 FROM jrc_contact_center_ending_reason_confirmations
          WHERE account_id = OLD.account_id AND source_qualification_id = OLD.id
      ) THEN RAISE EXCEPTION 'Confirmed ending reason cannot be changed'; END IF;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_efe4b2d14538

  execute <<~'JRC_SCHEMA_SQL_2ebe5b4b198a'
    CREATE OR REPLACE FUNCTION public.cc_ending_destination_attempt_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE metadata jsonb;
      consent jrc_contact_center_ending_destination_consents%ROWTYPE;
      previous jrc_contact_center_ending_destination_attempts%ROWTYPE;
      previous_result jrc_contact_center_ending_destination_outcomes%ROWTYPE;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Typed ending destination attempts are immutable'; END IF;
      IF NEW.version_id IS NOT NULL OR NEW.actor_account_user_id IS NOT NULL OR NEW.actor_user_id IS NOT NULL
        OR NEW.operation IS NOT NULL OR NEW.rule_sha256 IS NOT NULL OR NEW.effect_key IS NOT NULL
        OR NEW.trigger_kind IS NOT NULL OR NEW.trigger_id IS NOT NULL OR NEW.triggered_at IS NOT NULL
        OR NEW.created_at IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL THEN
        RAISE EXCEPTION 'Typed ending destination attempt evidence is server generated';
      END IF;
      metadata = cc_ending_destination_context(NEW.account_id, NEW.origin_id, NEW.readiness_id, NEW.rule_code, NEW.destination_kind);
      IF EXISTS (SELECT 1 FROM jrc_contact_center_ending_destination_executions execution
        WHERE execution.account_id = NEW.account_id AND execution.origin_id = NEW.origin_id
          AND execution.rule_code = NEW.rule_code AND execution.destination_kind = NEW.destination_kind) THEN
        RAISE EXCEPTION 'Typed ending destination already succeeded';
      END IF;
      IF metadata ->> 'execution_mode' = 'agent_confirmation' THEN
        SELECT * INTO consent FROM jrc_contact_center_ending_destination_consents
          WHERE id = NEW.consent_id AND account_id = NEW.account_id;
        IF NOT FOUND OR consent.origin_id IS DISTINCT FROM NEW.origin_id OR consent.readiness_id IS DISTINCT FROM NEW.readiness_id
          OR consent.rule_code IS DISTINCT FROM NEW.rule_code OR consent.destination_kind IS DISTINCT FROM NEW.destination_kind
          OR consent.operation IS DISTINCT FROM metadata ->> 'operation'
          OR consent.request_key IS DISTINCT FROM NEW.request_key
          OR consent.actor_account_user_id IS DISTINCT FROM (metadata ->> 'actor_account_user_id')::bigint
          OR consent.actor_user_id IS DISTINCT FROM (metadata ->> 'actor_user_id')::bigint
          OR consent.version_id IS DISTINCT FROM (metadata ->> 'version_id')::bigint
          OR consent.rule_sha256 IS DISTINCT FROM metadata ->> 'rule_sha256'
          OR consent.trigger_kind IS DISTINCT FROM metadata ->> 'trigger_kind'
          OR consent.trigger_id IS DISTINCT FROM (metadata ->> 'trigger_id')::bigint
          OR consent.triggered_at IS DISTINCT FROM (metadata ->> 'triggered_at')::timestamp THEN
          RAISE EXCEPTION 'Exact typed ending action consent required';
        END IF;
      ELSIF NEW.consent_id IS NOT NULL THEN
        RAISE EXCEPTION 'Automatic ending mode cannot reuse manual action consent';
      END IF;
      SELECT * INTO previous FROM jrc_contact_center_ending_destination_attempts
        WHERE account_id = NEW.account_id AND origin_id = NEW.origin_id
          AND rule_code = NEW.rule_code AND destination_kind = NEW.destination_kind ORDER BY id DESC LIMIT 1;
      IF previous.id IS NULL THEN
        IF NEW.retry_of_id IS NOT NULL OR NEW.retry_requested_by_account_user_id IS NOT NULL THEN
          RAISE EXCEPTION 'Typed ending first attempt cannot invent retry ancestry';
        END IF;
        NEW.effect_key = NEW.request_key;
      ELSE
        SELECT * INTO previous_result FROM jrc_contact_center_ending_destination_outcomes
          WHERE account_id = NEW.account_id AND attempt_id = previous.id;
        IF NOT FOUND OR previous_result.outcome NOT IN ('failed', 'blocked')
          OR NEW.retry_of_id IS DISTINCT FROM previous.id OR previous.readiness_id IS DISTINCT FROM NEW.readiness_id
          OR NEW.retry_requested_by_account_user_id IS DISTINCT FROM (metadata ->> 'actor_account_user_id')::bigint
          OR previous.operation IS DISTINCT FROM metadata ->> 'operation' THEN
          RAISE EXCEPTION 'Typed ending retry requires exact unsuccessful predecessor and original-agent review';
        END IF;
        NEW.effect_key = previous.effect_key;
      END IF;
      NEW = jsonb_populate_record(NEW, metadata);
      NEW.created_at = timezone('UTC', clock_timestamp());
      IF NEW.created_at < NEW.triggered_at OR (consent.id IS NOT NULL AND NEW.created_at < consent.created_at) THEN
        RAISE EXCEPTION 'Typed ending attempt clock order unavailable';
      END IF;
      NEW.integrity_sha256 = encode(sha256(convert_to((to_jsonb(NEW) - 'integrity_sha256')::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_2ebe5b4b198a

  execute <<~'JRC_SCHEMA_SQL_8925073a5d75'
    CREATE OR REPLACE FUNCTION public.cc_ending_destination_consent_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE metadata jsonb;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Typed ending action consent is immutable'; END IF;
      IF NEW.version_id IS NOT NULL OR NEW.actor_user_id IS NOT NULL OR NEW.operation IS NOT NULL
        OR NEW.rule_sha256 IS NOT NULL OR NEW.trigger_kind IS NOT NULL OR NEW.trigger_id IS NOT NULL
        OR NEW.triggered_at IS NOT NULL OR NEW.created_at IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL THEN
        RAISE EXCEPTION 'Typed ending action consent evidence is server generated';
      END IF;
      metadata = cc_ending_destination_context(NEW.account_id, NEW.origin_id, NEW.readiness_id, NEW.rule_code, NEW.destination_kind);
      IF metadata ->> 'execution_mode' IS DISTINCT FROM 'agent_confirmation'
        OR NEW.actor_account_user_id IS DISTINCT FROM (metadata ->> 'actor_account_user_id')::bigint THEN
        RAISE EXCEPTION 'Typed ending explicit original-agent action consent required';
      END IF;
      IF EXISTS (SELECT 1 FROM jrc_contact_center_ending_destination_executions execution
        WHERE execution.account_id = NEW.account_id AND execution.origin_id = NEW.origin_id
          AND execution.rule_code = NEW.rule_code AND execution.destination_kind = NEW.destination_kind) THEN
        RAISE EXCEPTION 'Typed ending action already succeeded';
      END IF;
      -- Only server-derived metadata replaces generated fields. This record does
      -- not complete ACW, confirm a classification or authorize any native target.
      NEW = jsonb_populate_record(NEW, metadata);
      NEW.created_at = timezone('UTC', clock_timestamp());
      IF NEW.created_at < NEW.triggered_at THEN RAISE EXCEPTION 'Typed ending consent clock order unavailable'; END IF;
      NEW.integrity_sha256 = encode(sha256(convert_to((to_jsonb(NEW) - 'integrity_sha256')::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_8925073a5d75

  execute <<~'JRC_SCHEMA_SQL_543e334f56a4'
    CREATE OR REPLACE FUNCTION public.cc_ending_destination_context(source_account_id bigint, source_origin_id bigint, source_readiness_id bigint, source_rule_code text, source_destination_kind text)
     RETURNS jsonb
     LANGUAGE plpgsql
    AS $function$
    DECLARE origin jrc_contact_center_ending_action_origins%ROWTYPE;
      ready jrc_contact_center_ending_action_readinesses%ROWTYPE;
      version jrc_contact_center_ending_action_versions%ROWTYPE;
      confirmation jrc_contact_center_ending_reason_confirmations%ROWTYPE;
      completion jrc_contact_center_ending_action_completions%ROWTYPE;
      rule jsonb; action jsonb; count_matches integer;
      operation_name text; trigger_kind text; trigger_id bigint;
      triggered_at timestamp without time zone;
    BEGIN
      IF source_rule_code IS NULL OR length(source_rule_code) NOT BETWEEN 1 AND 100
        OR source_destination_kind IS NULL
        OR source_destination_kind NOT IN ('project_task', 'crm', 'service_desk', 'nico') THEN
        RAISE EXCEPTION 'Typed ending destination identity unavailable';
      END IF;
      -- Same native account mutex as the existing worker. This never grants access.
      PERFORM 1 FROM accounts WHERE id = source_account_id FOR NO KEY UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending destination account unavailable'; END IF;
      SELECT * INTO origin FROM jrc_contact_center_ending_action_origins
        WHERE id = source_origin_id AND account_id = source_account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending destination original unavailable'; END IF;
      SELECT * INTO ready FROM jrc_contact_center_ending_action_readinesses
        WHERE id = source_readiness_id AND account_id = source_account_id;
      IF NOT FOUND OR ready.rule_code IS DISTINCT FROM source_rule_code
        OR NOT cc_ending_action_readiness_matches(ready.id, origin.id) THEN
        RAISE EXCEPTION 'Typed ending destination prospective readiness unavailable';
      END IF;
      SELECT * INTO version FROM jrc_contact_center_ending_action_versions
        WHERE id = origin.version_id AND account_id = origin.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending destination version unavailable'; END IF;
      SELECT count(*) INTO count_matches FROM jsonb_array_elements(version.private_definition -> 'entries') entry
        WHERE entry ->> 'code' = source_rule_code;
      IF count_matches <> 1 THEN RAISE EXCEPTION 'Typed ending destination rule ambiguous or unavailable'; END IF;
      SELECT entry INTO rule FROM jsonb_array_elements(version.private_definition -> 'entries') entry
        WHERE entry ->> 'code' = source_rule_code;
      IF (rule -> 'destination_schema_version' IS DISTINCT FROM '2'::jsonb
          AND rule -> 'destination_schema_version' IS DISTINCT FROM '3'::jsonb)
        OR (source_destination_kind = 'nico' AND rule -> 'destination_schema_version' IS DISTINCT FROM '3'::jsonb)
        OR rule -> 'active' IS DISTINCT FROM 'true'::jsonb
        OR rule ->> 'execution_mode' IS NULL
        OR rule ->> 'execution_mode' NOT IN ('automatic', 'agent_confirmation') THEN
        RAISE EXCEPTION 'Explicit new typed ending rule required';
      END IF;
      -- An intervening deactivation blocks old pending work permanently, even
      -- after reactivation. The original immutable version remains the parameters.
      IF EXISTS (SELECT 1 FROM jrc_contact_center_ending_action_versions later
        WHERE later.account_id = origin.account_id AND later.revision > version.revision
          AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(later.private_definition -> 'entries') entry
            WHERE entry ->> 'code' = source_rule_code AND entry -> 'active' = 'true'::jsonb)) THEN
        RAISE EXCEPTION 'Typed ending destination permanently blocked by deactivation';
      END IF;
      SELECT count(*) INTO count_matches FROM jsonb_array_elements(rule -> 'actions') entry
        WHERE entry ->> 'kind' = source_destination_kind;
      IF count_matches <> 1 THEN RAISE EXCEPTION 'Typed ending destination ambiguous or unavailable'; END IF;
      SELECT entry INTO action FROM jsonb_array_elements(rule -> 'actions') entry
        WHERE entry ->> 'kind' = source_destination_kind;
      IF jsonb_typeof(action -> 'parameters') IS DISTINCT FROM 'object' THEN
        RAISE EXCEPTION 'Typed ending destination parameters unavailable';
      END IF;
      operation_name = action #>> '{parameters,operation}';
      IF NOT ((action -> 'parameters') ? 'operation') THEN
        operation_name = CASE source_destination_kind
          WHEN 'project_task' THEN 'create_task'
          WHEN 'crm' THEN 'create_lead'
          WHEN 'service_desk' THEN 'create_ticket'
          WHEN 'nico' THEN 'analyze_recording'
        END;
      END IF;
      IF operation_name IS NULL OR NOT (
        (source_destination_kind = 'project_task' AND operation_name = 'create_task')
        OR (source_destination_kind = 'crm' AND operation_name IN ('create_lead', 'create_activity'))
        OR (source_destination_kind = 'service_desk' AND operation_name IN ('create_ticket', 'update_ticket'))
        OR (source_destination_kind = 'nico' AND operation_name = 'analyze_recording' AND action -> 'parameters' = '{}'::jsonb)
      ) THEN RAISE EXCEPTION 'Typed ending destination operation unavailable'; END IF;
    
      IF rule ->> 'timing' = 'call_end' THEN
        SELECT * INTO confirmation FROM jrc_contact_center_ending_reason_confirmations
          WHERE account_id = origin.account_id AND source_qualification_id = origin.source_qualification_id
            AND actor_account_user_id = origin.actor_account_user_id AND actor_user_id = origin.actor_user_id
            AND catalogue_id = origin.ending_reason_catalog_id AND reason_code = rule ->> 'reason_code';
        IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending classification must be explicitly confirmed'; END IF;
        trigger_kind = 'ending_reason_confirmation';
        trigger_id = confirmation.id;
        triggered_at = greatest(origin.created_at, confirmation.created_at);
      ELSIF rule ->> 'timing' = 'acw_completed' THEN
        SELECT * INTO completion FROM jrc_contact_center_ending_action_completions
          WHERE account_id = origin.account_id AND origin_id = origin.id AND reason_code = rule ->> 'reason_code';
        IF NOT FOUND OR NOT cc_ending_action_completion_matches(origin.id, origin.source_qualification_id) THEN
          RAISE EXCEPTION 'Typed ending actual native ACW completion required';
        END IF;
        IF jsonb_array_length(rule #> '{conditions,outcome_codes}') > 0
          AND NOT ((rule #> '{conditions,outcome_codes}') ? completion.outcome_code) THEN
          RAISE EXCEPTION 'Typed ending completion condition mismatch';
        END IF;
        trigger_kind = 'ending_action_completion';
        trigger_id = completion.id;
        triggered_at = completion.completed_at;
      ELSE RAISE EXCEPTION 'Typed ending native trigger unavailable';
      END IF;
      RETURN jsonb_build_object(
        'account_id', origin.account_id, 'origin_id', origin.id, 'version_id', origin.version_id,
        'readiness_id', ready.id, 'rule_code', source_rule_code, 'rule_sha256', ready.rule_sha256,
        'actor_account_user_id', origin.actor_account_user_id, 'actor_user_id', origin.actor_user_id,
        'destination_kind', source_destination_kind, 'operation', operation_name,
        'execution_mode', rule ->> 'execution_mode', 'trigger_kind', trigger_kind,
        'trigger_id', trigger_id, 'triggered_at', triggered_at, 'source_timezone', ready.source_timezone
      );
    END $function$
  JRC_SCHEMA_SQL_543e334f56a4

  execute <<~'JRC_SCHEMA_SQL_c531badaa4a6'
    CREATE OR REPLACE FUNCTION public.cc_ending_destination_execution_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE attempt jrc_contact_center_ending_destination_attempts%ROWTYPE;
      origin jrc_contact_center_ending_action_origins%ROWTYPE;
      saved_contact contacts%ROWTYPE;
      activity jrc_crm_activities%ROWTYPE;
      ticket jrc_service_desk_tickets%ROWTYPE;
      metadata jsonb; action jsonb;
      mapped_unit_id bigint; expected_version bigint;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Typed ending native successes are immutable'; END IF;
      IF NEW.origin_id IS NOT NULL OR NEW.readiness_id IS NOT NULL OR NEW.version_id IS NOT NULL
        OR NEW.actor_account_user_id IS NOT NULL OR NEW.actor_user_id IS NOT NULL OR NEW.rule_code IS NOT NULL
        OR NEW.destination_kind IS NOT NULL OR NEW.operation IS NOT NULL OR NEW.rule_sha256 IS NOT NULL
        OR NEW.request_key IS NOT NULL OR NEW.effect_key IS NOT NULL OR NEW.target_type IS NOT NULL
        OR NEW.native_audit_id IS NOT NULL OR NEW.native_version IS NOT NULL
        OR NEW.trigger_kind IS NOT NULL OR NEW.trigger_id IS NOT NULL OR NEW.triggered_at IS NOT NULL
        OR NEW.created_at IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL THEN
        RAISE EXCEPTION 'Typed ending native success evidence is server generated';
      END IF;
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR NO KEY UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native success account unavailable'; END IF;
      SELECT * INTO attempt FROM jrc_contact_center_ending_destination_attempts
        WHERE id = NEW.attempt_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native success attempt unavailable'; END IF;
      IF EXISTS (SELECT 1 FROM jrc_contact_center_ending_destination_outcomes
        WHERE account_id = NEW.account_id AND attempt_id = attempt.id) THEN
        RAISE EXCEPTION 'A terminal typed ending attempt cannot acquire another effect';
      END IF;
      metadata = cc_ending_destination_context(attempt.account_id, attempt.origin_id, attempt.readiness_id,
                                              attempt.rule_code, attempt.destination_kind);
      IF attempt.version_id IS DISTINCT FROM (metadata ->> 'version_id')::bigint
        OR attempt.actor_account_user_id IS DISTINCT FROM (metadata ->> 'actor_account_user_id')::bigint
        OR attempt.actor_user_id IS DISTINCT FROM (metadata ->> 'actor_user_id')::bigint
        OR attempt.operation IS DISTINCT FROM metadata ->> 'operation'
        OR attempt.rule_sha256 IS DISTINCT FROM metadata ->> 'rule_sha256'
        OR attempt.trigger_kind IS DISTINCT FROM metadata ->> 'trigger_kind'
        OR attempt.trigger_id IS DISTINCT FROM (metadata ->> 'trigger_id')::bigint
        OR attempt.triggered_at IS DISTINCT FROM (metadata ->> 'triggered_at')::timestamp THEN
        RAISE EXCEPTION 'Typed ending original attempt identity mismatch';
      END IF;
      NEW = jsonb_populate_record(NEW, metadata);
      NEW.request_key = attempt.request_key;
      NEW.effect_key = attempt.effect_key;
      SELECT * INTO origin FROM jrc_contact_center_ending_action_origins
        WHERE id = attempt.origin_id AND account_id = attempt.account_id;
      SELECT entry INTO action FROM jrc_contact_center_ending_action_versions version
        CROSS JOIN LATERAL jsonb_array_elements(version.private_definition -> 'entries') rule
        CROSS JOIN LATERAL jsonb_array_elements(rule -> 'actions') entry
        WHERE version.id = origin.version_id AND version.account_id = origin.account_id
          AND rule ->> 'code' = attempt.rule_code AND entry ->> 'kind' = attempt.destination_kind;
    
      IF NEW.operation = 'create_task' THEN
        PERFORM 1 FROM jrc_projects_tasks WHERE id = NEW.target_id AND account_id = NEW.account_id
          AND project_id::text = action #>> '{parameters,project_id}' AND created_by_id = NEW.actor_user_id
          AND created_at >= attempt.created_at;
        IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native Project task identity mismatch'; END IF;
        SELECT audit.id INTO NEW.native_audit_id FROM jrc_projects_audit_events audit
          WHERE audit.account_id = NEW.account_id AND audit.actor_id = NEW.actor_user_id AND audit.action = 'projects.task.created'
            AND audit.auditable_type = 'JrcProjects::Task' AND audit.auditable_id = NEW.target_id
            AND audit.correlation_id = attempt.effect_key::text AND audit.created_at >= attempt.created_at
          ORDER BY audit.id DESC LIMIT 1;
        IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native Project task audit required'; END IF;
        NEW.target_type = 'JrcProjects::Task';
      ELSIF NEW.operation = 'analyze_recording' THEN
        PERFORM 1 FROM jrc_contact_center_ending_nico_receipts receipt
          JOIN jrc_contact_center_ending_nico_invocations invocation
            ON invocation.id = receipt.invocation_id AND invocation.account_id = receipt.account_id
          WHERE receipt.id = NEW.target_id AND receipt.account_id = NEW.account_id
            AND invocation.attempt_id = attempt.id AND receipt.created_at >= invocation.created_at;
        IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending scoped Nico persistence receipt required'; END IF;
        NEW.target_type = 'JrcContactCenter::EndingNicoReceipt';
      ELSE
        SELECT * INTO saved_contact FROM contacts WHERE account_id = NEW.account_id
          AND id::text = origin.private_origin_evidence ->> 'contact_id';
        IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending explicit original customer required'; END IF;
        IF NEW.operation = 'create_lead' THEN
          -- Native ContactLeadService may legitimately return an already visible
          -- Lead. This receipt does not claim that an existing Lead was recreated.
          PERFORM 1 FROM jrc_crm_leads WHERE id = NEW.target_id AND account_id = NEW.account_id AND contact_id = saved_contact.id;
          IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native CRM Lead identity mismatch'; END IF;
          NEW.target_type = 'JrcCrm::Lead';
        ELSIF NEW.operation = 'create_activity' THEN
          SELECT * INTO activity FROM jrc_crm_activities WHERE id = NEW.target_id AND account_id = NEW.account_id
            AND contact_id = saved_contact.id AND user_id = NEW.actor_user_id AND status = 'completed'
            AND completed_at = NEW.triggered_at AND due_at = NEW.triggered_at AND created_at >= attempt.created_at;
          IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native CRM activity identity mismatch'; END IF;
          SELECT id INTO NEW.native_audit_id FROM jrc_crm_audit_events WHERE account_id = NEW.account_id
            AND resource_type = 'JrcCrm::Activity' AND resource_id = activity.id AND event_type = 'activity_created'
            AND actor_type = 'User' AND actor_id = NEW.actor_user_id AND created_at >= attempt.created_at ORDER BY id DESC LIMIT 1;
          IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native CRM activity audit required'; END IF;
          NEW.target_type = 'JrcCrm::Activity';
        ELSIF NEW.operation IN ('create_ticket', 'update_ticket') THEN
          SELECT * INTO ticket FROM jrc_service_desk_tickets WHERE id = NEW.target_id AND account_id = NEW.account_id
            AND requester_id = saved_contact.id AND company_id IS NOT DISTINCT FROM saved_contact.company_id;
          IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native Service Desk customer mismatch'; END IF;
          SELECT (settings ->> 'service_desk_unit_id')::bigint INTO mapped_unit_id FROM jrc_crm_business_units
            WHERE id = origin.business_unit_id AND account_id = origin.account_id AND company_id = origin.issuer_company_id AND active;
          IF NOT FOUND OR mapped_unit_id IS DISTINCT FROM ticket.unit_id THEN
            RAISE EXCEPTION 'Typed ending native Service Desk source mapping unavailable';
          END IF;
          IF NEW.operation = 'create_ticket' THEN
            IF ticket.unit_id::text IS DISTINCT FROM action #>> '{parameters,unit_id}'
              OR ticket.idempotency_key IS DISTINCT FROM attempt.effect_key::text OR ticket.created_at < attempt.created_at THEN
              RAISE EXCEPTION 'Typed ending native Service Desk creation identity mismatch';
            END IF;
            SELECT event.id INTO NEW.native_audit_id FROM jrc_service_desk_ticket_events event
              JOIN jrc_service_desk_unit_memberships member ON member.id = event.actor_membership_id
                AND member.account_id = event.account_id AND member.unit_id = event.unit_id
              WHERE event.account_id = NEW.account_id AND event.ticket_id = ticket.id AND event.unit_id = ticket.unit_id
                AND event.event_type = 'ticket_created' AND event.created_at >= attempt.created_at
                AND member.account_user_id = NEW.actor_account_user_id AND member.active AND NOT member.administrative_actor
                AND ticket.created_by_membership_id = member.id ORDER BY event.id DESC LIMIT 1;
            IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native Service Desk creation audit required'; END IF;
            PERFORM 1 FROM jrc_service_desk_ticket_events event WHERE event.account_id = NEW.account_id
              AND event.unit_id = ticket.unit_id AND event.ticket_id = ticket.id AND event.event_type = 'creation_context_recorded'
              AND event.actor_membership_id = ticket.created_by_membership_id AND event.created_at >= attempt.created_at;
            IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native Service Desk creation context required'; END IF;
          ELSE
            -- This is the existing strict invocation form. Operational activation
            -- must address its transient version separately; never silently rebase.
            expected_version = (action #>> '{parameters,parameters,expected_lock_version}')::bigint;
            IF ticket.id::text IS DISTINCT FROM action #>> '{parameters,parameters,ticket_id}'
              OR expected_version IS NULL OR ticket.lock_version < expected_version THEN
              RAISE EXCEPTION 'Typed ending native Service Desk update identity mismatch';
            END IF;
            IF ticket.lock_version > expected_version THEN
              SELECT event.id INTO NEW.native_audit_id FROM jrc_service_desk_ticket_events event
                JOIN jrc_service_desk_unit_memberships member ON member.id = event.actor_membership_id
                  AND member.account_id = event.account_id AND member.unit_id = event.unit_id
                WHERE event.account_id = NEW.account_id AND event.ticket_id = ticket.id AND event.unit_id = ticket.unit_id
                  AND event.event_type = 'ticket_updated' AND event.created_at >= attempt.created_at
                  AND member.account_user_id = NEW.actor_account_user_id AND member.active AND NOT member.administrative_actor
                ORDER BY event.id DESC LIMIT 1;
              IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending native Service Desk update audit required'; END IF;
            END IF;
          END IF;
          NEW.native_version = ticket.lock_version;
          NEW.target_type = 'JrcServiceDesk::Ticket';
        ELSE RAISE EXCEPTION 'Typed ending native destination operation unavailable';
        END IF;
      END IF;
      NEW.created_at = timezone('UTC', clock_timestamp());
      IF NEW.created_at < attempt.created_at THEN RAISE EXCEPTION 'Typed ending native success clock order unavailable'; END IF;
      NEW.integrity_sha256 = encode(sha256(convert_to((to_jsonb(NEW) - 'integrity_sha256')::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_c531badaa4a6

  execute <<~'JRC_SCHEMA_SQL_6f25e8c08157'
    CREATE OR REPLACE FUNCTION public.cc_ending_destination_outcome_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE attempt jrc_contact_center_ending_destination_attempts%ROWTYPE;
      execution jrc_contact_center_ending_destination_executions%ROWTYPE;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Typed ending destination outcomes are immutable'; END IF;
      IF NEW.created_at IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL THEN
        RAISE EXCEPTION 'Typed ending outcome time and digest are server generated';
      END IF;
      -- Failed/blocked evidence remains appendable after source rights are revoked
      -- or a rule is disabled. It records a refusal, never authorizes an effect.
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR NO KEY UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending outcome account unavailable'; END IF;
      SELECT * INTO attempt FROM jrc_contact_center_ending_destination_attempts
        WHERE id = NEW.attempt_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Typed ending outcome attempt unavailable'; END IF;
      IF NEW.outcome = 'succeeded' THEN
        SELECT * INTO execution FROM jrc_contact_center_ending_destination_executions
          WHERE id = NEW.execution_id AND account_id = NEW.account_id;
        IF NOT FOUND OR execution.attempt_id IS DISTINCT FROM attempt.id
          OR execution.origin_id IS DISTINCT FROM attempt.origin_id OR execution.readiness_id IS DISTINCT FROM attempt.readiness_id
          OR execution.rule_code IS DISTINCT FROM attempt.rule_code OR execution.destination_kind IS DISTINCT FROM attempt.destination_kind
          OR execution.operation IS DISTINCT FROM attempt.operation OR execution.effect_key IS DISTINCT FROM attempt.effect_key THEN
          RAISE EXCEPTION 'Typed ending outcome native success identity mismatch';
        END IF;
      ELSIF NEW.execution_id IS NOT NULL THEN
        RAISE EXCEPTION 'Typed ending failure cannot claim a native success';
      END IF;
      NEW.created_at = timezone('UTC', clock_timestamp());
      NEW.integrity_sha256 = encode(sha256(convert_to((to_jsonb(NEW) - 'integrity_sha256')::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_6f25e8c08157

  execute <<~'JRC_SCHEMA_SQL_357cd82b3bfc'
    CREATE OR REPLACE FUNCTION public.cc_ending_execution_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE origin jrc_contact_center_ending_action_origins%ROWTYPE;
      version jrc_contact_center_ending_action_versions%ROWTYPE;
      ready jrc_contact_center_ending_action_readinesses%ROWTYPE;
      rule jsonb;
      action jsonb;
      confirmation jrc_contact_center_ending_reason_confirmations%ROWTYPE;
      completion jrc_contact_center_ending_action_completions%ROWTYPE;
      target jrc_projects_tasks%ROWTYPE;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Ending destination successes are immutable'; END IF;
      IF NEW.version_id IS NOT NULL OR NEW.actor_account_user_id IS NOT NULL OR NEW.actor_user_id IS NOT NULL
        OR NEW.trigger_kind IS NOT NULL OR NEW.trigger_id IS NOT NULL OR NEW.triggered_at IS NOT NULL
        OR NEW.created_at IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL THEN
        RAISE EXCEPTION 'Ending destination success evidence is server generated';
      END IF;
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR NO KEY UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending execution account unavailable'; END IF;
      SELECT * INTO origin FROM jrc_contact_center_ending_action_origins WHERE id = NEW.origin_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending execution original source unavailable'; END IF;
      SELECT * INTO ready FROM jrc_contact_center_ending_action_readinesses WHERE id = NEW.readiness_id AND account_id = NEW.account_id;
      IF NOT FOUND OR NOT cc_ending_action_readiness_matches(ready.id, origin.id) THEN
        RAISE EXCEPTION 'Ending execution prospective readiness unavailable';
      END IF;
      IF ready.rule_code IS DISTINCT FROM NEW.rule_code THEN RAISE EXCEPTION 'Ending execution readiness rule mismatch'; END IF;
      SELECT * INTO version FROM jrc_contact_center_ending_action_versions WHERE id = origin.version_id AND account_id = origin.account_id;
      SELECT entry INTO rule FROM jsonb_array_elements(version.private_definition -> 'entries') entry WHERE entry ->> 'code' = NEW.rule_code;
      IF rule IS NULL OR rule -> 'active' IS DISTINCT FROM 'true'::jsonb OR rule ->> 'execution_mode' IS DISTINCT FROM 'automatic' THEN
        RAISE EXCEPTION 'Explicit automatic ending rule required';
      END IF;
      IF EXISTS (SELECT 1 FROM jrc_contact_center_ending_action_versions later WHERE later.account_id = origin.account_id
        AND later.revision > version.revision AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(later.private_definition -> 'entries') entry
          WHERE entry ->> 'code' = NEW.rule_code AND entry -> 'active' = 'true'::jsonb)) THEN
        RAISE EXCEPTION 'Ending execution permanently blocked by deactivation';
      END IF;
      SELECT entry INTO action FROM jsonb_array_elements(rule -> 'actions') entry WHERE entry ->> 'kind' = NEW.destination_kind;
      IF action IS NULL OR NEW.destination_kind IS DISTINCT FROM 'project_task' THEN RAISE EXCEPTION 'Ending destination unavailable'; END IF;
      SELECT * INTO target FROM jrc_projects_tasks WHERE id = NEW.target_id AND account_id = origin.account_id
        AND project_id::text = action #>> '{parameters,project_id}' AND created_by_id = origin.actor_user_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending native destination identity mismatch'; END IF;
    
      IF rule ->> 'timing' = 'call_end' THEN
        SELECT * INTO confirmation FROM jrc_contact_center_ending_reason_confirmations
          WHERE account_id = origin.account_id AND source_qualification_id = origin.source_qualification_id
            AND actor_account_user_id = origin.actor_account_user_id AND actor_user_id = origin.actor_user_id
            AND catalogue_id = origin.ending_reason_catalog_id AND reason_code = rule ->> 'reason_code';
        IF NOT FOUND THEN RAISE EXCEPTION 'Ending classification must be explicitly confirmed'; END IF;
        NEW.trigger_kind = 'ending_reason_confirmation';
        NEW.trigger_id = confirmation.id;
        NEW.triggered_at = greatest(origin.created_at, confirmation.created_at);
      ELSIF rule ->> 'timing' = 'acw_completed' THEN
        SELECT * INTO completion FROM jrc_contact_center_ending_action_completions
          WHERE account_id = origin.account_id AND origin_id = origin.id AND reason_code = rule ->> 'reason_code';
        IF NOT FOUND OR NOT cc_ending_action_completion_matches(origin.id, origin.source_qualification_id) THEN
          RAISE EXCEPTION 'Actual native ACW completion required';
        END IF;
        IF jsonb_array_length(rule #> '{conditions,outcome_codes}') > 0
          AND NOT ((rule #> '{conditions,outcome_codes}') ? completion.outcome_code) THEN
          RAISE EXCEPTION 'Ending completion condition mismatch';
        END IF;
        NEW.trigger_kind = 'ending_action_completion';
        NEW.trigger_id = completion.id;
        NEW.triggered_at = completion.completed_at;
      ELSE RAISE EXCEPTION 'Ending execution trigger unavailable';
      END IF;
      NEW.version_id = origin.version_id;
      NEW.actor_account_user_id = origin.actor_account_user_id;
      NEW.actor_user_id = origin.actor_user_id;
      NEW.created_at = timezone('UTC', clock_timestamp());
      NEW.integrity_sha256 = encode(sha256(convert_to((to_jsonb(NEW) - 'integrity_sha256')::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_357cd82b3bfc

  execute <<~'JRC_SCHEMA_SQL_d497ed631ead'
    CREATE OR REPLACE FUNCTION public.cc_ending_nico_invocation_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE attempt jrc_contact_center_ending_destination_attempts%ROWTYPE;
      origin jrc_contact_center_ending_action_origins%ROWTYPE;
      metadata jsonb;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Ending Nico invocation is immutable'; END IF;
      IF NEW.call_session_id IS NOT NULL OR NEW.external_call_id IS NOT NULL OR NEW.source_evidence IS NOT NULL
        OR NEW.created_at IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL THEN
        RAISE EXCEPTION 'Ending Nico invocation evidence is server generated';
      END IF;
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR NO KEY UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending Nico account unavailable'; END IF;
      SELECT * INTO attempt FROM jrc_contact_center_ending_destination_attempts WHERE id = NEW.attempt_id AND account_id = NEW.account_id;
      IF NOT FOUND OR attempt.destination_kind IS DISTINCT FROM 'nico' OR attempt.operation IS DISTINCT FROM 'analyze_recording' THEN
        RAISE EXCEPTION 'Ending Nico typed attempt required';
      END IF;
      metadata = cc_ending_destination_context(NEW.account_id, attempt.origin_id, attempt.readiness_id, attempt.rule_code, 'nico');
      IF NOT (to_jsonb(attempt) @> (metadata - 'execution_mode' - 'source_timezone')) THEN
        RAISE EXCEPTION 'Ending Nico attempt identity changed';
      END IF;
      IF EXISTS (SELECT 1 FROM jrc_contact_center_ending_destination_outcomes WHERE account_id = NEW.account_id AND attempt_id = attempt.id) THEN
        RAISE EXCEPTION 'Terminal ending attempt cannot invoke Nico';
      END IF;
      SELECT * INTO origin FROM jrc_contact_center_ending_action_origins WHERE id = attempt.origin_id AND account_id = NEW.account_id;
      NEW.call_session_id = origin.call_session_id;
      NEW.source_evidence = cc_ending_nico_source(NEW.account_id, NEW.call_session_id, NEW.recording_id);
      IF NEW.source_evidence IS NULL OR NEW.source_evidence ->> 'unit_id' IS DISTINCT FROM origin.unit_id::text
        OR NEW.source_evidence ->> 'queue_id' IS DISTINCT FROM origin.queue_id::text THEN
        RAISE EXCEPTION 'Ending Nico exact native recording source required';
      END IF;
      NEW.external_call_id = NEW.source_evidence ->> 'call_id';
      NEW.created_at = timezone('UTC', clock_timestamp());
      IF NEW.created_at < attempt.created_at THEN RAISE EXCEPTION 'Ending Nico invocation clock order unavailable'; END IF;
      NEW.integrity_sha256 = encode(sha256(convert_to((to_jsonb(NEW) - 'integrity_sha256')::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_d497ed631ead

  execute <<~'JRC_SCHEMA_SQL_403c8337e9fa'
    CREATE OR REPLACE FUNCTION public.cc_ending_nico_receipt_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE invocation jrc_contact_center_ending_nico_invocations%ROWTYPE;
      attempt jrc_contact_center_ending_destination_attempts%ROWTYPE;
      current_source jsonb;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Ending Nico receipt is immutable'; END IF;
      IF NEW.source_evidence IS NOT NULL OR NEW.created_at IS NOT NULL OR NEW.integrity_sha256 IS NOT NULL THEN
        RAISE EXCEPTION 'Ending Nico receipt source and clock are server generated';
      END IF;
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR NO KEY UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending Nico account unavailable'; END IF;
      SELECT * INTO invocation FROM jrc_contact_center_ending_nico_invocations WHERE id = NEW.invocation_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Ending Nico durable invocation required'; END IF;
      SELECT * INTO attempt FROM jrc_contact_center_ending_destination_attempts WHERE id = invocation.attempt_id AND account_id = NEW.account_id;
      PERFORM cc_ending_destination_context(NEW.account_id, attempt.origin_id, attempt.readiness_id, attempt.rule_code, 'nico');
      IF EXISTS (SELECT 1 FROM jrc_contact_center_ending_destination_outcomes WHERE account_id = NEW.account_id AND attempt_id = attempt.id) THEN
        RAISE EXCEPTION 'Terminal ending attempt cannot acquire a Nico receipt';
      END IF;
      current_source = cc_ending_nico_source(NEW.account_id, invocation.call_session_id, invocation.recording_id);
      IF current_source IS NULL OR current_source IS DISTINCT FROM invocation.source_evidence THEN
        RAISE EXCEPTION 'Ending Nico recording source changed';
      END IF;
      NEW.source_evidence = invocation.source_evidence;
      NEW.created_at = timezone('UTC', clock_timestamp());
      IF NEW.created_at < invocation.created_at THEN RAISE EXCEPTION 'Ending Nico receipt clock order unavailable'; END IF;
      NEW.integrity_sha256 = encode(sha256(convert_to((to_jsonb(NEW) - 'integrity_sha256')::text, 'UTF8')), 'hex');
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_403c8337e9fa

  execute <<~'JRC_SCHEMA_SQL_92814f1183a7'
    CREATE OR REPLACE FUNCTION public.cc_ending_nico_source(source_account_id bigint, source_call_id bigint, source_recording_id bigint)
     RETURNS jsonb
     LANGUAGE sql
     STABLE
    AS $function$
      SELECT jsonb_build_object(
        'schema_version', 1, 'account_id', record.account_id::text, 'provider', record.provider,
        'external_tenant', record.external_tenant, 'call_id', record.external_unique_id,
        'recording_id', record.id::text, 'call_session_id', call.id::text,
        'unit_id', call.current_unit_id::text, 'queue_id', call.current_queue_id::text,
        'recording_reference_sha256', encode(sha256(convert_to(record.recording_reference, 'UTF8')), 'hex'),
        'extension_sha256', encode(sha256(convert_to(record.extension, 'UTF8')), 'hex'),
        'synced_at', to_char(record.synced_at, 'YYYY-MM-DD"T"HH24:MI:SS.US'),
        'ended_at', to_char(call.ended_at, 'YYYY-MM-DD"T"HH24:MI:SS.US'))
      FROM telephony_call_records record JOIN jrc_contact_center_call_sessions call
        ON call.account_id = record.account_id AND call.provider = record.provider
          AND call.external_session_id = record.external_unique_id
      WHERE record.account_id = source_account_id AND record.id = source_recording_id AND call.id = source_call_id
        AND record.provider = 'pabx_v1' AND record.has_recording AND record.recording_reference IS NOT NULL
        AND record.extension IS NOT NULL AND record.synced_at IS NOT NULL
        AND call.status = 'ended' AND call.ended_at IS NOT NULL
    $function$
  JRC_SCHEMA_SQL_92814f1183a7

  execute <<~'JRC_SCHEMA_SQL_19204e41ee7c'
    CREATE OR REPLACE FUNCTION public.cc_ending_notification_delivery_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE
      selected_rule jsonb;
    BEGIN
      IF TG_OP = 'DELETE' THEN
        IF NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN
          RETURN OLD;
        END IF;
        RAISE EXCEPTION 'Ending notification delivery receipt is immutable';
      END IF;
    
      IF TG_OP = 'INSERT' THEN
        SELECT rules.rule INTO selected_rule
        FROM jrc_contact_center_ending_destination_executions execution
        JOIN jrc_contact_center_ending_action_versions version
          ON version.account_id = execution.account_id AND version.id = execution.version_id
        CROSS JOIN LATERAL jsonb_array_elements(version.private_definition->'entries') AS rules(rule)
        WHERE execution.account_id = NEW.account_id AND execution.id = NEW.execution_id
          AND rules.rule->>'code' = execution.rule_code
          AND execution.destination_kind IN ('crm', 'service_desk', 'project_task')
          AND EXISTS (SELECT 1 FROM jrc_contact_center_ending_destination_outcomes outcome
            WHERE outcome.account_id = execution.account_id AND outcome.execution_id = execution.id
              AND outcome.outcome = 'succeeded');
        IF selected_rule IS NULL OR selected_rule->'notify_owner' IS DISTINCT FROM 'true'::jsonb
          OR (selected_rule->'destination_schema_version' IS DISTINCT FROM '2'::jsonb
            AND selected_rule->'destination_schema_version' IS DISTINCT FROM '3'::jsonb)
          OR NEW.state <> 'pending' OR NEW.attempt_count <> 0 OR NEW.lock_version <> 0
          OR NEW.last_attempted_at IS NOT NULL THEN
          RAISE EXCEPTION 'Exact prospective native notification intent required';
        END IF;
        RETURN NEW;
      END IF;
    
      IF (NEW.id, NEW.account_id, NEW.execution_id, NEW.created_at)
          IS DISTINCT FROM (OLD.id, OLD.account_id, OLD.execution_id, OLD.created_at)
          OR OLD.state = 'delivered' OR (OLD.state = 'blocked' AND OLD.result_code = 'deactivated') THEN
        RAISE EXCEPTION 'Ending notification delivery context or terminal receipt is immutable';
      END IF;
      IF NEW.lock_version <> OLD.lock_version + 1 THEN
        RAISE EXCEPTION 'Exact notification receipt revision required';
      END IF;
      IF OLD.state IN ('failed', 'blocked') THEN
        IF NEW.state <> 'pending' OR NEW.attempt_count <> OLD.attempt_count
          OR NEW.last_attempted_at IS DISTINCT FROM OLD.last_attempted_at THEN
          RAISE EXCEPTION 'Only an explicit pending retry may follow a refused notification';
        END IF;
      ELSIF NEW.state NOT IN ('delivered', 'failed', 'blocked')
        OR NEW.attempt_count <> OLD.attempt_count + 1 OR NEW.last_attempted_at IS NULL
        OR NEW.last_attempted_at < COALESCE(OLD.last_attempted_at, OLD.created_at) THEN
        RAISE EXCEPTION 'A notification attempt requires an independent bounded result';
      END IF;
    
      IF NEW.state = 'delivered' AND NOT EXISTS (
        SELECT 1 FROM notifications notice
        JOIN account_users member ON member.account_id = notice.account_id AND member.user_id = notice.user_id
        WHERE notice.id = NEW.notification_id AND notice.account_id = NEW.account_id
          AND member.id = NEW.recipient_account_user_id AND member.user_id = NEW.recipient_user_id
          AND notice.notification_type = 12
          AND notice.primary_actor_type = 'JrcContactCenter::EndingDestinationExecution'
          AND notice.primary_actor_id = NEW.execution_id
      ) THEN
        RAISE EXCEPTION 'Exact native inbox effect required for notification receipt';
      END IF;
      RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_19204e41ee7c

  execute <<~'JRC_SCHEMA_SQL_569bf7b3bd94'
    CREATE OR REPLACE FUNCTION public.cc_ending_reason_call_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE configured jsonb; latest jsonb; selected_id bigint; BEGIN IF TG_OP = 'UPDATE' THEN IF NEW.ending_reason_version_id IS DISTINCT FROM OLD.ending_reason_version_id OR NEW.ending_reason_captured_started_at IS DISTINCT FROM OLD.ending_reason_captured_started_at OR (OLD.ending_reason_version_id IS NOT NULL AND NEW.account_id IS DISTINCT FROM OLD.account_id) THEN RAISE EXCEPTION 'Call ending reason origin is immutable'; END IF; RETURN NEW; END IF; SELECT settings #> '{jrc_contact_center_acw,voice_reason_catalog}' INTO configured FROM accounts WHERE id = NEW.account_id FOR UPDATE; SELECT definition INTO latest FROM jrc_contact_center_ending_reason_versions WHERE account_id = NEW.account_id ORDER BY revision DESC LIMIT 1; IF configured IS DISTINCT FROM latest THEN RAISE EXCEPTION 'Ending reason ledger is not synchronized'; END IF; SELECT id INTO selected_id FROM jrc_contact_center_ending_reason_versions WHERE account_id = NEW.account_id AND created_at <= NEW.started_at ORDER BY created_at DESC, revision DESC LIMIT 1; IF NEW.ending_reason_version_id IS NOT NULL AND NEW.ending_reason_version_id IS DISTINCT FROM selected_id THEN RAISE EXCEPTION 'Call ending reason version cannot be supplied'; END IF; IF NEW.ending_reason_captured_started_at IS NOT NULL AND (selected_id IS NULL OR NEW.ending_reason_captured_started_at IS DISTINCT FROM NEW.started_at) THEN RAISE EXCEPTION 'Call ending reason capture cannot be supplied'; END IF; NEW.ending_reason_version_id = selected_id; NEW.ending_reason_captured_started_at = CASE WHEN selected_id IS NULL THEN NULL ELSE NEW.started_at END; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_569bf7b3bd94

  execute <<~'JRC_SCHEMA_SQL_7b0a0ed8ed96'
    CREATE OR REPLACE FUNCTION public.cc_ending_reason_origin_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE qualification jrc_contact_center_qualifications%ROWTYPE; session jrc_contact_center_call_sessions%ROWTYPE; version jrc_contact_center_ending_reason_versions%ROWTYPE; leg jrc_contact_center_call_legs%ROWTYPE; queue_id bigint; unit_id bigint; snapshot jsonb; BEGIN IF TG_OP = 'DELETE' THEN IF OLD.metadata ? 'ending_reason_snapshot_v1' AND EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) AND EXISTS (SELECT 1 FROM account_users WHERE id = OLD.account_user_id) AND EXISTS (SELECT 1 FROM jrc_contact_center_qualifications WHERE id::text = OLD.metadata ->> 'qualification_id') THEN RAISE EXCEPTION 'Ending reason original evidence cannot be deleted'; END IF; RETURN OLD; END IF; IF TG_OP = 'UPDATE' THEN IF NEW.metadata -> 'ending_reason_snapshot_v1' IS DISTINCT FROM OLD.metadata -> 'ending_reason_snapshot_v1' OR (OLD.metadata ? 'ending_reason_snapshot_v1' AND (NEW.account_id, NEW.account_user_id, NEW.source, NEW.external_event_id, NEW.state, NEW.started_at, NEW.metadata -> 'qualification_id') IS DISTINCT FROM (OLD.account_id, OLD.account_user_id, OLD.source, OLD.external_event_id, OLD.state, OLD.started_at, OLD.metadata -> 'qualification_id')) THEN RAISE EXCEPTION 'Ending reason original evidence is immutable'; END IF; RETURN NEW; END IF; IF NEW.metadata ? 'ending_reason_snapshot_v1' THEN RAISE EXCEPTION 'Ending reason origin is server generated'; END IF; IF NEW.state IS DISTINCT FROM 'acw' OR NEW.source IS DISTINCT FROM 'jrc_conversas' OR NOT (NEW.metadata ? 'qualification_id') THEN RETURN NEW; END IF; SELECT * INTO qualification FROM jrc_contact_center_qualifications WHERE id::text = NEW.metadata ->> 'qualification_id' AND account_id = NEW.account_id AND account_user_id = NEW.account_user_id; IF NOT FOUND OR NEW.external_event_id IS DISTINCT FROM 'qualification:' || qualification.id::text || ':pending' THEN RETURN NEW; END IF; SELECT * INTO session FROM jrc_contact_center_call_sessions WHERE id = qualification.call_session_id AND account_id = NEW.account_id; IF NOT FOUND OR session.ending_reason_version_id IS NULL THEN RETURN NEW; END IF; SELECT * INTO version FROM jrc_contact_center_ending_reason_versions WHERE id = session.ending_reason_version_id AND account_id = NEW.account_id; IF NOT FOUND THEN RAISE EXCEPTION 'Ending reason frozen version unavailable'; END IF; SELECT * INTO leg FROM jrc_contact_center_call_legs WHERE call_session_id = session.id AND account_id = NEW.account_id AND account_user_id = NEW.account_user_id AND answered_at IS NOT NULL ORDER BY id DESC LIMIT 1; IF NOT FOUND THEN RAISE EXCEPTION 'Ending reason answered leg unavailable'; END IF; queue_id = COALESCE(leg.queue_id, session.current_queue_id); SELECT queues.unit_id INTO unit_id FROM jrc_contact_center_queues queues WHERE queues.id = queue_id AND account_id = NEW.account_id; snapshot = jsonb_build_object('version', 1, 'qualification_id', qualification.id, 'account_id', NEW.account_id, 'account_user_id', NEW.account_user_id, 'call_session_id', session.id, 'call_leg_id', leg.id, 'catalogue_id', version.id, 'integrity_sha256', version.integrity_sha256, 'queue_id', queue_id, 'unit_id', COALESCE(unit_id, session.current_unit_id), 'required', COALESCE(version.definition -> 'required_queue_ids', '[]'::jsonb) @> to_jsonb(ARRAY[queue_id::text])); NEW.metadata = NEW.metadata || jsonb_build_object('ending_reason_snapshot_v1', snapshot); RETURN NEW; END $function$
  JRC_SCHEMA_SQL_7b0a0ed8ed96

  execute <<~'JRC_SCHEMA_SQL_462aeef0bc41'
    CREATE OR REPLACE FUNCTION public.cc_ending_reason_qualification_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE snapshot jsonb; definition jsonb; BEGIN IF TG_OP = 'UPDATE' AND EXISTS (SELECT 1 FROM jrc_contact_center_call_sessions WHERE id = OLD.call_session_id AND ending_reason_version_id IS NOT NULL) AND (NEW.account_id, NEW.account_user_id, NEW.call_session_id, NEW.started_at) IS DISTINCT FROM (OLD.account_id, OLD.account_user_id, OLD.call_session_id, OLD.started_at) THEN RAISE EXCEPTION 'Ending reason qualification identity is immutable'; END IF; IF NOT EXISTS (SELECT 1 FROM jrc_contact_center_call_sessions WHERE id = NEW.call_session_id AND account_id = NEW.account_id AND ending_reason_version_id IS NOT NULL) THEN RETURN NEW; END IF; IF TG_OP = 'UPDATE' AND OLD.completed_at IS NOT NULL AND (NEW.reason_code, NEW.outcome_code, NEW.notes, NEW.completed_at, NEW.duration_seconds, NEW.acw_limit_seconds) IS DISTINCT FROM (OLD.reason_code, OLD.outcome_code, OLD.notes, OLD.completed_at, OLD.duration_seconds, OLD.acw_limit_seconds) THEN RAISE EXCEPTION 'Completed ending reason classification is immutable'; END IF; IF COALESCE(btrim(NEW.reason_code), '') = '' AND NEW.completed_at IS NULL THEN RETURN NEW; END IF; SELECT metadata -> 'ending_reason_snapshot_v1' INTO snapshot FROM jrc_contact_center_agent_state_events WHERE account_id = NEW.account_id AND account_user_id = NEW.account_user_id AND state = 'acw' AND source = 'jrc_conversas' AND external_event_id = 'qualification:' || NEW.id::text || ':pending'; IF snapshot IS NULL THEN RAISE EXCEPTION 'Ending reason origin unavailable'; END IF; IF (snapshot ->> 'required')::boolean THEN SELECT versions.definition INTO definition FROM jrc_contact_center_ending_reason_versions versions WHERE id::text = snapshot ->> 'catalogue_id' AND account_id = NEW.account_id; IF NOT EXISTS (SELECT 1 FROM jsonb_array_elements(definition -> 'entries') entry WHERE entry ->> 'code' = NEW.reason_code AND entry -> 'active' = 'true'::jsonb) THEN RAISE EXCEPTION 'Registered ending reason required'; END IF; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_462aeef0bc41

  execute <<~'JRC_SCHEMA_SQL_76245e4865eb'
    CREATE OR REPLACE FUNCTION public.cc_ending_reason_version_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE source audits%ROWTYPE; last_revision integer; previous_definition jsonb; BEGIN IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF; IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Ending reason versions are immutable'; END IF; PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Ending reason account unavailable'; END IF; SELECT * INTO source FROM audits WHERE id = NEW.source_audit_id; IF NOT FOUND OR source.auditable_type IS DISTINCT FROM 'Account' OR source.auditable_id IS DISTINCT FROM NEW.account_id OR source.associated_type IS DISTINCT FROM 'Account' OR source.associated_id IS DISTINCT FROM NEW.account_id OR source.action IS DISTINCT FROM 'update' OR source.comment IS DISTINCT FROM 'jrc_contact_center_acw_policy_v1' OR source.audited_changes #> '{attributes,1,voice_reason_catalog}' IS DISTINCT FROM NEW.definition THEN RAISE EXCEPTION 'Ending reason audit provenance unavailable'; END IF; SELECT revision, definition INTO last_revision, previous_definition FROM jrc_contact_center_ending_reason_versions WHERE account_id = NEW.account_id ORDER BY revision DESC LIMIT 1; IF NEW.revision <> COALESCE(last_revision, 0) + 1 OR source.audited_changes #> '{attributes,0,voice_reason_catalog}' IS DISTINCT FROM previous_definition THEN RAISE EXCEPTION 'Ending reason revision sequence conflict'; END IF; IF last_revision IS NOT NULL AND source.created_at < (SELECT MAX(created_at) FROM jrc_contact_center_ending_reason_versions WHERE account_id = NEW.account_id) THEN RAISE EXCEPTION 'Ending reason effective time conflict'; END IF; NEW.created_at = source.created_at; NEW.actor_user_id = source.user_id; NEW.actor_user_type = source.user_type; NEW.integrity_sha256 = encode(sha256(convert_to(jsonb_build_object('account_id', NEW.account_id, 'revision', NEW.revision, 'source_audit_id', NEW.source_audit_id, 'definition', NEW.definition)::text, 'UTF8')), 'hex'); RETURN NEW; END $function$
  JRC_SCHEMA_SQL_76245e4865eb

  execute <<~'JRC_SCHEMA_SQL_f9af84d60f9e'
    CREATE OR REPLACE FUNCTION public.cc_institutional_audio_asset_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF (NEW.id, NEW.account_id, NEW.unit_id) IS DISTINCT FROM (OLD.id, OLD.account_id, OLD.unit_id) THEN RAISE EXCEPTION 'Institutional audio origin is immutable'; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_f9af84d60f9e

  execute <<~'JRC_SCHEMA_SQL_3e04cbc095ab'
    CREATE OR REPLACE FUNCTION public.cc_institutional_audio_attachment_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF EXISTS (SELECT 1 FROM jrc_contact_center_audio_versions WHERE blob_id = NEW.blob_id) OR EXISTS (SELECT 1 FROM active_storage_blobs WHERE id = NEW.blob_id AND cc_institutional_audio_owned(metadata::text)) THEN RAISE EXCEPTION 'Institutional audio bytes cannot use a generic attachment owner'; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_3e04cbc095ab

  execute <<~'JRC_SCHEMA_SQL_fc6761b5e353'
    CREATE OR REPLACE FUNCTION public.cc_institutional_audio_blob_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE linked boolean; owned boolean; BEGIN SELECT EXISTS (SELECT 1 FROM jrc_contact_center_audio_versions WHERE blob_id = OLD.id) INTO linked; IF TG_OP = 'DELETE' THEN IF linked THEN RAISE foreign_key_violation USING MESSAGE = 'Institutional audio historical bytes are protected'; END IF; RETURN OLD; END IF; owned := cc_institutional_audio_owned(OLD.metadata::text); IF linked OR owned THEN IF (NEW.id, NEW.key, NEW.service_name, NEW.checksum, NEW.byte_size, NEW.content_type, NEW.filename) IS DISTINCT FROM (OLD.id, OLD.key, OLD.service_name, OLD.checksum, OLD.byte_size, OLD.content_type, OLD.filename) OR NOT cc_institutional_audio_owned(NEW.metadata::text) THEN RAISE EXCEPTION 'Institutional audio storage identity is immutable'; END IF; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_fc6761b5e353

  execute <<~'JRC_SCHEMA_SQL_63be7708c749'
    CREATE OR REPLACE FUNCTION public.cc_institutional_audio_inspection_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE source jrc_contact_center_audio_versions%ROWTYPE; previous_attempt integer; document jsonb; BEGIN IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Institutional audio observations are immutable'; END IF; PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Institutional audio inspection account unavailable'; END IF; SELECT * INTO source FROM jrc_contact_center_audio_versions WHERE id = NEW.audio_version_id AND account_id = NEW.account_id AND unit_id = NEW.unit_id FOR UPDATE; IF NOT FOUND OR source.blob_id IS DISTINCT FROM NEW.source_blob_id OR source.sha256 IS DISTINCT FROM NEW.expected_sha256 THEN RAISE EXCEPTION 'Institutional audio inspection origin unavailable'; END IF; IF NOT EXISTS (SELECT 1 FROM account_users WHERE account_id = NEW.account_id AND user_id = NEW.created_by_id) THEN RAISE EXCEPTION 'Institutional audio inspection actor unavailable'; END IF; SELECT MAX(attempt) INTO previous_attempt FROM jrc_contact_center_audio_inspections WHERE audio_version_id = NEW.audio_version_id; IF NEW.attempt <> COALESCE(previous_attempt, 0) + 1 THEN RAISE EXCEPTION 'Institutional audio observation sequence conflict'; END IF; IF NEW.probe_state <> 'valid' THEN RETURN NEW; END IF; document := NEW.metadata; IF (jsonb_typeof(document) = 'object' AND document ?& ARRAY[ 'container', 'codec', 'content_type', 'duration_ms', 'sample_rate', 'channels', 'probe_version'] AND document - ARRAY['container', 'codec', 'content_type', 'duration_ms', 'sample_rate', 'channels', 'probe_version'] = '{}'::jsonb AND octet_length(document::text) <= 4096 AND jsonb_typeof(document -> 'codec') = 'string' AND length(document ->> 'codec') BETWEEN 1 AND 200 AND jsonb_typeof(document -> 'probe_version') = 'string' AND length(document ->> 'probe_version') BETWEEN 1 AND 200 AND document ->> 'probe_version' LIKE 'ffprobe version %' AND NEW.decoder_version IS NOT NULL AND NEW.decoder_version LIKE 'ffmpeg version %' AND jsonb_typeof(document -> 'content_type') = 'string' AND document ->> 'content_type' = source.content_type AND jsonb_typeof(document -> 'container') = 'string' AND CASE document ->> 'container' WHEN 'wav' THEN document ->> 'content_type' = 'audio/wav' WHEN 'mp3' THEN document ->> 'content_type' = 'audio/mpeg' WHEN 'ogg' THEN document ->> 'content_type' = 'audio/ogg' WHEN 'mov,mp4,m4a,3gp,3g2,mj2' THEN document ->> 'content_type' = 'audio/mp4' WHEN 'matroska,webm' THEN document ->> 'content_type' = 'audio/webm' ELSE false END AND jsonb_typeof(document -> 'duration_ms') = 'number' AND document ->> 'duration_ms' ~ '^[0-9]{1,19}$' AND (document ->> 'duration_ms')::numeric BETWEEN 1 AND 9223372036854775807 AND jsonb_typeof(document -> 'sample_rate') = 'number' AND document ->> 'sample_rate' ~ '^[0-9]{1,10}$' AND (document ->> 'sample_rate')::numeric BETWEEN 1 AND 2147483647 AND jsonb_typeof(document -> 'channels') = 'number' AND document ->> 'channels' ~ '^[0-9]{1,10}$' AND (document ->> 'channels')::numeric BETWEEN 1 AND 2147483647) IS DISTINCT FROM true THEN RAISE EXCEPTION 'Institutional audio exact decoded metadata unavailable'; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_63be7708c749

  execute <<~'JRC_SCHEMA_SQL_ec44e96ebe03'
    CREATE OR REPLACE FUNCTION public.cc_institutional_audio_owned(metadata text)
     RETURNS boolean
     LANGUAGE plpgsql
     IMMUTABLE
    AS $function$ DECLARE document jsonb; BEGIN IF metadata IS NULL OR position('"jrc_contact_center_institutional_audio"' in metadata) = 0 THEN RETURN false; END IF; document := metadata::jsonb; RETURN jsonb_typeof(document) = 'object' AND COALESCE(document -> 'jrc_contact_center_institutional_audio', 'false'::jsonb) = 'true'::jsonb; EXCEPTION WHEN data_exception THEN RETURN false; END $function$
  JRC_SCHEMA_SQL_ec44e96ebe03

  execute <<~'JRC_SCHEMA_SQL_3132806c6718'
    CREATE OR REPLACE FUNCTION public.cc_institutional_audio_version_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE stored active_storage_blobs%ROWTYPE; previous_number integer; BEGIN IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'Institutional audio versions are immutable'; END IF; PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Institutional audio account unavailable'; END IF; PERFORM 1 FROM jrc_contact_center_audio_assets WHERE id = NEW.audio_asset_id AND account_id = NEW.account_id AND unit_id = NEW.unit_id FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Institutional audio asset origin unavailable'; END IF; IF NOT EXISTS (SELECT 1 FROM account_users WHERE account_id = NEW.account_id AND user_id = NEW.created_by_id) THEN RAISE EXCEPTION 'Institutional audio uploader account unavailable'; END IF; SELECT * INTO stored FROM active_storage_blobs WHERE id = NEW.blob_id FOR KEY SHARE; IF NOT FOUND OR stored.byte_size IS DISTINCT FROM NEW.byte_size OR stored.content_type IS DISTINCT FROM NEW.content_type OR stored.filename IS DISTINCT FROM NEW.file_name OR NOT cc_institutional_audio_owned(stored.metadata::text) THEN RAISE EXCEPTION 'Institutional audio owned bytes unavailable'; END IF; IF EXISTS (SELECT 1 FROM active_storage_attachments WHERE blob_id = NEW.blob_id) THEN RAISE EXCEPTION 'Institutional audio cannot reuse an attached file'; END IF; IF EXISTS (SELECT 1 FROM jrc_contact_center_audio_versions WHERE blob_id = NEW.blob_id AND (account_id IS DISTINCT FROM NEW.account_id OR unit_id IS DISTINCT FROM NEW.unit_id)) THEN RAISE EXCEPTION 'Institutional audio bytes cannot cross a unit'; END IF; SELECT MAX(number) INTO previous_number FROM jrc_contact_center_audio_versions WHERE account_id = NEW.account_id AND unit_id = NEW.unit_id AND audio_asset_id = NEW.audio_asset_id; IF NEW.number <> COALESCE(previous_number, 0) + 1 THEN RAISE EXCEPTION 'Institutional audio sequence conflict'; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_3132806c6718

  execute <<~'JRC_SCHEMA_SQL_ce1b3f014d81'
    CREATE OR REPLACE FUNCTION public.cc_ivr_draft_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE source_unit record; BEGIN IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF; IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'IVR draft identity is immutable'; END IF; SELECT * INTO STRICT source_unit FROM jrc_contact_center_units WHERE id = NEW.unit_id AND account_id = NEW.account_id; NEW.scope_snapshot = jsonb_build_object( 'account_id', NEW.account_id::text, 'unit_id', NEW.unit_id::text, 'queue_id', NULL, 'issuer_company_id', NULLIF(source_unit.settings ->> 'issuer_company_id', ''), 'business_unit_id', NULLIF(source_unit.settings ->> 'business_unit_id', '')); RETURN NEW; END $function$
  JRC_SCHEMA_SQL_ce1b3f014d81

  execute <<~'JRC_SCHEMA_SQL_1a247cd049df'
    CREATE OR REPLACE FUNCTION public.cc_ivr_first_version_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF EXISTS (SELECT 1 FROM jrc_contact_center_ivr_drafts WHERE id = NEW.id) AND NOT EXISTS (SELECT 1 FROM jrc_contact_center_ivr_draft_versions WHERE ivr_draft_id = NEW.id AND account_id = NEW.account_id) THEN RAISE EXCEPTION 'IVR draft requires its initial revision'; END IF; RETURN NULL; END $function$
  JRC_SCHEMA_SQL_1a247cd049df

  execute <<~'JRC_SCHEMA_SQL_e38ea10d8082'
    CREATE OR REPLACE FUNCTION public.cc_ivr_version_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE last_revision integer; BEGIN IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF; IF TG_OP <> 'INSERT' THEN RAISE EXCEPTION 'IVR revisions are immutable'; END IF; PERFORM 1 FROM jrc_contact_center_ivr_drafts WHERE id = NEW.ivr_draft_id AND account_id = NEW.account_id FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'IVR draft unavailable'; END IF; IF NOT EXISTS (SELECT 1 FROM account_users WHERE id = NEW.actor_account_user_id AND account_id = NEW.account_id AND user_id = NEW.actor_user_id) THEN RAISE EXCEPTION 'IVR revision actor unavailable'; END IF; SELECT COALESCE(MAX(revision), 0) INTO last_revision FROM jrc_contact_center_ivr_draft_versions WHERE ivr_draft_id = NEW.ivr_draft_id AND account_id = NEW.account_id; IF NEW.revision <> last_revision + 1 THEN RAISE EXCEPTION 'IVR revision sequence conflict'; END IF; NEW.integrity_sha256 = encode(sha256(convert_to(jsonb_build_object( 'name', NEW.name, 'status', NEW.status, 'definition', NEW.definition)::text, 'UTF8')), 'hex'); RETURN NEW; END $function$
  JRC_SCHEMA_SQL_e38ea10d8082

  execute <<~'JRC_SCHEMA_SQL_8e57456595e9'
    CREATE OR REPLACE FUNCTION public.cc_pause_approval_evidence_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE
      parent jrc_contact_center_deferred_pause_requests%ROWTYPE;
      root jrc_contact_center_pause_approval_reviews%ROWTYPE;
      item jsonb;
    BEGIN
      IF TG_OP = 'DELETE' THEN
        IF NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
        RAISE EXCEPTION 'Pause approval evidence is immutable';
      END IF;
      IF TG_OP = 'UPDATE' THEN RAISE EXCEPTION 'Pause approval evidence is immutable'; END IF;
      IF TG_TABLE_NAME = 'jrc_contact_center_pause_approval_reviews' THEN
        SELECT * INTO parent FROM jrc_contact_center_deferred_pause_requests
          WHERE id = NEW.deferred_pause_request_id AND account_id = NEW.account_id;
        IF parent.id IS NULL OR parent.state <> 'pending'
          OR NEW.actor_account_user_id IS DISTINCT FROM parent.account_user_id
          OR NEW.actor_user_id IS DISTINCT FROM parent.actor_user_id
          OR NEW.payload -> 'version' IS DISTINCT FROM '1'::jsonb
          OR NEW.payload ->> 'request_id' IS DISTINCT FROM parent.request_id::text
          OR NEW.payload #>> '{intent,reason_code}' IS DISTINCT FROM parent.reason_code
          OR NEW.payload #>> '{intent,queue_id}' IS DISTINCT FROM parent.queue_id::text
          OR NEW.payload #>> '{intent,justification}' IS DISTINCT FROM parent.justification
          OR NEW.payload #>> '{selection,catalog_revision}' IS DISTINCT FROM parent.catalog_revision
          OR NEW.payload #>> '{selection,reason_label}' IS DISTINCT FROM parent.reason_label
          OR NEW.payload #>> '{coverage,account_id}' IS DISTINCT FROM NEW.account_id::text
          OR NEW.payload #>> '{coverage,actor_account_user_id}' IS DISTINCT FROM NEW.actor_account_user_id::text
          OR NEW.payload #>> '{coverage,actor_user_id}' IS DISTINCT FROM NEW.actor_user_id::text
          OR NEW.payload #> '{coverage,all_affected_units}' IS DISTINCT FROM 'true'::jsonb
          OR NEW.payload #> '{coverage,local_only}' IS DISTINCT FROM 'true'::jsonb
          OR NEW.payload #> '{coverage,provider_confirmed}' IS DISTINCT FROM 'false'::jsonb THEN
          RAISE EXCEPTION 'Pause approval native source mismatch';
        END IF;
        IF jsonb_typeof(NEW.payload #> '{coverage,groups}') IS DISTINCT FROM 'array'
          OR jsonb_typeof(NEW.payload #> '{coverage,units}') IS DISTINCT FROM 'array' THEN
          RAISE EXCEPTION 'Pause approval scope capture required';
        END IF;
        IF jsonb_array_length(NEW.payload #> '{coverage,groups}') = 0
          OR jsonb_array_length(NEW.payload #> '{coverage,units}') = 0 THEN
          RAISE EXCEPTION 'Pause approval scope capture required';
        END IF;
        RETURN NEW;
      END IF;
      SELECT * INTO root FROM jrc_contact_center_pause_approval_reviews WHERE id = NEW.review_id AND account_id = NEW.account_id;
      IF root.id IS NULL OR jsonb_typeof(NEW.unit_ids) IS DISTINCT FROM 'array' THEN
        RAISE EXCEPTION 'Pause approval owned scope required';
      END IF;
      IF jsonb_array_length(NEW.unit_ids) = 0 OR NOT EXISTS (
        SELECT 1 FROM jsonb_array_elements(root.payload #> '{coverage,groups}') AS captured
          WHERE captured ->> 'issuer_company_id' = NEW.issuer_company_id::text
            AND (captured ->> 'business_unit_id') IS NOT DISTINCT FROM NEW.business_unit_id::text
            AND captured -> 'unit_ids' = NEW.unit_ids
      ) THEN RAISE EXCEPTION 'Pause approval scope capture mismatch'; END IF;
      IF NOT EXISTS (SELECT 1 FROM companies WHERE id = NEW.issuer_company_id AND account_id = NEW.account_id
          AND relationship_type = 'internal' AND active)
        OR (NEW.business_unit_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM jrc_crm_business_units
          WHERE id = NEW.business_unit_id AND account_id = NEW.account_id AND company_id = NEW.issuer_company_id AND active)) THEN
        RAISE EXCEPTION 'Pause approval corporate source unavailable';
      END IF;
      FOR item IN SELECT value FROM jsonb_array_elements(NEW.unit_ids) LOOP
        IF NOT EXISTS (SELECT 1 FROM jrc_contact_center_units AS unit WHERE unit.account_id = NEW.account_id
          AND unit.id::text = (item #>> '{}') AND unit.status = 'active'
          AND unit.settings ->> 'issuer_company_id' = NEW.issuer_company_id::text
          AND (unit.settings ->> 'business_unit_id') IS NOT DISTINCT FROM NEW.business_unit_id::text) THEN
          RAISE EXCEPTION 'Pause approval operational unit mismatch';
        END IF;
      END LOOP;
      RETURN NEW;
    END $function$
  JRC_SCHEMA_SQL_8e57456595e9

  execute <<~'JRC_SCHEMA_SQL_e85bf003fc38'
    CREATE OR REPLACE FUNCTION public.cc_pause_approval_scope_completeness()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE
      root_id bigint;
      owner_id bigint;
      root jrc_contact_center_pause_approval_reviews%ROWTYPE;
    BEGIN
      IF TG_TABLE_NAME = 'jrc_contact_center_pause_approval_reviews' THEN
        IF TG_OP = 'DELETE' THEN root_id := OLD.id; owner_id := OLD.account_id;
        ELSE root_id := NEW.id; owner_id := NEW.account_id; END IF;
      ELSE
        IF TG_OP = 'DELETE' THEN root_id := OLD.review_id; owner_id := OLD.account_id;
        ELSE root_id := NEW.review_id; owner_id := NEW.account_id; END IF;
      END IF;
      IF NOT EXISTS (SELECT 1 FROM accounts WHERE id = owner_id) THEN RETURN NULL; END IF;
      SELECT * INTO root FROM jrc_contact_center_pause_approval_reviews WHERE id = root_id AND account_id = owner_id;
      IF root.id IS NULL THEN RAISE EXCEPTION 'Pause approval owned review required'; END IF;
      IF (SELECT count(*) FROM jrc_contact_center_pause_approval_scopes WHERE review_id = root_id AND account_id = owner_id)
          <> jsonb_array_length(root.payload #> '{coverage,groups}') OR EXISTS (
        SELECT 1 FROM jsonb_array_elements(root.payload #> '{coverage,groups}') AS captured WHERE NOT EXISTS (
          SELECT 1 FROM jrc_contact_center_pause_approval_scopes AS scope WHERE scope.review_id = root_id AND scope.account_id = owner_id
            AND scope.issuer_company_id::text = captured ->> 'issuer_company_id'
            AND scope.business_unit_id::text IS NOT DISTINCT FROM (captured ->> 'business_unit_id')
            AND scope.unit_ids = captured -> 'unit_ids'
        )
      ) THEN RAISE EXCEPTION 'Pause approval requires every captured scope'; END IF;
      RETURN NULL;
    END $function$
  JRC_SCHEMA_SQL_e85bf003fc38

  execute <<~'JRC_SCHEMA_SQL_9820c2f00ce6'
    CREATE OR REPLACE FUNCTION public.cc_quality_review_append()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE source_call jrc_contact_center_call_sessions%ROWTYPE;
      source_record telephony_call_records%ROWTYPE;
      previous_revision integer;
    BEGIN
      -- Same native Account mutex as profile/coverage changes and the authenticated writer.
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR NO KEY UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Quality review account unavailable'; END IF;
      SELECT * INTO source_record FROM telephony_call_records WHERE id = NEW.recording_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Quality review recording unavailable'; END IF;
      SELECT * INTO source_call FROM jrc_contact_center_call_sessions WHERE id = NEW.call_session_id AND account_id = NEW.account_id;
      IF NOT FOUND OR source_call.external_session_id IS DISTINCT FROM source_record.external_unique_id
        OR source_call.provider IS DISTINCT FROM source_record.provider THEN
        RAISE EXCEPTION 'Quality review exact native origin required';
      END IF;
      IF NEW.original_analysis ->> 'call_id' IS DISTINCT FROM source_record.external_unique_id THEN
        RAISE EXCEPTION 'Quality review captured analysis origin mismatch';
      END IF;
      IF NEW.scope_snapshot ->> 'account_id' IS DISTINCT FROM NEW.account_id::text
        OR NEW.scope_snapshot ->> 'unit_id' IS DISTINCT FROM source_call.current_unit_id::text
        OR NEW.scope_snapshot ->> 'queue_id' IS DISTINCT FROM source_call.current_queue_id::text THEN
        RAISE EXCEPTION 'Quality review native scope snapshot mismatch';
      END IF;
      IF NOT EXISTS (SELECT 1 FROM account_users WHERE id = NEW.actor_account_user_id
        AND account_id = NEW.account_id AND user_id = NEW.actor_user_id) THEN
        RAISE EXCEPTION 'Quality review native actor required';
      END IF;
      SELECT COALESCE(max(revision), 0) INTO previous_revision FROM jrc_contact_center_quality_review_revisions
        WHERE account_id = NEW.account_id AND recording_id = NEW.recording_id;
      IF NEW.revision <> previous_revision + 1 THEN RAISE EXCEPTION 'Quality review revision conflict'; END IF;
      RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_9820c2f00ce6

  execute <<~'JRC_SCHEMA_SQL_e6f720d3a23e'
    CREATE OR REPLACE FUNCTION public.cc_quality_review_immutable()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      -- Existing account deletion remains possible. Deleting a call, actor or an individual revision cannot erase this history.
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      RAISE EXCEPTION 'Quality review history is immutable';
    END;
    $function$
  JRC_SCHEMA_SQL_e6f720d3a23e

  execute <<~'JRC_SCHEMA_SQL_f52ab01c5562'
    CREATE OR REPLACE FUNCTION public.cc_recording_task_append()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE source_call jrc_contact_center_call_sessions%ROWTYPE;
      source_record telephony_call_records%ROWTYPE;
      source_unit jrc_contact_center_units%ROWTYPE;
    BEGIN
      PERFORM 1 FROM accounts WHERE id = NEW.account_id FOR NO KEY UPDATE;
      IF NOT FOUND THEN RAISE EXCEPTION 'Recording task account unavailable'; END IF;
      SELECT * INTO source_record FROM telephony_call_records WHERE id = NEW.recording_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Recording task source unavailable'; END IF;
      SELECT * INTO source_call FROM jrc_contact_center_call_sessions WHERE id = NEW.call_session_id AND account_id = NEW.account_id;
      IF NOT FOUND OR source_call.external_session_id IS DISTINCT FROM source_record.external_unique_id
        OR source_call.provider IS DISTINCT FROM source_record.provider THEN
        RAISE EXCEPTION 'Recording task exact native origin required';
      END IF;
      SELECT * INTO source_unit FROM jrc_contact_center_units
        WHERE id = source_call.current_unit_id AND account_id = NEW.account_id;
      IF NOT FOUND THEN RAISE EXCEPTION 'Recording task current native unit required'; END IF;
      IF NEW.scope_snapshot ->> 'issuer_company_id' IS DISTINCT FROM source_unit.settings ->> 'issuer_company_id'
        OR NEW.scope_snapshot ->> 'business_unit_id' IS DISTINCT FROM source_unit.settings ->> 'business_unit_id' THEN
        RAISE EXCEPTION 'Recording task native corporate scope mismatch';
      END IF;
      IF NEW.scope_snapshot ->> 'account_id' IS DISTINCT FROM NEW.account_id::text
        OR source_call.current_unit_id IS NULL
        OR NEW.scope_snapshot ->> 'unit_id' IS DISTINCT FROM source_call.current_unit_id::text
        OR NEW.scope_snapshot ->> 'queue_id' IS DISTINCT FROM source_call.current_queue_id::text THEN
        RAISE EXCEPTION 'Recording task native scope snapshot mismatch';
      END IF;
      IF NOT EXISTS (SELECT 1 FROM account_users WHERE id = NEW.actor_account_user_id
        AND account_id = NEW.account_id AND user_id = NEW.created_by_id) THEN
        RAISE EXCEPTION 'Recording task native actor required';
      END IF;
      IF NOT EXISTS (SELECT 1 FROM jrc_projects_tasks t JOIN jrc_projects_projects p ON p.id = t.project_id
        WHERE t.id = NEW.task_id AND t.account_id = NEW.account_id AND p.account_id = NEW.account_id
          AND p.id = NEW.project_id) THEN
        RAISE EXCEPTION 'Recording task exact native target required';
      END IF;
      RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_f52ab01c5562

  execute <<~'JRC_SCHEMA_SQL_54f45dacdae4'
    CREATE OR REPLACE FUNCTION public.cc_recording_task_immutable()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      -- Preserve source/actor/task deletion semantics and history. Only Account's native cascade removes receipts.
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      RAISE EXCEPTION 'Recording task history is immutable';
    END;
    $function$
  JRC_SCHEMA_SQL_54f45dacdae4

  execute <<~'JRC_SCHEMA_SQL_cdc453847636'
    CREATE OR REPLACE FUNCTION public.conversations_before_insert_row_tr()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
        NEW.display_id := nextval('conv_dpid_seq_' || NEW.account_id);
        RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_cdc453847636

  execute <<~'JRC_SCHEMA_SQL_233355fd61f9'
    CREATE OR REPLACE FUNCTION public.jrc_ap_immutable()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN RAISE EXCEPTION 'Approval history is immutable'; END; $function$
  JRC_SCHEMA_SQL_233355fd61f9

  execute <<~'JRC_SCHEMA_SQL_c9613629ed50'
    CREATE OR REPLACE FUNCTION public.jrc_ap_notice_source_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF ROW(NEW.account_id, NEW.source_event_id, NEW.created_at) IS DISTINCT FROM ROW(OLD.account_id, OLD.source_event_id, OLD.created_at) OR (OLD.completed_at IS NOT NULL AND NEW.completed_at IS DISTINCT FROM OLD.completed_at) THEN RAISE EXCEPTION 'Approval notification source and completion are immutable'; END IF; RETURN NEW; END; $function$
  JRC_SCHEMA_SQL_c9613629ed50

  execute <<~'JRC_SCHEMA_SQL_51f239b6f6c6'
    CREATE OR REPLACE FUNCTION public.jrc_ap_request_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP = 'DELETE' THEN RAISE EXCEPTION 'Approval request history cannot be deleted'; END IF;
      IF (to_jsonb(NEW) - ARRAY['state','lock_version','cycle','updated_at']) IS DISTINCT FROM
         (to_jsonb(OLD) - ARRAY['state','lock_version','cycle','updated_at']) THEN
        RAISE EXCEPTION 'Approval snapshot is immutable';
      END IF;
      IF NEW.lock_version <> OLD.lock_version + 1 THEN RAISE EXCEPTION 'Approval version must advance'; END IF;
      IF OLD.state <> 'pending' AND NOT (OLD.state IN ('returned','escalated') AND NEW.state IN ('pending','canceled','stale')) AND
         NOT (OLD.state = 'approved' AND NEW.state = 'stale') THEN
        RAISE EXCEPTION 'Terminal approval cannot be changed';
      END IF;
      RETURN NEW;
    END; $function$
  JRC_SCHEMA_SQL_51f239b6f6c6

  execute <<~'JRC_SCHEMA_SQL_4337e9a6df7e'
    CREATE OR REPLACE FUNCTION public.jrc_bo_document_scan_pin()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      -- ActiveStorage touches its owner after the initial file link. It may
      -- update only this technical timestamp, never the version's evidence.
      IF TG_TABLE_NAME = 'jrc_backoffice_document_versions' AND TG_OP = 'UPDATE'
        AND (to_jsonb(NEW) - 'updated_at') = (to_jsonb(OLD) - 'updated_at') THEN
        RETURN NEW;
      END IF;
      RAISE EXCEPTION 'Document security observations are immutable';
    END;
    $function$
  JRC_SCHEMA_SQL_4337e9a6df7e

  execute <<~'JRC_SCHEMA_SQL_c5674ba17b61'
    CREATE OR REPLACE FUNCTION public.jrc_bo_document_validity_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP = 'UPDATE' AND (
        NEW.expires_on IS DISTINCT FROM OLD.expires_on OR
        NEW.validity_timezone IS DISTINCT FROM OLD.validity_timezone
      ) THEN
        RAISE EXCEPTION 'Document validity is immutable; append a new decision' USING ERRCODE = '23514';
      END IF;
      IF NEW.expires_on IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM pg_timezone_names WHERE name = NEW.validity_timezone
      ) THEN
        RAISE EXCEPTION 'Unknown document validity time zone' USING ERRCODE = '23514';
      END IF;
      RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_c5674ba17b61

  execute <<~'JRC_SCHEMA_SQL_aba51a781779'
    CREATE OR REPLACE FUNCTION public.jrc_bo_dossier_attachment_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF EXISTS (SELECT 1 FROM jrc_backoffice_completion_dossiers WHERE archive_blob_id = NEW.blob_id)
        OR EXISTS (SELECT 1 FROM active_storage_blobs WHERE id = NEW.blob_id
          AND metadata::jsonb ->> 'jrc_backoffice_dossier_archive' = 'true') THEN
        RAISE EXCEPTION 'Sealed archives require the scoped dossier endpoint';
      END IF;
      RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_aba51a781779

  execute <<~'JRC_SCHEMA_SQL_afe4aa4c1056'
    CREATE OR REPLACE FUNCTION public.jrc_bo_dossier_blob_pin()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF EXISTS (SELECT 1 FROM jrc_backoffice_completion_dossiers WHERE archive_blob_id = OLD.id) THEN
        RAISE EXCEPTION 'Sealed archive blobs are immutable';
      END IF;
      IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
      RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_afe4aa4c1056

  execute <<~'JRC_SCHEMA_SQL_1352393d31eb'
    CREATE OR REPLACE FUNCTION public.jrc_bo_dossier_pin()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP <> 'INSERT' THEN
        RAISE EXCEPTION 'Completion dossiers are immutable';
      END IF;
      IF NEW.number < 1 OR NOT EXISTS (
        SELECT 1 FROM jrc_crm_backoffice_requests r JOIN active_storage_blobs b ON b.id = NEW.archive_blob_id
        WHERE r.id = NEW.backoffice_request_id AND r.account_id = NEW.account_id
          AND b.content_type = 'application/gzip' AND b.metadata::jsonb ->> 'jrc_backoffice_dossier_archive' = 'true'
      ) THEN
        RAISE EXCEPTION 'Dossier must preserve its account, request and private archive';
      END IF;
      RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_1352393d31eb

  execute <<~'JRC_SCHEMA_SQL_855aad828892'
    CREATE OR REPLACE FUNCTION public.jrc_bo_private_attachment()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP <> 'INSERT' AND OLD.record_type = 'JrcBackoffice::DocumentVersion' THEN
        RAISE EXCEPTION 'Document version files are immutable';
      END IF;
      IF TG_OP <> 'INSERT' AND OLD.record_type = 'JrcCrm::Contract' AND OLD.name = 'signed_document'
        AND EXISTS (SELECT 1 FROM jrc_backoffice_signature_acceptances WHERE contract_id = OLD.record_id) THEN
        RAISE EXCEPTION 'Accepted signed contract files are immutable';
      END IF;
      IF TG_OP = 'DELETE' THEN
        RETURN OLD;
      END IF;
      IF (EXISTS (SELECT 1 FROM jrc_backoffice_contract_versions WHERE pdf_blob_id = NEW.blob_id)
        OR EXISTS (SELECT 1 FROM jrc_backoffice_document_scans WHERE source_blob_id = NEW.blob_id)
        OR EXISTS (SELECT 1 FROM active_storage_attachments
          WHERE blob_id = NEW.blob_id AND record_type = 'JrcBackoffice::DocumentVersion'))
        AND NOT (NEW.record_type = 'JrcCrm::Contract' AND NEW.name = 'signed_document'
          AND EXISTS (SELECT 1 FROM jrc_backoffice_signature_acceptances
            WHERE contract_id = NEW.record_id AND signed_blob_id = NEW.blob_id)) THEN
        RAISE EXCEPTION 'Private Backoffice files cannot be relinked';
      END IF;
      IF NEW.record_type = 'JrcBackoffice::DocumentVersion' THEN
        PERFORM 1 FROM jrc_backoffice_document_versions WHERE id = NEW.record_id FOR NO KEY UPDATE;
        IF NOT FOUND THEN
          RAISE EXCEPTION 'Document version required';
        END IF;
        IF NEW.name <> 'file' OR EXISTS (SELECT 1 FROM active_storage_attachments
          WHERE record_type = NEW.record_type AND record_id = NEW.record_id) THEN
          RAISE EXCEPTION 'Document versions have one immutable file';
        END IF;
      END IF;
      RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_855aad828892

  execute <<~'JRC_SCHEMA_SQL_bc9be52e48fb'
    CREATE OR REPLACE FUNCTION public.jrc_bo_requirement_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE
      parent_account bigint;
      item jsonb;
      captured jsonb;
    BEGIN
      IF TG_OP IN ('UPDATE', 'DELETE') THEN
        RAISE EXCEPTION 'Backoffice requirement revisions are immutable';
      END IF;
      IF TG_TABLE_NAME = 'jrc_backoffice_requirement_rules' THEN
        IF NOT EXISTS (SELECT 1 FROM account_users WHERE account_id=NEW.account_id AND user_id=NEW.created_by_id)
        THEN RAISE EXCEPTION 'Requirement creator account mismatch'; END IF;
        IF NEW.business_unit_id IS NOT NULL AND NOT EXISTS (
          SELECT 1 FROM jrc_crm_business_units WHERE id=NEW.business_unit_id AND account_id=NEW.account_id
        ) THEN RAISE EXCEPTION 'Requirement unit account mismatch'; END IF;
        IF NEW.product_id IS NOT NULL AND NOT EXISTS (
          SELECT 1 FROM jrc_crm_products WHERE id=NEW.product_id AND account_id=NEW.account_id
        ) THEN RAISE EXCEPTION 'Requirement product account mismatch'; END IF;
      ELSIF TG_TABLE_NAME = 'jrc_backoffice_requirement_plans' THEN
        SELECT account_id INTO parent_account FROM jrc_crm_backoffice_requests WHERE id=NEW.backoffice_request_id;
        IF parent_account IS DISTINCT FROM NEW.account_id THEN RAISE EXCEPTION 'Requirement plan account mismatch'; END IF;
        IF NOT EXISTS (SELECT 1 FROM account_users WHERE account_id=NEW.account_id AND user_id=NEW.created_by_id)
        THEN RAISE EXCEPTION 'Requirement creator account mismatch'; END IF;
        FOR item IN SELECT value FROM jsonb_array_elements(NEW.entries) LOOP
          IF NOT EXISTS (SELECT 1 FROM jrc_backoffice_requirement_rules
              WHERE id=(item->>'rule_id')::bigint AND account_id=NEW.account_id
                AND rule_key=item->>'key' AND version=(item->>'rule_version')::int
                AND definition=item->'definition'
                AND COALESCE(to_jsonb(customer_kind), 'null'::jsonb)=item->'scope'->'customer_kind')
          THEN RAISE EXCEPTION 'Requirement rule snapshot mismatch'; END IF;
        END LOOP;
      ELSE
        SELECT account_id INTO parent_account FROM jrc_backoffice_requirement_plans WHERE id=NEW.requirement_plan_id;
        IF parent_account IS DISTINCT FROM NEW.account_id THEN RAISE EXCEPTION 'Requirement response account mismatch'; END IF;
        IF NOT EXISTS (SELECT 1 FROM account_users WHERE account_id=NEW.account_id AND user_id=NEW.actor_id)
        THEN RAISE EXCEPTION 'Requirement respondent account mismatch'; END IF;
        SELECT value->'definition' INTO captured
          FROM jrc_backoffice_requirement_plans, jsonb_array_elements(entries)
          WHERE id=NEW.requirement_plan_id AND value->>'key'=NEW.requirement_key;
        IF captured IS NULL THEN RAISE EXCEPTION 'Requirement is not in plan'; END IF;
        IF (CASE WHEN captured->>'kind'='conditional' THEN captured->>'requirement_kind' ELSE captured->>'kind' END) = 'information' THEN
          IF NOT (NEW.payload ? 'value') OR (NEW.payload - 'value') <> '{}'::jsonb
          THEN RAISE EXCEPTION 'Invalid information response'; END IF;
        ELSIF (CASE WHEN captured->>'kind'='conditional' THEN captured->>'requirement_kind' ELSE captured->>'kind' END) = 'validation'
            AND captured->>'source'='manual_review' THEN
          IF COALESCE(NEW.payload->>'decision','') NOT IN ('approved','rejected') OR (NEW.payload - 'decision') <> '{}'::jsonb
          THEN RAISE EXCEPTION 'Invalid manual review'; END IF;
        ELSIF (CASE WHEN captured->>'kind'='conditional' THEN captured->>'requirement_kind' ELSE captured->>'kind' END) IN ('consultation','confirmation','human_activity') THEN
          IF jsonb_typeof(NEW.payload->'decision') IS DISTINCT FROM 'string'
             OR jsonb_typeof(NEW.payload->'note') IS DISTINCT FROM 'string'
             OR (NEW.payload - ARRAY['decision','note']) <> '{}'::jsonb
             OR char_length(NEW.payload->>'note') NOT BETWEEN 1 AND 4000
             OR (NEW.payload->>'note') !~ '[^[:space:]]'
             OR ((CASE WHEN captured->>'kind'='conditional' THEN captured->>'requirement_kind' ELSE captured->>'kind' END)='confirmation' AND NEW.payload->>'decision' NOT IN ('confirmed','rejected'))
             OR ((CASE WHEN captured->>'kind'='conditional' THEN captured->>'requirement_kind' ELSE captured->>'kind' END) IN ('consultation','human_activity') AND NEW.payload->>'decision' NOT IN ('completed','rejected'))
          THEN RAISE EXCEPTION 'Invalid explicit human response'; END IF;
          IF NOT (
            COALESCE(captured->'reviewer_ids','[]'::jsonb) @> jsonb_build_array(NEW.actor_id)
            OR EXISTS (
              SELECT 1 FROM team_members m JOIN teams t ON t.id=m.team_id
              WHERE m.user_id=NEW.actor_id AND t.account_id=NEW.account_id
                AND COALESCE(captured->'reviewer_team_ids','[]'::jsonb) @> jsonb_build_array(t.id)
            )
          ) THEN RAISE EXCEPTION 'A configured human reviewer is required'; END IF;
        ELSE RAISE EXCEPTION 'Native evidence cannot be supplied manually'; END IF;
      END IF;
      RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_bc9be52e48fb

  execute <<~'JRC_SCHEMA_SQL_a95c269a4444'
    CREATE OR REPLACE FUNCTION public.jrc_bo_signature_acceptance_pin()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP <> 'INSERT' THEN
        RAISE EXCEPTION 'Signature acceptances are immutable';
      END IF;
      IF NOT EXISTS (
        SELECT 1 FROM jrc_backoffice_signature_artifact_bundles b
        JOIN jrc_backoffice_signature_deliveries d ON d.id = b.delivery_id
        JOIN jrc_crm_contracts c ON c.id = NEW.contract_id AND c.account_id = NEW.account_id
        JOIN jrc_backoffice_document_versions v ON v.id = b.signed_document_id AND v.account_id = NEW.account_id
        JOIN active_storage_attachments a ON a.record_type = 'JrcBackoffice::DocumentVersion'
          AND a.record_id = v.id AND a.name = 'file' AND a.blob_id = NEW.signed_blob_id
        WHERE b.id = NEW.bundle_id AND b.account_id = NEW.account_id
          AND d.contract_id = c.id AND d.account_id = NEW.account_id
      ) THEN
        RAISE EXCEPTION 'Signature acceptance must preserve the exact account, contract and signed file';
      END IF;
      RETURN NEW;
    END;
    $function$
  JRC_SCHEMA_SQL_a95c269a4444

  execute <<~'JRC_SCHEMA_SQL_e8beeb2943d5'
    CREATE OR REPLACE FUNCTION public.jrc_cc_qualification_form_guard_v1()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE parent_account bigint; parent_member bigint; parent_completed timestamp; BEGIN IF TG_OP = 'DELETE' THEN IF EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) AND EXISTS (SELECT 1 FROM jrc_contact_center_qualifications WHERE id = OLD.qualification_id) THEN RAISE EXCEPTION 'jrc_cc_qualification_form_history_immutable'; END IF; RETURN OLD; END IF; SELECT account_id, account_user_id, completed_at INTO parent_account, parent_member, parent_completed FROM jrc_contact_center_qualifications WHERE id = NEW.qualification_id; IF NOT FOUND OR parent_account IS DISTINCT FROM NEW.account_id OR NOT COALESCE(NEW.snapshot ->> 'version' = '1' AND jsonb_typeof(NEW.snapshot -> 'bindings') = 'array' AND jsonb_array_length(NEW.snapshot -> 'bindings') BETWEEN 1 AND 100 AND jsonb_typeof(NEW.snapshot -> 'reason_codes') = 'array' AND jsonb_typeof(NEW.snapshot -> 'origin') = 'object' AND NEW.snapshot #>> '{origin,qualification_id}' = NEW.qualification_id::text AND NEW.snapshot #>> '{origin,account_id}' = NEW.account_id::text AND NEW.snapshot #>> '{origin,account_user_id}' = parent_member::text, false) THEN RAISE EXCEPTION 'jrc_cc_qualification_form_identity'; END IF; IF NEW.unit_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM jrc_contact_center_units WHERE id = NEW.unit_id AND account_id = NEW.account_id) THEN RAISE EXCEPTION 'jrc_cc_qualification_form_unit'; END IF; IF NEW.queue_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM jrc_contact_center_queues WHERE id = NEW.queue_id AND account_id = NEW.account_id AND (NEW.unit_id IS NULL OR unit_id = NEW.unit_id)) THEN RAISE EXCEPTION 'jrc_cc_qualification_form_queue'; END IF; IF TG_OP = 'INSERT' AND parent_completed IS NOT NULL THEN RAISE EXCEPTION 'jrc_cc_qualification_form_already_completed'; END IF; IF TG_OP = 'INSERT' AND NOT EXISTS ( SELECT 1 FROM jrc_contact_center_agent_state_events WHERE account_id = NEW.account_id AND account_user_id = parent_member AND external_event_id = 'qualification:' || NEW.qualification_id::text || ':pending' AND source = 'jrc_conversas' AND state = 'acw' AND metadata -> 'acw_rule_snapshot_v1' = NEW.snapshot -> 'origin' ) THEN RAISE EXCEPTION 'jrc_cc_qualification_form_origin'; END IF; IF TG_OP = 'INSERT' AND NEW.snapshot #>> '{origin,queue_id}' IS NOT NULL AND NEW.queue_id::text IS DISTINCT FROM NEW.snapshot #>> '{origin,queue_id}' THEN RAISE EXCEPTION 'jrc_cc_qualification_form_original_queue'; END IF; IF TG_OP = 'INSERT' AND EXISTS ( SELECT 1 FROM jsonb_array_elements(NEW.snapshot -> 'bindings') AS pin LEFT JOIN jrc_contact_center_acw_form_versions AS v ON v.account_id = NEW.account_id AND v.acw_form_template_id = (pin ->> 'form_id')::bigint AND v.revision = (pin ->> 'revision')::integer AND v.status = 'active' AND v.integrity_sha256 = pin ->> 'integrity_sha256' WHERE v.id IS NULL ) THEN RAISE EXCEPTION 'jrc_cc_qualification_form_version'; END IF; IF TG_OP = 'UPDATE' THEN IF ROW(NEW.account_id, NEW.qualification_id, NEW.unit_id, NEW.queue_id, NEW.snapshot) IS DISTINCT FROM ROW(OLD.account_id, OLD.qualification_id, OLD.unit_id, OLD.queue_id, OLD.snapshot) THEN RAISE EXCEPTION 'jrc_cc_qualification_form_snapshot_immutable'; END IF; IF parent_completed IS NOT NULL AND NEW.answers IS DISTINCT FROM OLD.answers THEN RAISE EXCEPTION 'jrc_cc_qualification_form_answers_sealed'; END IF; END IF; RETURN NEW; END; $function$
  JRC_SCHEMA_SQL_e8beeb2943d5

  execute <<~'JRC_SCHEMA_SQL_eb7630922e3f'
    CREATE OR REPLACE FUNCTION public.jrc_cc_qualification_form_source_guard_v1()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF EXISTS (SELECT 1 FROM jrc_contact_center_qualification_forms WHERE qualification_id = OLD.id) THEN IF ROW(NEW.account_id, NEW.account_user_id, NEW.channel, NEW.call_session_id, NEW.conversation_id, NEW.conversation_cycle) IS DISTINCT FROM ROW(OLD.account_id, OLD.account_user_id, OLD.channel, OLD.call_session_id, OLD.conversation_id, OLD.conversation_cycle) THEN RAISE EXCEPTION 'jrc_cc_qualification_form_source_immutable'; END IF; IF OLD.completed_at IS NOT NULL AND ROW(NEW.completed_at, NEW.reason_code, NEW.outcome_code, NEW.notes, NEW.started_at, NEW.acw_limit_seconds, NEW.duration_seconds) IS DISTINCT FROM ROW(OLD.completed_at, OLD.reason_code, OLD.outcome_code, OLD.notes, OLD.started_at, OLD.acw_limit_seconds, OLD.duration_seconds) THEN RAISE EXCEPTION 'jrc_cc_qualification_form_completion_sealed'; END IF; END IF; RETURN NEW; END; $function$
  JRC_SCHEMA_SQL_eb7630922e3f

  execute <<~'JRC_SCHEMA_SQL_9a7c1bf6b1f5'
    CREATE OR REPLACE FUNCTION public.jrc_connection_event_immutable_guard()
     RETURNS trigger
     LANGUAGE plpgsql
     SET search_path TO 'pg_catalog', 'public'
    AS $function$
    BEGIN
      IF TG_OP = 'DELETE' AND pg_trigger_depth() > 1 AND (
        NOT EXISTS (SELECT 1 FROM public.accounts WHERE id = OLD.account_id) OR
        NOT EXISTS (SELECT 1 FROM public.inboxes WHERE id = OLD.inbox_id)
      ) THEN RETURN OLD;
      ELSIF TG_OP = 'UPDATE' AND pg_trigger_depth() > 1 AND OLD.user_id IS NOT NULL AND NEW.user_id IS NULL AND
        (to_jsonb(NEW) - 'user_id') IS NOT DISTINCT FROM (to_jsonb(OLD) - 'user_id') AND
        NOT EXISTS (SELECT 1 FROM public.users WHERE id = OLD.user_id)
      THEN RETURN NEW;
      END IF;
      RAISE EXCEPTION 'Connection history is append-only' USING ERRCODE = '23514';
    END;
    $function$
  JRC_SCHEMA_SQL_9a7c1bf6b1f5

  execute <<~'JRC_SCHEMA_SQL_0765e8167801'
    CREATE OR REPLACE FUNCTION public.jrc_contract_delivery_source_fence()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE
      legal_columns text[] := ARRAY[
        'account_id', 'contract_number', 'sales_order_id', 'contract_template_id', 'business_unit_id',
        'contract_type', 'starts_on', 'ends_on', 'term_months', 'renewal_type', 'adjustment_index',
        'monthly_cents', 'one_time_cents', 'payment_condition', 'due_day', 'auto_renew',
        'renewal_notice_days', 'renewal_term_months', 'content_override', 'notes', 'contact_id', 'owner_id'
      ];
    BEGIN
      IF ((SELECT jsonb_object_agg(key, value) FROM jsonb_each(to_jsonb(NEW)) WHERE key = ANY(legal_columns))
          IS DISTINCT FROM
          (SELECT jsonb_object_agg(key, value) FROM jsonb_each(to_jsonb(OLD)) WHERE key = ANY(legal_columns))
          OR NEW.lifecycle_metadata->'financials' IS DISTINCT FROM OLD.lifecycle_metadata->'financials'
          OR NEW.lifecycle_metadata->'addenda' IS DISTINCT FROM OLD.lifecycle_metadata->'addenda')
         AND EXISTS (
           SELECT 1 FROM jrc_backoffice_signature_deliveries d
           WHERE d.account_id = OLD.account_id AND d.contract_id = OLD.id
           AND NOT EXISTS (
             SELECT 1 FROM jrc_backoffice_signature_delivery_events e
             WHERE e.account_id = d.account_id AND e.delivery_id = d.id
             AND e.kind IN ('send_rejected', 'sender_blocked', 'canceled_before_send', 'envelope_canceled', 'envelope_declined')
           )
         ) THEN
        RAISE EXCEPTION 'signature_delivery_source_locked' USING ERRCODE = '23514';
      END IF;
      RETURN NEW;
    END
    $function$
  JRC_SCHEMA_SQL_0765e8167801

  execute <<~'JRC_SCHEMA_SQL_25d6dc0c6f17'
    CREATE OR REPLACE FUNCTION public.jrc_contract_version_pin()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN RAISE EXCEPTION 'Contract versions are immutable'; END; $function$
  JRC_SCHEMA_SQL_25d6dc0c6f17

  execute <<~'JRC_SCHEMA_SQL_732bbdea12cf'
    CREATE OR REPLACE FUNCTION public.jrc_effect_contact_control()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF ROW(NEW.account_id, NEW.email, NEW.phone_number, NEW.identifier) IS DISTINCT FROM ROW(OLD.account_id, OLD.email, OLD.phone_number, OLD.identifier) THEN PERFORM id FROM conversations WHERE contact_id = OLD.id ORDER BY id FOR UPDATE; UPDATE conversations SET jrc_effect_control_revision = jrc_effect_control_revision + 1 WHERE contact_id = OLD.id; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_732bbdea12cf

  execute <<~'JRC_SCHEMA_SQL_26428313fb43'
    CREATE OR REPLACE FUNCTION public.jrc_effect_contact_inbox_control()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF ROW(NEW.source_id, NEW.contact_id, NEW.inbox_id) IS DISTINCT FROM ROW(OLD.source_id, OLD.contact_id, OLD.inbox_id) THEN PERFORM id FROM conversations WHERE contact_inbox_id = OLD.id ORDER BY id FOR UPDATE; UPDATE conversations SET jrc_effect_control_revision = jrc_effect_control_revision + 1 WHERE contact_inbox_id = OLD.id; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_26428313fb43

  execute <<~'JRC_SCHEMA_SQL_7db510087a45'
    CREATE OR REPLACE FUNCTION public.jrc_effect_conversation_control()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF ROW(NEW.account_id, NEW.inbox_id, NEW.contact_id, NEW.contact_inbox_id, NEW.assignee_id, NEW.assignee_agent_bot_id, NEW.team_id, NEW.status, NEW.custom_attributes, NEW.cached_label_list) IS DISTINCT FROM ROW(OLD.account_id, OLD.inbox_id, OLD.contact_id, OLD.contact_inbox_id, OLD.assignee_id, OLD.assignee_agent_bot_id, OLD.team_id, OLD.status, OLD.custom_attributes, OLD.cached_label_list) OR NEW.jrc_effect_control_revision IS DISTINCT FROM OLD.jrc_effect_control_revision THEN NEW.jrc_effect_control_revision := OLD.jrc_effect_control_revision + 1; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_7db510087a45

  execute <<~'JRC_SCHEMA_SQL_d32e371e3ffa'
    CREATE OR REPLACE FUNCTION public.jrc_effect_inbox_control()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF ROW(NEW.account_id, NEW.channel_id, NEW.channel_type) IS DISTINCT FROM ROW(OLD.account_id, OLD.channel_id, OLD.channel_type) THEN PERFORM id FROM conversations WHERE inbox_id = OLD.id ORDER BY id FOR UPDATE; UPDATE conversations SET jrc_effect_control_revision = jrc_effect_control_revision + 1 WHERE inbox_id = OLD.id; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_d32e371e3ffa

  execute <<~'JRC_SCHEMA_SQL_4824362638b3'
    CREATE OR REPLACE FUNCTION public.jrc_effect_message_control()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ DECLARE attributes jsonb; BEGIN IF NEW.message_type <> 1 THEN RETURN NEW; END IF; attributes := NEW.content_attributes::jsonb; IF jsonb_typeof(attributes) = 'string' THEN BEGIN attributes := (attributes #>> '{}')::jsonb; EXCEPTION WHEN invalid_text_representation THEN attributes := '{"external_echo":true}'::jsonb; END; END IF; IF NEW.sender_type = 'User' OR COALESCE(attributes->'external_echo', 'null'::jsonb) NOT IN ('null'::jsonb, 'false'::jsonb, '""'::jsonb, '[]'::jsonb, '{}'::jsonb) THEN UPDATE conversations SET jrc_effect_control_revision = jrc_effect_control_revision + 1 WHERE id = NEW.conversation_id; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_4824362638b3

  execute <<~'JRC_SCHEMA_SQL_5ef513db2e3c'
    CREATE OR REPLACE FUNCTION public.jrc_effect_receipt_immutable()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF NEW IS DISTINCT FROM OLD THEN RAISE EXCEPTION 'jrc_effect_receipt_immutable' USING ERRCODE = '23514'; END IF; RETURN NEW; END $function$
  JRC_SCHEMA_SQL_5ef513db2e3c

  execute <<~'JRC_SCHEMA_SQL_7ad66d110289'
    CREATE OR REPLACE FUNCTION public.jrc_history_visibility_revoke()
     RETURNS trigger
     LANGUAGE plpgsql
     SET search_path TO 'pg_catalog', 'public'
    AS $function$
    BEGIN
      IF OLD.record_kind = 'CHAT' AND EXISTS (
        SELECT 1 FROM public.inboxes b JOIN public.accounts a ON a.id=b.account_id
        WHERE b.id=OLD.inbox_id AND a.id=OLD.account_id
      ) THEN
        INSERT INTO public.jrc_broker_history_visibilities(account_id,inbox_id,revision)
        VALUES(OLD.account_id,OLD.inbox_id,1)
        ON CONFLICT(inbox_id) DO UPDATE SET revision=jrc_broker_history_visibilities.revision+1;
      END IF;
      RETURN OLD;
    END;
    $function$
  JRC_SCHEMA_SQL_7ad66d110289

  execute <<~'JRC_SCHEMA_SQL_ae900f5e1338'
    CREATE OR REPLACE FUNCTION public.jrc_human_policy_immutable_guard()
     RETURNS trigger
     LANGUAGE plpgsql
     SET search_path TO 'pg_catalog', 'public'
    AS $function$
    BEGIN
      -- Preserve only the parent-removal actions already defined by the original FKs.
      IF TG_OP = 'DELETE' THEN
        IF pg_trigger_depth() > 1 AND (
          NOT EXISTS (SELECT 1 FROM public.accounts WHERE id = OLD.account_id) OR
          (OLD.inbox_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.inboxes WHERE id = OLD.inbox_id))
        ) THEN
          RETURN OLD;
        END IF;
      ELSIF TG_OP = 'UPDATE' THEN
        IF pg_trigger_depth() > 1 AND OLD.user_id IS NOT NULL AND NEW.user_id IS NULL AND
          (to_jsonb(NEW) - 'user_id') IS NOT DISTINCT FROM (to_jsonb(OLD) - 'user_id') AND
          NOT EXISTS (SELECT 1 FROM public.users WHERE id = OLD.user_id)
        THEN
          RETURN NEW;
        END IF;
      END IF;
      RAISE EXCEPTION 'Human assignment policy history is append-only' USING ERRCODE = '23514';
    END;
    $function$
  JRC_SCHEMA_SQL_ae900f5e1338

  execute <<~'JRC_SCHEMA_SQL_6635904880b1'
    CREATE OR REPLACE FUNCTION public.jrc_migration_event_guard()
     RETURNS trigger
     LANGUAGE plpgsql
     SET search_path TO 'pg_catalog', 'public'
    AS $function$ BEGIN IF TG_OP = 'DELETE' AND pg_trigger_depth() > 1 AND ( NOT EXISTS (SELECT 1 FROM public.accounts WHERE id = OLD.account_id) OR NOT EXISTS (SELECT 1 FROM public.jrc_migration_batches WHERE id = OLD.batch_id) ) THEN RETURN OLD; ELSIF TG_OP = 'UPDATE' AND pg_trigger_depth() > 1 AND OLD.user_id IS NOT NULL AND NEW.user_id IS NULL AND (to_jsonb(NEW) - 'user_id') IS NOT DISTINCT FROM (to_jsonb(OLD) - 'user_id') AND NOT EXISTS (SELECT 1 FROM public.users WHERE id = OLD.user_id) THEN RETURN NEW; END IF; RAISE EXCEPTION 'Migration history is append-only' USING ERRCODE = '23514'; END; $function$
  JRC_SCHEMA_SQL_6635904880b1

  execute <<~'JRC_SCHEMA_SQL_eb63c32829c8'
    CREATE OR REPLACE FUNCTION public.jrc_migration_media_owner_guard()
     RETURNS trigger
     LANGUAGE plpgsql
     SET search_path TO 'pg_catalog', 'public'
    AS $function$ BEGIN IF TG_OP = 'DELETE' AND pg_trigger_depth() > 1 AND NOT EXISTS (SELECT 1 FROM public.jrc_migration_items WHERE id = OLD.item_id AND account_id = OLD.account_id) THEN RETURN OLD; ELSIF TG_OP = 'UPDATE' AND (to_jsonb(NEW) - ARRAY['status','blob_id','claim_token','claimed_at','checked_at','error_code','updated_at', 'absence_verified_at','scan_generation','scan_token','scan_started_at']) IS NOT DISTINCT FROM (to_jsonb(OLD) - ARRAY['status','blob_id','claim_token','claimed_at','checked_at','error_code','updated_at', 'absence_verified_at','scan_generation','scan_token','scan_started_at']) AND (NEW.absence_verified_at IS NOT DISTINCT FROM OLD.absence_verified_at OR (OLD.absence_verified_at IS NULL AND NEW.absence_verified_at IS NOT NULL AND OLD.status = 'verifying' AND NEW.status = 'planned')) AND NEW.scan_generation >= OLD.scan_generation THEN RETURN NEW; END IF; RAISE EXCEPTION 'Migration media ownership is immutable' USING ERRCODE = '23514'; END; $function$
  JRC_SCHEMA_SQL_eb63c32829c8

  execute <<~'JRC_SCHEMA_SQL_c2193a5d0e96'
    CREATE OR REPLACE FUNCTION public.jrc_native_responder_config_fence()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE
      target_bot bigint;
      target_account bigint;
      target_inbox bigint;
      locked_scope record;
    BEGIN
      IF TG_TABLE_NAME = 'agent_bots' THEN
        IF TG_OP = 'UPDATE' AND NEW.outgoing_url IS NOT DISTINCT FROM OLD.outgoing_url
           AND NEW.secret IS NOT DISTINCT FROM OLD.secret AND NEW.bot_type IS NOT DISTINCT FROM OLD.bot_type THEN
          RETURN NEW;
        END IF;
        target_bot := OLD.id;
        FOR locked_scope IN
          SELECT s.* FROM jrc_flow_ownership_scopes s
          WHERE
            (EXISTS(SELECT 1 FROM agent_bot_inboxes b WHERE b.agent_bot_id=target_bot AND b.account_id=s.account_id AND b.inbox_id=s.inbox_id)
             OR EXISTS(SELECT 1 FROM conversations c WHERE c.assignee_agent_bot_id=target_bot AND c.account_id=s.account_id AND c.inbox_id=s.inbox_id))
          ORDER BY s.scope_key FOR UPDATE
        LOOP
          IF locked_scope.state = 'FENCED' THEN
            RAISE EXCEPTION 'JRC_NATIVE_INBOX_FENCED' USING ERRCODE='23514';
          END IF;
        END LOOP;
      ELSIF TG_TABLE_NAME = 'agent_bot_inboxes' THEN
        IF TG_OP = 'UPDATE' AND NEW.agent_bot_id IS NOT DISTINCT FROM OLD.agent_bot_id
           AND NEW.inbox_id IS NOT DISTINCT FROM OLD.inbox_id AND NEW.account_id IS NOT DISTINCT FROM OLD.account_id
           AND NEW.status IS NOT DISTINCT FROM OLD.status THEN RETURN NEW; END IF;
        FOR locked_scope IN
          SELECT s.* FROM jrc_flow_ownership_scopes s
           WHERE ((TG_OP<>'DELETE' AND s.account_id=NEW.account_id AND s.inbox_id=NEW.inbox_id)
                OR (TG_OP<>'INSERT' AND s.account_id=OLD.account_id AND s.inbox_id=OLD.inbox_id))
          ORDER BY s.scope_key FOR UPDATE
        LOOP
          IF locked_scope.state = 'FENCED' THEN
            RAISE EXCEPTION 'JRC_NATIVE_INBOX_FENCED' USING ERRCODE='23514';
          END IF;
        END LOOP;
      ELSIF TG_TABLE_NAME = 'conversations' THEN
        IF NEW.assignee_agent_bot_id IS NULL THEN RETURN NEW; END IF;
        IF TG_OP='UPDATE' AND NEW.assignee_agent_bot_id IS NOT DISTINCT FROM OLD.assignee_agent_bot_id
           AND NEW.account_id IS NOT DISTINCT FROM OLD.account_id AND NEW.inbox_id IS NOT DISTINCT FROM OLD.inbox_id THEN RETURN NEW; END IF;
        FOR locked_scope IN SELECT s.* FROM jrc_flow_ownership_scopes s
          WHERE s.account_id=NEW.account_id AND s.inbox_id=NEW.inbox_id ORDER BY s.scope_key FOR SHARE
        LOOP
          IF locked_scope.state='FENCED' AND NOT EXISTS(SELECT 1 FROM jrc_flow_ownership_epochs e JOIN agent_bots b ON b.id=e.broker_agent_bot_id
                        WHERE e.id=locked_scope.current_epoch_id AND e.scope_id=locked_scope.id AND e.state IN('FENCED','DRAINED')
                          AND e.broker_agent_bot_id=NEW.assignee_agent_bot_id AND e.broker_agent_bot_callback=b.outgoing_url) THEN
            RAISE EXCEPTION 'JRC_NATIVE_INBOX_FENCED' USING ERRCODE='23514';
          END IF;
        END LOOP;
      ELSIF TG_TABLE_NAME = 'inboxes' THEN
        IF NOT NEW.greeting_enabled AND NOT NEW.enable_auto_assignment THEN RETURN NEW; END IF;
        IF TG_OP='UPDATE' AND NEW.greeting_enabled IS NOT DISTINCT FROM OLD.greeting_enabled
           AND NEW.enable_auto_assignment IS NOT DISTINCT FROM OLD.enable_auto_assignment THEN RETURN NEW; END IF;
        FOR locked_scope IN SELECT s.* FROM jrc_flow_ownership_scopes s
          WHERE s.account_id=NEW.account_id AND s.inbox_id=NEW.id ORDER BY s.scope_key FOR UPDATE
        LOOP
          IF locked_scope.state = 'FENCED' THEN
            RAISE EXCEPTION 'JRC_NATIVE_INBOX_FENCED' USING ERRCODE='23514';
          END IF;
        END LOOP;
      END IF;
      IF TG_OP='DELETE' THEN RETURN OLD; ELSE RETURN NEW; END IF;
    END;
    $function$
  JRC_SCHEMA_SQL_c2193a5d0e96

  execute <<~'JRC_SCHEMA_SQL_98757180a316'
    CREATE OR REPLACE FUNCTION public.jrc_nico_preserve_send_fact()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF NEW.actor_id IS DISTINCT FROM OLD.actor_id OR (OLD.message_created_at IS NOT NULL AND (NEW.message_created_at IS DISTINCT FROM OLD.message_created_at OR (NEW.message_id IS NOT NULL AND NEW.message_id IS DISTINCT FROM OLD.message_id))) THEN RAISE EXCEPTION 'NICO send identity and Message creation fact are immutable' USING ERRCODE = '23514'; END IF; RETURN NEW; END; $function$
  JRC_SCHEMA_SQL_98757180a316

  execute <<~'JRC_SCHEMA_SQL_ab8cd4ea7bff'
    CREATE OR REPLACE FUNCTION public.jrc_rel_history_receipt_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE native_group_account integer; native_event jrc_crm_audit_events%ROWTYPE;
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN
        RETURN OLD; -- Keep the existing explicit whole-account lifecycle.
      END IF;
      IF TG_OP <> 'INSERT' THEN
        RAISE EXCEPTION 'Portfolio history receipts are immutable' USING ERRCODE = '23514';
      END IF;
      SELECT account_id INTO native_group_account FROM jrc_relationship_portfolio_groups WHERE id = NEW.portfolio_group_id;
      SELECT * INTO native_event FROM jrc_crm_audit_events WHERE id = NEW.audit_event_id;
      IF native_group_account IS DISTINCT FROM NEW.account_id OR native_event.account_id IS DISTINCT FROM NEW.account_id
         OR native_event.event_type IS DISTINCT FROM 'relationship_updated' THEN
        RAISE EXCEPTION 'Portfolio history scope mismatch' USING ERRCODE = '23514';
      END IF;
      IF NOT ((native_event.resource_type = 'JrcRelationship::PortfolioGroup' AND native_event.resource_id = NEW.portfolio_group_id)
         OR (native_event.resource_type = 'JrcRelationship::Configuration' AND EXISTS (
           SELECT 1 FROM jrc_relationship_configurations WHERE id = native_event.resource_id AND account_id = NEW.account_id
           AND scope_key = 'portfolio:' || NEW.portfolio_group_id::text))) THEN
        RAISE EXCEPTION 'Portfolio history origin mismatch' USING ERRCODE = '23514';
      END IF;
      IF NEW.snapshot ->> 'account_id' IS DISTINCT FROM NEW.account_id::text
         OR NEW.snapshot ->> 'group_id' IS DISTINCT FROM NEW.portfolio_group_id::text
         OR NEW.snapshot ->> 'version' IS DISTINCT FROM '1'
         OR jsonb_typeof(NEW.snapshot -> 'boundaries') IS DISTINCT FROM 'array'
         OR jsonb_typeof(NEW.snapshot -> 'origins') IS DISTINCT FROM 'array'
         OR NEW.snapshot ->> 'resolved' IS DISTINCT FROM 'true' THEN
        RAISE EXCEPTION 'Portfolio history snapshot mismatch' USING ERRCODE = '23514';
      END IF;
      RETURN NEW;
    END; $function$
  JRC_SCHEMA_SQL_ab8cd4ea7bff

  execute <<~'JRC_SCHEMA_SQL_07547109f11b'
    CREATE OR REPLACE FUNCTION public.jrc_rel_history_source_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      IF EXISTS (SELECT 1 FROM jrc_relationship_portfolio_history_receipts WHERE audit_event_id = OLD.id) THEN
        RAISE EXCEPTION 'Captured portfolio audit events are immutable' USING ERRCODE = '23514';
      END IF;
      IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
      RETURN NEW;
    END; $function$
  JRC_SCHEMA_SQL_07547109f11b

  execute <<~'JRC_SCHEMA_SQL_f7a19fecd52c'
    CREATE OR REPLACE FUNCTION public.jrc_rel_management_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP = 'DELETE' THEN
        IF NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
        RAISE EXCEPTION 'Management request retained' USING ERRCODE = '23514';
      END IF;
      IF TG_OP = 'UPDATE' AND
        ((OLD.id,OLD.created_at,OLD.account_id,OLD.requester_id,OLD.assignment_id,OLD.analyst_id,OLD.kind,OLD.reason,OLD.input_digest,OLD.idempotency_key) IS DISTINCT FROM
         (NEW.id,NEW.created_at,NEW.account_id,NEW.requester_id,NEW.assignment_id,NEW.analyst_id,NEW.kind,NEW.reason,NEW.input_digest,NEW.idempotency_key)
         OR (OLD.state='routed' AND to_jsonb(OLD) IS DISTINCT FROM to_jsonb(NEW))) THEN
        RAISE EXCEPTION 'Management request immutable origin or receipt' USING ERRCODE = '23514';
      END IF;
      IF NOT EXISTS (SELECT 1 FROM account_users WHERE account_id=NEW.account_id AND user_id=NEW.requester_id) OR
        (NEW.analyst_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM account_users WHERE account_id=NEW.account_id AND user_id=NEW.analyst_id)) OR
        (NEW.assignment_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM jrc_relationship_assignments WHERE account_id=NEW.account_id AND id=NEW.assignment_id)) OR
        (NEW.batch_review_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM jrc_relationship_batch_reviews WHERE account_id=NEW.account_id AND id=NEW.batch_review_id)) OR
        (NEW.resolution_event_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM jrc_crm_audit_events WHERE account_id=NEW.account_id AND id=NEW.resolution_event_id)) THEN
        RAISE EXCEPTION 'Management request account mismatch' USING ERRCODE='23514';
      END IF;
      RETURN NEW;
    END; $function$
  JRC_SCHEMA_SQL_f7a19fecd52c

  execute <<~'JRC_SCHEMA_SQL_62697fbad032'
    CREATE OR REPLACE FUNCTION public.jrc_rel_retention_assignment_capture()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP = 'DELETE' THEN PERFORM jrc_rel_retention_observe(to_jsonb(OLD), true); RETURN OLD; END IF;
      IF TG_OP = 'UPDATE' AND (OLD.account_id, OLD.company_id, OLD.contact_id) IS DISTINCT FROM (NEW.account_id, NEW.company_id, NEW.contact_id)
        THEN PERFORM jrc_rel_retention_observe(to_jsonb(OLD), true); END IF;
      PERFORM jrc_rel_retention_observe(to_jsonb(NEW), false); RETURN NEW;
    END; $function$
  JRC_SCHEMA_SQL_62697fbad032

  execute <<~'JRC_SCHEMA_SQL_147a26b8b800'
    CREATE OR REPLACE FUNCTION public.jrc_rel_retention_immutable()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    BEGIN
      IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM accounts WHERE id = OLD.account_id) THEN RETURN OLD; END IF;
      RAISE EXCEPTION 'Retention history is immutable' USING ERRCODE = '23514';
    END; $function$
  JRC_SCHEMA_SQL_147a26b8b800

  execute <<~'JRC_SCHEMA_SQL_3cad14097b38'
    CREATE OR REPLACE FUNCTION public.jrc_rel_retention_observe(a jsonb, removed boolean DEFAULT false, baseline boolean DEFAULT false)
     RETURNS void
     LANGUAGE plpgsql
    AS $function$
    DECLARE account_key integer; identity_key text; kind text; master_present boolean; active boolean;
            registered text; groups jsonb; facts jsonb; previous jsonb;
    BEGIN
      account_key := (a->>'account_id')::integer;
      IF NOT EXISTS (SELECT 1 FROM accounts WHERE id = account_key) THEN RETURN; END IF;
      PERFORM pg_advisory_xact_lock(1280528947, account_key);
      IF NOT baseline AND NOT EXISTS (SELECT 1 FROM jrc_relationship_retention_coverages WHERE account_id = account_key) THEN RETURN; END IF;
      IF a->>'company_id' IS NOT NULL THEN
        kind := 'company'; identity_key := 'company:' || (a->>'company_id');
        SELECT true, c.active INTO master_present, active FROM companies c
          WHERE c.account_id = account_key AND c.id = (a->>'company_id')::bigint;
      ELSE
        kind := 'contact'; identity_key := 'contact:' || (a->>'contact_id');
        SELECT true, c.registration_status INTO master_present, registered FROM contacts c
          WHERE c.account_id = account_key AND c.id = (a->>'contact_id')::bigint;
      END IF;
      SELECT COALESCE(jsonb_agg(g.id ORDER BY g.id), '[]'::jsonb) INTO groups
        FROM jrc_relationship_portfolio_groups g
        JOIN jrc_relationship_portfolio_group_assignments l ON l.portfolio_group_id = g.id AND l.account_id = g.account_id
        WHERE l.account_id = account_key AND l.assignment_id = (a->>'id')::bigint AND l.active AND g.status = 'active';
      facts := jsonb_build_object('customer_key', identity_key, 'customer_type', kind,
        'source_present', COALESCE(master_present, false) AND NOT removed,
        'status', CASE WHEN removed THEN 'inactive' ELSE a->>'status' END,
        'master_active', active, 'registration_status', registered,
        'owner_id', a->'owner_id', 'team_id', a->'team_id', 'business_unit_id', a->'business_unit_id',
        'assignment_id', (a->>'id')::bigint, 'portfolio_ids', groups);
      SELECT s.facts INTO previous FROM jrc_relationship_retention_states s
        WHERE s.account_id = account_key AND s.customer_key = identity_key ORDER BY s.observed_at DESC, s.id DESC LIMIT 1;
      IF previous IS NOT DISTINCT FROM facts THEN RETURN; END IF;
      INSERT INTO jrc_relationship_retention_states(account_id, customer_key, assignment_id, owner_id, team_id, business_unit_id, facts, observed_at)
        VALUES(account_key, identity_key, (a->>'id')::bigint, (a->>'owner_id')::bigint, (a->>'team_id')::bigint,
               (a->>'business_unit_id')::bigint, facts, timezone('UTC', clock_timestamp()));
    END; $function$
  JRC_SCHEMA_SQL_3cad14097b38

  execute <<~'JRC_SCHEMA_SQL_8acd01517b80'
    CREATE OR REPLACE FUNCTION public.jrc_rel_retention_source_capture()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$
    DECLARE source jsonb; row_data record; linked bigint;
    BEGIN
      source := CASE WHEN TG_OP = 'DELETE' THEN to_jsonb(OLD) ELSE to_jsonb(NEW) END;
      IF TG_TABLE_NAME = 'companies' THEN
        FOR row_data IN SELECT * FROM jrc_relationship_assignments WHERE account_id = (source->>'account_id')::integer
          AND company_id = (source->>'id')::bigint LOOP PERFORM jrc_rel_retention_observe(to_jsonb(row_data), false); END LOOP;
      ELSIF TG_TABLE_NAME = 'contacts' THEN
        FOR row_data IN SELECT * FROM jrc_relationship_assignments WHERE account_id = (source->>'account_id')::integer
          AND contact_id = (source->>'id')::bigint LOOP PERFORM jrc_rel_retention_observe(to_jsonb(row_data), false); END LOOP;
      ELSIF TG_TABLE_NAME = 'jrc_relationship_portfolio_groups' THEN
        FOR row_data IN SELECT a.* FROM jrc_relationship_assignments a JOIN jrc_relationship_portfolio_group_assignments l
          ON l.assignment_id = a.id AND l.account_id = a.account_id WHERE l.portfolio_group_id = (source->>'id')::bigint
          AND a.account_id = (source->>'account_id')::integer LOOP PERFORM jrc_rel_retention_observe(to_jsonb(row_data), false); END LOOP;
      ELSE
        linked := (source->>'assignment_id')::bigint;
        FOR row_data IN SELECT * FROM jrc_relationship_assignments WHERE account_id = (source->>'account_id')::integer
          AND id = linked LOOP PERFORM jrc_rel_retention_observe(to_jsonb(row_data), false); END LOOP;
        IF TG_OP = 'UPDATE' AND OLD.assignment_id IS DISTINCT FROM NEW.assignment_id THEN
          FOR row_data IN SELECT * FROM jrc_relationship_assignments WHERE account_id = OLD.account_id
            AND id = OLD.assignment_id LOOP PERFORM jrc_rel_retention_observe(to_jsonb(row_data), false); END LOOP;
        END IF;
      END IF;
      IF TG_OP = 'DELETE' THEN RETURN OLD; END IF; RETURN NEW;
    END; $function$
  JRC_SCHEMA_SQL_8acd01517b80

  execute <<~'JRC_SCHEMA_SQL_a5fe242bff3b'
    CREATE OR REPLACE FUNCTION public.jrc_signature_connection_pin()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF TG_OP = 'DELETE' OR (to_jsonb(NEW) - ARRAY['authorization_checked_at','connect_checked_at','updated_at']) IS DISTINCT FROM (to_jsonb(OLD) - ARRAY['authorization_checked_at','connect_checked_at','updated_at']) THEN RAISE EXCEPTION 'Signature connection snapshots are immutable'; END IF; RETURN NEW; END; $function$
  JRC_SCHEMA_SQL_a5fe242bff3b

  execute <<~'JRC_SCHEMA_SQL_abc9df016378'
    CREATE OR REPLACE FUNCTION public.rel_batch_item_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF OLD.company_id IS NULL THEN IF OLD.state<>'pending' OR NEW.state NOT IN ('applied','failed','canceled') OR (to_jsonb(NEW)-ARRAY['state','receipt','error_code','updated_at']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['state','receipt','error_code','updated_at']) THEN RAISE EXCEPTION 'Batch receipt is immutable'; END IF; RETURN NEW; END IF; IF OLD.state<>'pending' OR NEW.state NOT IN ('applied','failed','canceled') OR (to_jsonb(NEW)-ARRAY['state','receipt','error_code','updated_at','assignment_id']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['state','receipt','error_code','updated_at','assignment_id']) THEN RAISE EXCEPTION 'Master batch receipt is immutable'; END IF; IF NEW.state='applied' AND ( NEW.assignment_id IS NULL OR NEW.receipt->>'operation' IS DISTINCT FROM 'master_allocation' OR NEW.receipt->>'company_id' IS DISTINCT FROM NEW.company_id::text OR NEW.receipt->>'assignment_id' IS DISTINCT FROM NEW.assignment_id::text OR NOT EXISTS (SELECT 1 FROM jrc_relationship_assignments a WHERE a.id=NEW.assignment_id AND a.account_id=NEW.account_id AND a.company_id=NEW.company_id) ) THEN RAISE EXCEPTION 'Master batch receipt must identify its exact native company allocation'; END IF; RETURN NEW; END; $function$
  JRC_SCHEMA_SQL_abc9df016378

  execute <<~'JRC_SCHEMA_SQL_36d84425ef63'
    CREATE OR REPLACE FUNCTION public.rel_batch_master_insert_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF NEW.company_id IS NOT NULL AND (NEW.state<>'pending' OR NEW.assignment_id IS NOT NULL OR NOT EXISTS ( SELECT 1 FROM jrc_relationship_batch_reviews r WHERE r.id=NEW.batch_review_id AND r.account_id=NEW.account_id AND r.inputs->>'operation'='master_allocation' )) THEN RAISE EXCEPTION 'Master allocation subject requires a pending native master review'; END IF; RETURN NEW; END; $function$
  JRC_SCHEMA_SQL_36d84425ef63

  execute <<~'JRC_SCHEMA_SQL_d9371cb3bd39'
    CREATE OR REPLACE FUNCTION public.rel_batch_review_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF (to_jsonb(NEW)-ARRAY['state','revision','updated_at']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['state','revision','updated_at']) OR NEW.revision<>OLD.revision+1 OR OLD.state IN ('completed','canceled','attention') OR (OLD.state='previewed' AND NEW.state NOT IN ('running','canceled')) THEN RAISE EXCEPTION 'Reviewed batch snapshot is immutable'; END IF; RETURN NEW; END; $function$
  JRC_SCHEMA_SQL_d9371cb3bd39

  execute <<~'JRC_SCHEMA_SQL_48643769fbc8'
    CREATE OR REPLACE FUNCTION public.rel_cadence_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF (to_jsonb(NEW)-ARRAY['state','revision','stop_reason','updated_at']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['state','revision','stop_reason','updated_at']) OR NEW.revision<>OLD.revision+1 OR OLD.state<>'active' THEN RAISE EXCEPTION 'Cadence snapshot is immutable'; END IF; RETURN NEW; END; $function$
  JRC_SCHEMA_SQL_48643769fbc8

  execute <<~'JRC_SCHEMA_SQL_ee4ec1126704'
    CREATE OR REPLACE FUNCTION public.rel_cadence_step_guard()
     RETURNS trigger
     LANGUAGE plpgsql
    AS $function$ BEGIN IF (to_jsonb(NEW)-ARRAY['state','receipt','updated_at']) IS DISTINCT FROM (to_jsonb(OLD)-ARRAY['state','receipt','updated_at']) OR OLD.state<>'pending' OR NEW.state='pending' THEN RAISE EXCEPTION 'Cadence receipt is immutable'; END IF; RETURN NEW; END; $function$
  JRC_SCHEMA_SQL_ee4ec1126704

  execute <<~'JRC_SCHEMA_SQL_bf775143b16f'
    CREATE TRIGGER accounts_after_insert_row_tr AFTER INSERT ON accounts FOR EACH ROW EXECUTE FUNCTION accounts_after_insert_row_tr();
  JRC_SCHEMA_SQL_bf775143b16f

  execute <<~'JRC_SCHEMA_SQL_f39569df0429'
    CREATE TRIGGER camp_dpid_before_insert AFTER INSERT ON accounts FOR EACH ROW EXECUTE FUNCTION camp_dpid_before_insert();
  JRC_SCHEMA_SQL_f39569df0429

  execute <<~'JRC_SCHEMA_SQL_3a9f5cdfcd90'
    CREATE TRIGGER cc_ending_action_scope_account_created AFTER INSERT ON accounts FOR EACH ROW EXECUTE FUNCTION cc_ending_action_scope_account_created();
  JRC_SCHEMA_SQL_3a9f5cdfcd90

  execute <<~'JRC_SCHEMA_SQL_89a2cbdfb92a'
    CREATE TRIGGER cc_institutional_audio_attachment_guard BEFORE INSERT OR UPDATE ON active_storage_attachments FOR EACH ROW EXECUTE FUNCTION cc_institutional_audio_attachment_guard();
  JRC_SCHEMA_SQL_89a2cbdfb92a

  execute <<~'JRC_SCHEMA_SQL_9bb5f47a2a78'
    CREATE TRIGGER jrc_bo_dossier_attachment_guard BEFORE INSERT OR UPDATE ON active_storage_attachments FOR EACH ROW EXECUTE FUNCTION jrc_bo_dossier_attachment_guard();
  JRC_SCHEMA_SQL_9bb5f47a2a78

  execute <<~'JRC_SCHEMA_SQL_b843a3e990c8'
    CREATE TRIGGER jrc_bo_private_attachment BEFORE INSERT OR DELETE OR UPDATE ON active_storage_attachments FOR EACH ROW EXECUTE FUNCTION jrc_bo_private_attachment();
  JRC_SCHEMA_SQL_b843a3e990c8

  execute <<~'JRC_SCHEMA_SQL_bf3f64cc54f7'
    CREATE TRIGGER cc_institutional_audio_blob_guard BEFORE DELETE OR UPDATE ON active_storage_blobs FOR EACH ROW EXECUTE FUNCTION cc_institutional_audio_blob_guard();
  JRC_SCHEMA_SQL_bf3f64cc54f7

  execute <<~'JRC_SCHEMA_SQL_e55acb627278'
    CREATE TRIGGER jrc_bo_dossier_blob_pin BEFORE DELETE OR UPDATE ON active_storage_blobs FOR EACH ROW EXECUTE FUNCTION jrc_bo_dossier_blob_pin();
  JRC_SCHEMA_SQL_e55acb627278

  execute <<~'JRC_SCHEMA_SQL_3b8f5d2adf1e'
    CREATE TRIGGER jrc_native_agent_bot_inbox_fence BEFORE INSERT OR DELETE OR UPDATE ON agent_bot_inboxes FOR EACH ROW EXECUTE FUNCTION jrc_native_responder_config_fence();
  JRC_SCHEMA_SQL_3b8f5d2adf1e

  execute <<~'JRC_SCHEMA_SQL_db299282cd88'
    CREATE TRIGGER jrc_native_agent_bot_fence BEFORE DELETE OR UPDATE ON agent_bots FOR EACH ROW EXECUTE FUNCTION jrc_native_responder_config_fence();
  JRC_SCHEMA_SQL_db299282cd88

  execute <<~'JRC_SCHEMA_SQL_06360109065e'
    CREATE TRIGGER campaigns_before_insert_row_tr BEFORE INSERT ON campaigns FOR EACH ROW EXECUTE FUNCTION campaigns_before_insert_row_tr();
  JRC_SCHEMA_SQL_06360109065e

  execute <<~'JRC_SCHEMA_SQL_019208ce4b51'
    CREATE TRIGGER cc_ending_action_issuer_scope_changed AFTER UPDATE OF active, relationship_type, account_id ON companies FOR EACH ROW EXECUTE FUNCTION cc_ending_action_corporate_scope_changed();
  JRC_SCHEMA_SQL_019208ce4b51

  execute <<~'JRC_SCHEMA_SQL_70b4ae9f18ce'
    CREATE TRIGGER cc_ending_action_issuer_scope_deleted AFTER DELETE ON companies FOR EACH ROW EXECUTE FUNCTION cc_ending_action_corporate_scope_changed();
  JRC_SCHEMA_SQL_70b4ae9f18ce

  execute <<~'JRC_SCHEMA_SQL_b67a6f873a55'
    CREATE TRIGGER rel_retention_company_capture AFTER DELETE OR UPDATE OF active ON companies FOR EACH ROW EXECUTE FUNCTION jrc_rel_retention_source_capture();
  JRC_SCHEMA_SQL_b67a6f873a55

  execute <<~'JRC_SCHEMA_SQL_70a82d62aefd'
    CREATE TRIGGER jrc_effect_contact_inbox_control BEFORE UPDATE ON contact_inboxes FOR EACH ROW EXECUTE FUNCTION jrc_effect_contact_inbox_control();
  JRC_SCHEMA_SQL_70a82d62aefd

  execute <<~'JRC_SCHEMA_SQL_efb7b3c83074'
    CREATE TRIGGER jrc_effect_contact_control BEFORE UPDATE ON contacts FOR EACH ROW EXECUTE FUNCTION jrc_effect_contact_control();
  JRC_SCHEMA_SQL_efb7b3c83074

  execute <<~'JRC_SCHEMA_SQL_7f96b467338c'
    CREATE TRIGGER rel_retention_contact_capture AFTER DELETE OR UPDATE OF registration_status ON contacts FOR EACH ROW EXECUTE FUNCTION jrc_rel_retention_source_capture();
  JRC_SCHEMA_SQL_7f96b467338c

  execute <<~'JRC_SCHEMA_SQL_1e88bbf38162'
    CREATE TRIGGER conversations_before_insert_row_tr BEFORE INSERT ON conversations FOR EACH ROW EXECUTE FUNCTION conversations_before_insert_row_tr();
  JRC_SCHEMA_SQL_1e88bbf38162

  execute <<~'JRC_SCHEMA_SQL_0ce5710c4241'
    CREATE TRIGGER jrc_effect_conversation_control BEFORE UPDATE ON conversations FOR EACH ROW EXECUTE FUNCTION jrc_effect_conversation_control();
  JRC_SCHEMA_SQL_0ce5710c4241

  execute <<~'JRC_SCHEMA_SQL_927dc96c091b'
    CREATE TRIGGER jrc_native_conversation_bot_fence BEFORE INSERT OR UPDATE ON conversations FOR EACH ROW EXECUTE FUNCTION jrc_native_responder_config_fence();
  JRC_SCHEMA_SQL_927dc96c091b

  execute <<~'JRC_SCHEMA_SQL_e8e0dc16dd04'
    CREATE TRIGGER jrc_effect_inbox_control BEFORE UPDATE ON inboxes FOR EACH ROW EXECUTE FUNCTION jrc_effect_inbox_control();
  JRC_SCHEMA_SQL_e8e0dc16dd04

  execute <<~'JRC_SCHEMA_SQL_3284d4d6fdd9'
    CREATE TRIGGER jrc_native_inbox_policy_fence BEFORE INSERT OR UPDATE ON inboxes FOR EACH ROW EXECUTE FUNCTION jrc_native_responder_config_fence();
  JRC_SCHEMA_SQL_3284d4d6fdd9

  execute <<~'JRC_SCHEMA_SQL_fe5eca4f04e4'
    CREATE TRIGGER jrc_ap_immutable BEFORE DELETE OR UPDATE ON jrc_approvals_audit_events FOR EACH ROW EXECUTE FUNCTION jrc_ap_immutable();
  JRC_SCHEMA_SQL_fe5eca4f04e4

  execute <<~'JRC_SCHEMA_SQL_d9f4290e72ac'
    CREATE TRIGGER jrc_ap_immutable BEFORE DELETE OR UPDATE ON jrc_approvals_decisions FOR EACH ROW EXECUTE FUNCTION jrc_ap_immutable();
  JRC_SCHEMA_SQL_d9f4290e72ac

  execute <<~'JRC_SCHEMA_SQL_7c8aa86d3a47'
    CREATE TRIGGER jrc_ap_notice_source_guard BEFORE UPDATE ON jrc_approvals_notification_outboxes FOR EACH ROW EXECUTE FUNCTION jrc_ap_notice_source_guard();
  JRC_SCHEMA_SQL_7c8aa86d3a47

  execute <<~'JRC_SCHEMA_SQL_3ce820c2d1b3'
    CREATE TRIGGER jrc_ap_immutable BEFORE DELETE OR UPDATE ON jrc_approvals_policy_versions FOR EACH ROW EXECUTE FUNCTION jrc_ap_immutable();
  JRC_SCHEMA_SQL_3ce820c2d1b3

  execute <<~'JRC_SCHEMA_SQL_a9a593e95eda'
    CREATE TRIGGER jrc_ap_request_guard BEFORE DELETE OR UPDATE ON jrc_approvals_requests FOR EACH ROW EXECUTE FUNCTION jrc_ap_request_guard();
  JRC_SCHEMA_SQL_a9a593e95eda

  execute <<~'JRC_SCHEMA_SQL_428a8c7973b5'
    CREATE TRIGGER jrc_authority_proposal_pin BEFORE DELETE OR UPDATE ON jrc_backoffice_authority_proposals FOR EACH ROW EXECUTE FUNCTION jrc_contract_version_pin();
  JRC_SCHEMA_SQL_428a8c7973b5

  execute <<~'JRC_SCHEMA_SQL_d9a5172ab451'
    CREATE TRIGGER jrc_bo_dossier_pin BEFORE INSERT OR DELETE OR UPDATE ON jrc_backoffice_completion_dossiers FOR EACH ROW EXECUTE FUNCTION jrc_bo_dossier_pin();
  JRC_SCHEMA_SQL_d9a5172ab451

  execute <<~'JRC_SCHEMA_SQL_ced701519db3'
    CREATE TRIGGER jrc_contract_version_pin BEFORE DELETE OR UPDATE ON jrc_backoffice_contract_versions FOR EACH ROW EXECUTE FUNCTION jrc_contract_version_pin();
  JRC_SCHEMA_SQL_ced701519db3

  execute <<~'JRC_SCHEMA_SQL_59a600bc3dc4'
    CREATE TRIGGER jrc_bo_document_validity_guard BEFORE INSERT OR UPDATE OF expires_on, validity_timezone ON jrc_backoffice_document_decisions FOR EACH ROW EXECUTE FUNCTION jrc_bo_document_validity_guard();
  JRC_SCHEMA_SQL_59a600bc3dc4

  execute <<~'JRC_SCHEMA_SQL_33adea1f3970'
    CREATE TRIGGER jrc_bo_document_scan_pin BEFORE DELETE OR UPDATE ON jrc_backoffice_document_scans FOR EACH ROW EXECUTE FUNCTION jrc_bo_document_scan_pin();
  JRC_SCHEMA_SQL_33adea1f3970

  execute <<~'JRC_SCHEMA_SQL_1d29d7a0dc08'
    CREATE TRIGGER jrc_bo_document_version_pin BEFORE DELETE OR UPDATE ON jrc_backoffice_document_versions FOR EACH ROW EXECUTE FUNCTION jrc_bo_document_scan_pin();
  JRC_SCHEMA_SQL_1d29d7a0dc08

  execute <<~'JRC_SCHEMA_SQL_631ac5a251d7'
    CREATE TRIGGER jrc_bo_req_plans_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_backoffice_requirement_plans FOR EACH ROW EXECUTE FUNCTION jrc_bo_requirement_guard();
  JRC_SCHEMA_SQL_631ac5a251d7

  execute <<~'JRC_SCHEMA_SQL_768659446057'
    CREATE TRIGGER jrc_bo_req_responses_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_backoffice_requirement_responses FOR EACH ROW EXECUTE FUNCTION jrc_bo_requirement_guard();
  JRC_SCHEMA_SQL_768659446057

  execute <<~'JRC_SCHEMA_SQL_575427e1aa6b'
    CREATE TRIGGER jrc_bo_req_rules_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_backoffice_requirement_rules FOR EACH ROW EXECUTE FUNCTION jrc_bo_requirement_guard();
  JRC_SCHEMA_SQL_575427e1aa6b

  execute <<~'JRC_SCHEMA_SQL_7b903fc4ea96'
    CREATE TRIGGER jrc_bo_signature_acceptance_pin BEFORE INSERT OR DELETE OR UPDATE ON jrc_backoffice_signature_acceptances FOR EACH ROW EXECUTE FUNCTION jrc_bo_signature_acceptance_pin();
  JRC_SCHEMA_SQL_7b903fc4ea96

  execute <<~'JRC_SCHEMA_SQL_37a866c4a59d'
    CREATE TRIGGER jrc_signature_connection_pin BEFORE DELETE OR UPDATE ON jrc_backoffice_signature_connections FOR EACH ROW EXECUTE FUNCTION jrc_signature_connection_pin();
  JRC_SCHEMA_SQL_37a866c4a59d

  execute <<~'JRC_SCHEMA_SQL_f9c3a75a4bf5'
    CREATE TRIGGER jrc_signature_deliveries_pin BEFORE DELETE OR UPDATE ON jrc_backoffice_signature_deliveries FOR EACH ROW EXECUTE FUNCTION jrc_contract_version_pin();
  JRC_SCHEMA_SQL_f9c3a75a4bf5

  execute <<~'JRC_SCHEMA_SQL_1390707fe8c3'
    CREATE TRIGGER jrc_signature_delivery_events_pin BEFORE DELETE OR UPDATE ON jrc_backoffice_signature_delivery_events FOR EACH ROW EXECUTE FUNCTION jrc_contract_version_pin();
  JRC_SCHEMA_SQL_1390707fe8c3

  execute <<~'JRC_SCHEMA_SQL_3ee03d5826c7'
    CREATE TRIGGER jrc_signer_roster_pin BEFORE DELETE OR UPDATE ON jrc_backoffice_signer_rosters FOR EACH ROW EXECUTE FUNCTION jrc_contract_version_pin();
  JRC_SCHEMA_SQL_3ee03d5826c7

  execute <<~'JRC_SCHEMA_SQL_2ce7f4f547fa'
    CREATE TRIGGER jrc_connection_event_immutable_rows BEFORE DELETE OR UPDATE ON jrc_broker_connection_events FOR EACH ROW EXECUTE FUNCTION jrc_connection_event_immutable_guard();
  JRC_SCHEMA_SQL_2ce7f4f547fa

  execute <<~'JRC_SCHEMA_SQL_aeac535f8e23'
    CREATE TRIGGER jrc_connection_event_immutable_truncate BEFORE TRUNCATE ON jrc_broker_connection_events FOR EACH STATEMENT EXECUTE FUNCTION jrc_connection_event_immutable_guard();
  JRC_SCHEMA_SQL_aeac535f8e23

  execute <<~'JRC_SCHEMA_SQL_6f3efd2cc93b'
    CREATE TRIGGER jrc_history_visibility_revoke AFTER DELETE ON jrc_broker_history_receipts FOR EACH ROW EXECUTE FUNCTION jrc_history_visibility_revoke();
  JRC_SCHEMA_SQL_6f3efd2cc93b

  execute <<~'JRC_SCHEMA_SQL_2aeb47e9f7c1'
    CREATE CONSTRAINT TRIGGER cc_acw_form_first_version_guard AFTER INSERT ON jrc_contact_center_acw_form_templates DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION cc_acw_form_first_version_guard();
  JRC_SCHEMA_SQL_2aeb47e9f7c1

  execute <<~'JRC_SCHEMA_SQL_8fa2d23146e8'
    CREATE TRIGGER cc_acw_form_template_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_acw_form_templates FOR EACH ROW EXECUTE FUNCTION cc_acw_form_template_guard();
  JRC_SCHEMA_SQL_8fa2d23146e8

  execute <<~'JRC_SCHEMA_SQL_c5e813fb519a'
    CREATE TRIGGER cc_acw_form_version_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_acw_form_versions FOR EACH ROW EXECUTE FUNCTION cc_acw_form_version_guard();
  JRC_SCHEMA_SQL_c5e813fb519a

  execute <<~'JRC_SCHEMA_SQL_db6022fbc8b2'
    CREATE TRIGGER cc_ending_action_pending_origin AFTER INSERT ON jrc_contact_center_agent_state_events FOR EACH ROW EXECUTE FUNCTION cc_ending_action_capture_pending();
  JRC_SCHEMA_SQL_db6022fbc8b2

  execute <<~'JRC_SCHEMA_SQL_e3b7a73e34b8'
    CREATE TRIGGER cc_ending_reason_origin_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_agent_state_events FOR EACH ROW EXECUTE FUNCTION cc_ending_reason_origin_guard();
  JRC_SCHEMA_SQL_e3b7a73e34b8

  execute <<~'JRC_SCHEMA_SQL_55b891e06824'
    CREATE TRIGGER cc_institutional_audio_asset_guard BEFORE UPDATE ON jrc_contact_center_audio_assets FOR EACH ROW EXECUTE FUNCTION cc_institutional_audio_asset_guard();
  JRC_SCHEMA_SQL_55b891e06824

  execute <<~'JRC_SCHEMA_SQL_5633584ad8cb'
    CREATE TRIGGER cc_audio_catalog_retirement_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_audio_catalog_retirements FOR EACH ROW EXECUTE FUNCTION cc_audio_catalog_retirement_guard();
  JRC_SCHEMA_SQL_5633584ad8cb

  execute <<~'JRC_SCHEMA_SQL_2ab18cf0c3b1'
    CREATE TRIGGER cc_institutional_audio_inspection_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_audio_inspections FOR EACH ROW EXECUTE FUNCTION cc_institutional_audio_inspection_guard();
  JRC_SCHEMA_SQL_2ab18cf0c3b1

  execute <<~'JRC_SCHEMA_SQL_52412984e0e6'
    CREATE TRIGGER cc_audio_synthesis_request_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_audio_synthesis_requests FOR EACH ROW EXECUTE FUNCTION cc_audio_synthesis_request_guard();
  JRC_SCHEMA_SQL_52412984e0e6

  execute <<~'JRC_SCHEMA_SQL_18e34a379fd0'
    CREATE TRIGGER cc_audio_synthesis_version_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_audio_synthesis_versions FOR EACH ROW EXECUTE FUNCTION cc_audio_synthesis_version_guard();
  JRC_SCHEMA_SQL_18e34a379fd0

  execute <<~'JRC_SCHEMA_SQL_54db01d8fcc2'
    CREATE TRIGGER cc_audio_catalog_version_guard BEFORE INSERT ON jrc_contact_center_audio_versions FOR EACH ROW EXECUTE FUNCTION cc_audio_catalog_version_guard();
  JRC_SCHEMA_SQL_54db01d8fcc2

  execute <<~'JRC_SCHEMA_SQL_6c3d6c71dff2'
    CREATE CONSTRAINT TRIGGER cc_audio_synthesis_origin_required AFTER INSERT ON jrc_contact_center_audio_versions DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION cc_audio_synthesis_origin_required();
  JRC_SCHEMA_SQL_6c3d6c71dff2

  execute <<~'JRC_SCHEMA_SQL_90df8b9c7732'
    CREATE TRIGGER cc_institutional_audio_version_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_audio_versions FOR EACH ROW EXECUTE FUNCTION cc_institutional_audio_version_guard();
  JRC_SCHEMA_SQL_90df8b9c7732

  execute <<~'JRC_SCHEMA_SQL_7139608c1859'
    CREATE TRIGGER cc_ending_action_leg_capture BEFORE INSERT OR UPDATE ON jrc_contact_center_call_legs FOR EACH ROW EXECUTE FUNCTION cc_ending_action_leg_guard();
  JRC_SCHEMA_SQL_7139608c1859

  execute <<~'JRC_SCHEMA_SQL_fdfbd8e2482c'
    CREATE TRIGGER cc_ending_reason_call_guard BEFORE INSERT OR UPDATE ON jrc_contact_center_call_sessions FOR EACH ROW EXECUTE FUNCTION cc_ending_reason_call_guard();
  JRC_SCHEMA_SQL_fdfbd8e2482c

  execute <<~'JRC_SCHEMA_SQL_400ba51a7922'
    CREATE TRIGGER cc_deferred_pause_request_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_deferred_pause_requests FOR EACH ROW EXECUTE FUNCTION cc_deferred_pause_request_guard();
  JRC_SCHEMA_SQL_400ba51a7922

  execute <<~'JRC_SCHEMA_SQL_77c203668e1f'
    CREATE TRIGGER cc_ending_attempt_outcome_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_action_attempt_outcomes FOR EACH ROW EXECUTE FUNCTION cc_ending_attempt_outcome_guard();
  JRC_SCHEMA_SQL_77c203668e1f

  execute <<~'JRC_SCHEMA_SQL_816e80000ba3'
    CREATE TRIGGER cc_ending_attempt_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_action_attempts FOR EACH ROW EXECUTE FUNCTION cc_ending_attempt_guard();
  JRC_SCHEMA_SQL_816e80000ba3

  execute <<~'JRC_SCHEMA_SQL_d8a3adad09cc'
    CREATE TRIGGER cc_ending_action_completion_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_action_completions FOR EACH ROW EXECUTE FUNCTION cc_ending_action_completion_guard();
  JRC_SCHEMA_SQL_d8a3adad09cc

  execute <<~'JRC_SCHEMA_SQL_b2d350d0afd6'
    CREATE TRIGGER cc_ending_execution_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_action_executions FOR EACH ROW EXECUTE FUNCTION cc_ending_execution_guard();
  JRC_SCHEMA_SQL_b2d350d0afd6

  execute <<~'JRC_SCHEMA_SQL_861a7dafa0b7'
    CREATE TRIGGER cc_ending_action_origin_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_action_origins FOR EACH ROW EXECUTE FUNCTION cc_ending_action_origin_guard();
  JRC_SCHEMA_SQL_861a7dafa0b7

  execute <<~'JRC_SCHEMA_SQL_dc4a998297a5'
    CREATE TRIGGER cc_ending_action_queue_scope_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_action_queue_scopes FOR EACH ROW EXECUTE FUNCTION cc_ending_action_queue_scope_guard();
  JRC_SCHEMA_SQL_dc4a998297a5

  execute <<~'JRC_SCHEMA_SQL_9f189850c537'
    CREATE TRIGGER cc_ending_action_readiness_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_action_readinesses FOR EACH ROW EXECUTE FUNCTION cc_ending_action_readiness_guard();
  JRC_SCHEMA_SQL_9f189850c537

  execute <<~'JRC_SCHEMA_SQL_f1d9b58562ff'
    CREATE TRIGGER cc_ending_action_version_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_action_versions FOR EACH ROW EXECUTE FUNCTION cc_ending_action_version_guard();
  JRC_SCHEMA_SQL_f1d9b58562ff

  execute <<~'JRC_SCHEMA_SQL_59c4a3e94b7f'
    CREATE TRIGGER cc_typed_attempt_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_destination_attempts FOR EACH ROW EXECUTE FUNCTION cc_ending_destination_attempt_guard();
  JRC_SCHEMA_SQL_59c4a3e94b7f

  execute <<~'JRC_SCHEMA_SQL_102685cc25f9'
    CREATE TRIGGER cc_typed_consent_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_destination_consents FOR EACH ROW EXECUTE FUNCTION cc_ending_destination_consent_guard();
  JRC_SCHEMA_SQL_102685cc25f9

  execute <<~'JRC_SCHEMA_SQL_71b3d2eacbb9'
    CREATE TRIGGER cc_typed_execution_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_destination_executions FOR EACH ROW EXECUTE FUNCTION cc_ending_destination_execution_guard();
  JRC_SCHEMA_SQL_71b3d2eacbb9

  execute <<~'JRC_SCHEMA_SQL_5c51f75bea1c'
    CREATE TRIGGER cc_typed_outcome_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_destination_outcomes FOR EACH ROW EXECUTE FUNCTION cc_ending_destination_outcome_guard();
  JRC_SCHEMA_SQL_5c51f75bea1c

  execute <<~'JRC_SCHEMA_SQL_546771c157e1'
    CREATE TRIGGER cc_ending_nico_invocation_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_nico_invocations FOR EACH ROW EXECUTE FUNCTION cc_ending_nico_invocation_guard();
  JRC_SCHEMA_SQL_546771c157e1

  execute <<~'JRC_SCHEMA_SQL_d6e74095dd48'
    CREATE TRIGGER cc_ending_nico_receipt_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_nico_receipts FOR EACH ROW EXECUTE FUNCTION cc_ending_nico_receipt_guard();
  JRC_SCHEMA_SQL_d6e74095dd48

  execute <<~'JRC_SCHEMA_SQL_ffcbdeda8c0b'
    CREATE TRIGGER cc_ending_notification_delivery_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_notification_deliveries FOR EACH ROW EXECUTE FUNCTION cc_ending_notification_delivery_guard();
  JRC_SCHEMA_SQL_ffcbdeda8c0b

  execute <<~'JRC_SCHEMA_SQL_db3d85114482'
    CREATE TRIGGER cc_ending_confirmation_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_reason_confirmations FOR EACH ROW EXECUTE FUNCTION cc_ending_confirmation_guard();
  JRC_SCHEMA_SQL_db3d85114482

  execute <<~'JRC_SCHEMA_SQL_8d66291b1c49'
    CREATE TRIGGER cc_ending_reason_version_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ending_reason_versions FOR EACH ROW EXECUTE FUNCTION cc_ending_reason_version_guard();
  JRC_SCHEMA_SQL_8d66291b1c49

  execute <<~'JRC_SCHEMA_SQL_bf88d1c5d451'
    CREATE TRIGGER cc_ending_action_scope_account_immutable BEFORE DELETE OR UPDATE ON jrc_contact_center_ending_scope_accounts FOR EACH ROW EXECUTE FUNCTION cc_ending_action_scope_account_guard();
  JRC_SCHEMA_SQL_bf88d1c5d451

  execute <<~'JRC_SCHEMA_SQL_e79177efee4d'
    CREATE TRIGGER cc_ivr_version_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ivr_draft_versions FOR EACH ROW EXECUTE FUNCTION cc_ivr_version_guard();
  JRC_SCHEMA_SQL_e79177efee4d

  execute <<~'JRC_SCHEMA_SQL_4615bc5a57ab'
    CREATE TRIGGER cc_ivr_draft_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_ivr_drafts FOR EACH ROW EXECUTE FUNCTION cc_ivr_draft_guard();
  JRC_SCHEMA_SQL_4615bc5a57ab

  execute <<~'JRC_SCHEMA_SQL_76097d127df7'
    CREATE CONSTRAINT TRIGGER cc_ivr_first_version_guard AFTER INSERT ON jrc_contact_center_ivr_drafts DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION cc_ivr_first_version_guard();
  JRC_SCHEMA_SQL_76097d127df7

  execute <<~'JRC_SCHEMA_SQL_a9f358f0a756'
    CREATE CONSTRAINT TRIGGER cc_pause_approval_review_complete AFTER INSERT OR DELETE ON jrc_contact_center_pause_approval_reviews DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION cc_pause_approval_scope_completeness();
  JRC_SCHEMA_SQL_a9f358f0a756

  execute <<~'JRC_SCHEMA_SQL_31b409b762ed'
    CREATE TRIGGER cc_pause_approval_review_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_pause_approval_reviews FOR EACH ROW EXECUTE FUNCTION cc_pause_approval_evidence_guard();
  JRC_SCHEMA_SQL_31b409b762ed

  execute <<~'JRC_SCHEMA_SQL_adf794258cab'
    CREATE CONSTRAINT TRIGGER cc_pause_approval_scope_complete AFTER INSERT OR DELETE ON jrc_contact_center_pause_approval_scopes DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION cc_pause_approval_scope_completeness();
  JRC_SCHEMA_SQL_adf794258cab

  execute <<~'JRC_SCHEMA_SQL_4e27bc3a5fea'
    CREATE TRIGGER cc_pause_approval_scope_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_pause_approval_scopes FOR EACH ROW EXECUTE FUNCTION cc_pause_approval_evidence_guard();
  JRC_SCHEMA_SQL_4e27bc3a5fea

  execute <<~'JRC_SCHEMA_SQL_5850536a56e5'
    CREATE TRIGGER jrc_cc_qualification_forms_immutable BEFORE INSERT OR DELETE OR UPDATE ON jrc_contact_center_qualification_forms FOR EACH ROW EXECUTE FUNCTION jrc_cc_qualification_form_guard_v1();
  JRC_SCHEMA_SQL_5850536a56e5

  execute <<~'JRC_SCHEMA_SQL_d7ddd2ca4568'
    CREATE TRIGGER cc_ending_action_native_completion AFTER UPDATE OF completed_at ON jrc_contact_center_qualifications FOR EACH ROW EXECUTE FUNCTION cc_ending_action_capture_completion();
  JRC_SCHEMA_SQL_d7ddd2ca4568

  execute <<~'JRC_SCHEMA_SQL_98e7f4113b44'
    CREATE TRIGGER cc_ending_confirmation_fixed_reason BEFORE UPDATE ON jrc_contact_center_qualifications FOR EACH ROW EXECUTE FUNCTION cc_ending_confirmation_qualification_guard();
  JRC_SCHEMA_SQL_98e7f4113b44

  execute <<~'JRC_SCHEMA_SQL_3fcaae930987'
    CREATE TRIGGER cc_ending_reason_qualification_guard BEFORE INSERT OR UPDATE ON jrc_contact_center_qualifications FOR EACH ROW EXECUTE FUNCTION cc_ending_reason_qualification_guard();
  JRC_SCHEMA_SQL_3fcaae930987

  execute <<~'JRC_SCHEMA_SQL_94073526aca3'
    CREATE TRIGGER jrc_cc_qualification_forms_source BEFORE UPDATE ON jrc_contact_center_qualifications FOR EACH ROW EXECUTE FUNCTION jrc_cc_qualification_form_source_guard_v1();
  JRC_SCHEMA_SQL_94073526aca3

  execute <<~'JRC_SCHEMA_SQL_4030210e5fd4'
    CREATE TRIGGER cc_quality_review_append_guard BEFORE INSERT ON jrc_contact_center_quality_review_revisions FOR EACH ROW EXECUTE FUNCTION cc_quality_review_append();
  JRC_SCHEMA_SQL_4030210e5fd4

  execute <<~'JRC_SCHEMA_SQL_d9760573b51a'
    CREATE TRIGGER cc_quality_review_immutable_guard BEFORE DELETE OR UPDATE ON jrc_contact_center_quality_review_revisions FOR EACH ROW EXECUTE FUNCTION cc_quality_review_immutable();
  JRC_SCHEMA_SQL_d9760573b51a

  execute <<~'JRC_SCHEMA_SQL_0d0c08ea1bd6'
    CREATE TRIGGER cc_ending_action_queue_scope_changed AFTER UPDATE OF unit_id, account_id ON jrc_contact_center_queues FOR EACH ROW WHEN (old.unit_id IS DISTINCT FROM new.unit_id OR old.account_id IS DISTINCT FROM new.account_id) EXECUTE FUNCTION cc_ending_action_queue_changed();
  JRC_SCHEMA_SQL_0d0c08ea1bd6

  execute <<~'JRC_SCHEMA_SQL_760397db5dc7'
    CREATE TRIGGER cc_ending_action_queue_scope_created AFTER INSERT ON jrc_contact_center_queues FOR EACH ROW EXECUTE FUNCTION cc_ending_action_queue_changed();
  JRC_SCHEMA_SQL_760397db5dc7

  execute <<~'JRC_SCHEMA_SQL_a5ebb6cf4626'
    CREATE TRIGGER cc_recording_task_append_guard BEFORE INSERT ON jrc_contact_center_recording_task_links FOR EACH ROW EXECUTE FUNCTION cc_recording_task_append();
  JRC_SCHEMA_SQL_a5ebb6cf4626

  execute <<~'JRC_SCHEMA_SQL_5d69af829179'
    CREATE TRIGGER cc_recording_task_immutable_guard BEFORE DELETE OR UPDATE ON jrc_contact_center_recording_task_links FOR EACH ROW EXECUTE FUNCTION cc_recording_task_immutable();
  JRC_SCHEMA_SQL_5d69af829179

  execute <<~'JRC_SCHEMA_SQL_c7f9bfe7eabb'
    CREATE TRIGGER cc_ending_action_unit_scope_changed AFTER UPDATE OF settings, account_id ON jrc_contact_center_units FOR EACH ROW WHEN (old.account_id IS DISTINCT FROM new.account_id OR jsonb_typeof(old.settings) IS DISTINCT FROM jsonb_typeof(new.settings) OR (old.settings -> 'issuer_company_id'::text) IS DISTINCT FROM (new.settings -> 'issuer_company_id'::text) OR (old.settings -> 'business_unit_id'::text) IS DISTINCT FROM (new.settings -> 'business_unit_id'::text)) EXECUTE FUNCTION cc_ending_action_unit_scope_changed();
  JRC_SCHEMA_SQL_c7f9bfe7eabb

  execute <<~'JRC_SCHEMA_SQL_5fce0405beee'
    CREATE TRIGGER cc_ending_action_unit_scope_deleted AFTER DELETE ON jrc_contact_center_units FOR EACH ROW EXECUTE FUNCTION cc_ending_action_unit_scope_changed();
  JRC_SCHEMA_SQL_5fce0405beee

  execute <<~'JRC_SCHEMA_SQL_d42a05653bc6'
    CREATE TRIGGER rel_history_source_guard BEFORE DELETE OR UPDATE ON jrc_crm_audit_events FOR EACH ROW EXECUTE FUNCTION jrc_rel_history_source_guard();
  JRC_SCHEMA_SQL_d42a05653bc6

  execute <<~'JRC_SCHEMA_SQL_ef1ce340bf94'
    CREATE TRIGGER cc_ending_action_business_scope_changed AFTER UPDATE OF company_id, account_id, active ON jrc_crm_business_units FOR EACH ROW EXECUTE FUNCTION cc_ending_action_corporate_scope_changed();
  JRC_SCHEMA_SQL_ef1ce340bf94

  execute <<~'JRC_SCHEMA_SQL_60ad91d1c628'
    CREATE TRIGGER cc_ending_action_business_scope_deleted AFTER DELETE ON jrc_crm_business_units FOR EACH ROW EXECUTE FUNCTION cc_ending_action_corporate_scope_changed();
  JRC_SCHEMA_SQL_60ad91d1c628

  execute <<~'JRC_SCHEMA_SQL_95a6607240d5'
    CREATE TRIGGER jrc_contract_delivery_source_fence BEFORE UPDATE ON jrc_crm_contracts FOR EACH ROW EXECUTE FUNCTION jrc_contract_delivery_source_fence();
  JRC_SCHEMA_SQL_95a6607240d5

  execute <<~'JRC_SCHEMA_SQL_2c7633192b4d'
    CREATE TRIGGER jrc_effect_receipt_immutable BEFORE UPDATE ON jrc_flow_effect_receipts FOR EACH ROW EXECUTE FUNCTION jrc_effect_receipt_immutable();
  JRC_SCHEMA_SQL_2c7633192b4d

  execute <<~'JRC_SCHEMA_SQL_e738d6ee27ad'
    CREATE TRIGGER jrc_human_policy_immutable_rows BEFORE DELETE OR UPDATE ON jrc_human_assignment_policy_events FOR EACH ROW EXECUTE FUNCTION jrc_human_policy_immutable_guard();
  JRC_SCHEMA_SQL_e738d6ee27ad

  execute <<~'JRC_SCHEMA_SQL_0df134023ee3'
    CREATE TRIGGER jrc_human_policy_immutable_truncate BEFORE TRUNCATE ON jrc_human_assignment_policy_events FOR EACH STATEMENT EXECUTE FUNCTION jrc_human_policy_immutable_guard();
  JRC_SCHEMA_SQL_0df134023ee3

  execute <<~'JRC_SCHEMA_SQL_9da8f3a6aa81'
    CREATE TRIGGER jrc_migration_event_rows BEFORE DELETE OR UPDATE ON jrc_migration_events FOR EACH ROW EXECUTE FUNCTION jrc_migration_event_guard();
  JRC_SCHEMA_SQL_9da8f3a6aa81

  execute <<~'JRC_SCHEMA_SQL_b780ed2b2bc1'
    CREATE TRIGGER jrc_migration_event_truncate BEFORE TRUNCATE ON jrc_migration_events FOR EACH STATEMENT EXECUTE FUNCTION jrc_migration_event_guard();
  JRC_SCHEMA_SQL_b780ed2b2bc1

  execute <<~'JRC_SCHEMA_SQL_2bca6b23c834'
    CREATE TRIGGER jrc_migration_media_owner_rows BEFORE DELETE OR UPDATE ON jrc_migration_media_objects FOR EACH ROW EXECUTE FUNCTION jrc_migration_media_owner_guard();
  JRC_SCHEMA_SQL_2bca6b23c834

  execute <<~'JRC_SCHEMA_SQL_808eaf09795b'
    CREATE TRIGGER jrc_migration_media_owner_truncate BEFORE TRUNCATE ON jrc_migration_media_objects FOR EACH STATEMENT EXECUTE FUNCTION jrc_migration_media_owner_guard();
  JRC_SCHEMA_SQL_808eaf09795b

  execute <<~'JRC_SCHEMA_SQL_a8f49adde71a'
    CREATE TRIGGER jrc_nico_send_fact_guard BEFORE UPDATE ON jrc_nico_broker_send_operations FOR EACH ROW EXECUTE FUNCTION jrc_nico_preserve_send_fact();
  JRC_SCHEMA_SQL_a8f49adde71a

  execute <<~'JRC_SCHEMA_SQL_699911a81a87'
    CREATE TRIGGER rel_retention_assignment_capture AFTER INSERT OR DELETE OR UPDATE ON jrc_relationship_assignments FOR EACH ROW EXECUTE FUNCTION jrc_rel_retention_assignment_capture();
  JRC_SCHEMA_SQL_699911a81a87

  execute <<~'JRC_SCHEMA_SQL_bbdeb4fd75e1'
    CREATE TRIGGER rel_batch_item_immutable BEFORE UPDATE ON jrc_relationship_batch_items FOR EACH ROW EXECUTE FUNCTION rel_batch_item_guard();
  JRC_SCHEMA_SQL_bbdeb4fd75e1

  execute <<~'JRC_SCHEMA_SQL_74a10f85c746'
    CREATE TRIGGER rel_batch_master_subject_insert BEFORE INSERT ON jrc_relationship_batch_items FOR EACH ROW EXECUTE FUNCTION rel_batch_master_insert_guard();
  JRC_SCHEMA_SQL_74a10f85c746

  execute <<~'JRC_SCHEMA_SQL_c48183d1823d'
    CREATE TRIGGER rel_batch_review_immutable BEFORE UPDATE ON jrc_relationship_batch_reviews FOR EACH ROW EXECUTE FUNCTION rel_batch_review_guard();
  JRC_SCHEMA_SQL_c48183d1823d

  execute <<~'JRC_SCHEMA_SQL_e34cd08e3594'
    CREATE TRIGGER rel_cadence_immutable BEFORE UPDATE ON jrc_relationship_cadence_enrollments FOR EACH ROW EXECUTE FUNCTION rel_cadence_guard();
  JRC_SCHEMA_SQL_e34cd08e3594

  execute <<~'JRC_SCHEMA_SQL_795090ef5ef9'
    CREATE TRIGGER rel_cadence_receipt_immutable BEFORE UPDATE ON jrc_relationship_cadence_steps FOR EACH ROW EXECUTE FUNCTION rel_cadence_step_guard();
  JRC_SCHEMA_SQL_795090ef5ef9

  execute <<~'JRC_SCHEMA_SQL_da2c8b748547'
    CREATE TRIGGER rel_management_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_relationship_management_requests FOR EACH ROW EXECUTE FUNCTION jrc_rel_management_guard();
  JRC_SCHEMA_SQL_da2c8b748547

  execute <<~'JRC_SCHEMA_SQL_88b7327464b4'
    CREATE TRIGGER rel_retention_link_capture AFTER INSERT OR DELETE OR UPDATE ON jrc_relationship_portfolio_group_assignments FOR EACH ROW EXECUTE FUNCTION jrc_rel_retention_source_capture();
  JRC_SCHEMA_SQL_88b7327464b4

  execute <<~'JRC_SCHEMA_SQL_209f302c927f'
    CREATE TRIGGER rel_retention_group_capture AFTER UPDATE OF status ON jrc_relationship_portfolio_groups FOR EACH ROW EXECUTE FUNCTION jrc_rel_retention_source_capture();
  JRC_SCHEMA_SQL_209f302c927f

  execute <<~'JRC_SCHEMA_SQL_8a03be729324'
    CREATE TRIGGER rel_history_receipt_guard BEFORE INSERT OR DELETE OR UPDATE ON jrc_relationship_portfolio_history_receipts FOR EACH ROW EXECUTE FUNCTION jrc_rel_history_receipt_guard();
  JRC_SCHEMA_SQL_8a03be729324

  execute <<~'JRC_SCHEMA_SQL_d3e4db06ab9f'
    CREATE TRIGGER rel_retention_coverage_immutable BEFORE DELETE OR UPDATE ON jrc_relationship_retention_coverages FOR EACH ROW EXECUTE FUNCTION jrc_rel_retention_immutable();
  JRC_SCHEMA_SQL_d3e4db06ab9f

  execute <<~'JRC_SCHEMA_SQL_a0feced6d0ec'
    CREATE TRIGGER rel_retention_immutable BEFORE DELETE OR UPDATE ON jrc_relationship_retention_states FOR EACH ROW EXECUTE FUNCTION jrc_rel_retention_immutable();
  JRC_SCHEMA_SQL_a0feced6d0ec

  execute <<~'JRC_SCHEMA_SQL_213d81448354'
    CREATE TRIGGER jrc_effect_message_control BEFORE INSERT ON messages FOR EACH ROW EXECUTE FUNCTION jrc_effect_message_control();
  JRC_SCHEMA_SQL_213d81448354

end
