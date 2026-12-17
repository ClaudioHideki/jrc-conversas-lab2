class AddAutomaticServiceDeskSurveys < ActiveRecord::Migration[7.1]
  def up
    add_reference :jrc_relationship_survey_rules, :automatic_unit, index: false
    add_index :jrc_relationship_survey_rules, [:account_id, :automatic_unit_id], unique: true,
              where: 'automatic_unit_id IS NOT NULL', name: 'rel_survey_automatic_unit'
    add_foreign_key :jrc_relationship_survey_rules, :jrc_service_desk_units, column: :automatic_unit_id
    add_column :jrc_relationship_surveys, :automatic_service_desk, :boolean, default: false, null: false
    add_column :jrc_relationship_surveys, :link_revoked_at, :datetime
    change_column_null :jrc_relationship_surveys, :expires_at, true
    add_check_constraint :jrc_relationship_surveys,
                         "(expires_at IS NOT NULL AND NOT automatic_service_desk) OR (expires_at IS NULL AND automatic_service_desk AND source_type IS NOT DISTINCT FROM 'JrcServiceDesk::Ticket' AND execution_member_id IS NULL)",
                         name: 'rel_survey_automatic_expiry'
    add_index :jrc_relationship_surveys, [:account_id, :source_id, :cycle_key], unique: true,
              where: 'automatic_service_desk', name: 'rel_survey_automatic_cycle'
    add_column :jrc_relationship_survey_dispatch_decisions, :closure_event_id, :bigint
    add_index :jrc_relationship_survey_dispatch_decisions, [:account_id, :closure_event_id], unique: true,
              where: 'closure_event_id IS NOT NULL', name: 'rel_survey_closure_event'

    create_table :jrc_relationship_survey_company_policies do |t|
      t.references :account, null: false, foreign_key: true, index: false
      t.references :company, null: false, foreign_key: true, index: false
      t.references :approved_by, null: false, foreign_key: { to_table: :users }, index: false
      t.boolean :transactional, null: false, default: false
      t.string :approval_reference, null: false, limit: 240
      t.timestamps
      t.index [:account_id, :company_id], unique: true, name: 'rel_survey_company_policy'
    end

    migrate_published_units
  end

  def down
    raise ActiveRecord::IrreversibleMigration, 'Automatic survey links have no historical expiration'
  end

  private

  def migrate_published_units
    # Copy only an unambiguous unit-wide, immediate published policy. Keep the advanced
    # policy and every historical survey/version intact. Never imply transactional consent.
    execute <<~SQL
      WITH candidates AS (
        SELECT r.*, u.id AS unit_id, u.operator_company_id,
          r.settings->'service_desk_model' AS model,
          COUNT(*) OVER (PARTITION BY r.account_id, u.id) AS candidates
        FROM jrc_relationship_survey_rules r
        JOIN jrc_relationship_survey_definitions d ON d.id = r.definition_id AND d.account_id = r.account_id AND d.status = 'active'
        JOIN jrc_service_desk_units u ON u.account_id = r.account_id AND u.id::text = r.matchers->>'unit_id' AND u.active
        WHERE r.active AND r.matchers->>'source_type' = 'JrcServiceDesk::Ticket'
          AND r.matchers - 'source_type' - 'unit_id' = '{}'::jsonb
          AND r.settings->>'delay_minutes' = '0' AND r.settings->>'frequency_days' = '0'
          AND r.settings->'service_desk_model'->'rules'->>'event' = 'closed'
          AND r.settings->'service_desk_model'->>'unit_id' = u.id::text
          AND r.settings->'service_desk_model'->>'operator_id' = u.operator_company_id::text
          AND NOT COALESCE((r.settings->'service_desk_model'->'rules'->'send_window'->>'enabled')::boolean, false)
          AND NOT EXISTS (
            SELECT 1 FROM jsonb_each(r.settings->'service_desk_model'->'rules') AS matcher(key, value)
            WHERE key IN ('ticket_type_id', 'queue_id', 'priority_id', 'team_id') AND value NOT IN ('null', '""')
          )
      )
      INSERT INTO jrc_relationship_survey_rules
        (account_id, definition_id, automatic_unit_id, name, active, priority, matchers, settings, created_at, updated_at)
      SELECT account_id, definition_id, unit_id, 'Pesquisa automática do Service Desk', true, 0,
        jsonb_build_object('source_type', 'JrcServiceDesk::Ticket', 'unit_id', unit_id),
        jsonb_build_object('automatic_service_desk', jsonb_build_object(
          'operator_id', operator_company_id, 'channel', CASE
            WHEN model->'channels'->'email'->>'enabled' = 'true' AND model->'channels'->'whatsapp'->>'enabled' = 'true' THEN 'auto'
            WHEN model->'channels'->'email'->>'enabled' = 'true' THEN 'email' ELSE 'whatsapp' END,
          'inboxes', jsonb_strip_nulls(jsonb_build_object(
            'email', CASE WHEN model->'channels'->'email'->>'enabled' = 'true' THEN model->'channels'->'email'->'inbox_id' END,
            'whatsapp', CASE WHEN model->'channels'->'whatsapp'->>'enabled' = 'true' THEN model->'channels'->'whatsapp'->'inbox_id' END)),
          'templates', jsonb_strip_nulls(jsonb_build_object('whatsapp', model->'channels'->'whatsapp'->'whatsapp_template')))),
        CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM candidates
      WHERE candidates = 1 AND (
        model->'channels'->'email'->>'enabled' = 'true' OR model->'channels'->'whatsapp'->>'enabled' = 'true'
      )
    SQL
  end
end
