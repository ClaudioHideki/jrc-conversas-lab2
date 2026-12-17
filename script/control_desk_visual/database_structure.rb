# frozen_string_literal: true
require 'json'
require 'digest'
raise 'Exclusive synthetic runner required' unless ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted'
allowed = %w[jrc_cd_visual_fresh_20261217_test jrc_cd_visual_upgrade_20261217_test jrc_cd_visual_reload_20261217_test]
connection = ActiveRecord::Base.connection
raise 'Unowned database' unless Rails.env.test? && connection.pool.db_config.configuration_hash[:host] == '127.0.0.1' &&
                                allowed.include?(connection.current_database) && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15'
mode = ENV.fetch('CC_DATABASE_MODE', 'probe')
snapshot = ENV.fetch('CC_DATABASE_SNAPSHOT')
if mode == 'seed'
  raise 'Existing account data' unless Account.count.zero?
  account = Account.create!(name: 'SYNTHETIC preserved visual account')
  user = User.new(name: 'SYNTHETIC preserved actor', email: 'preserved-visual@example.test',
                  password: 'Synthetic-only-4W!preserved')
  user.skip_confirmation!
  user.save!
  membership = AccountUser.create!(account: account, user: user, role: :agent)
  contact = Contact.create!(account: account, name: 'SYNTHETIC preserved contact', identifier: 'synthetic-visual-preserved')
  rows = [account, user, membership, contact].map do |row|
    { 'model' => row.class.name, 'id' => row.id, 'sha256' => Digest::SHA256.hexdigest(row.attributes.sort.to_h.to_json) }
  end
  File.write(snapshot, JSON.pretty_generate(rows) + "\n")
elsif mode == 'verify'
  rows = JSON.parse(File.read(snapshot))
  raise 'Incomplete row preservation inventory' unless rows.length == 4
  rows.each do |row|
    actual = row.fetch('model').constantize.find(row.fetch('id'))
    raise 'Existing data changed' unless Digest::SHA256.hexdigest(actual.attributes.sort.to_h.to_json) == row.fetch('sha256')
  end
elsif mode == 'probe'
  constraints = connection.select_all(<<~SQL).to_a
    SELECT t.relname AS table_name, c.conname AS name, c.contype AS kind,
           c.convalidated AS validated, pg_get_constraintdef(c.oid, true) AS definition
    FROM pg_constraint c JOIN pg_class t ON t.oid = c.conrelid JOIN pg_namespace n ON n.oid = t.relnamespace
    WHERE n.nspname = 'public' ORDER BY t.relname, c.conname
  SQL
  triggers = connection.select_all(<<~SQL).to_a
    SELECT c.relname AS table_name, t.tgname AS name, t.tgenabled AS enabled, pg_get_triggerdef(t.oid, true) AS definition
    FROM pg_trigger t JOIN pg_class c ON c.oid = t.tgrelid JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND NOT t.tgisinternal ORDER BY c.relname, t.tgname
  SQL
  functions = connection.select_all(<<~SQL).to_a
    SELECT p.proname AS name, pg_get_function_identity_arguments(p.oid) AS arguments, pg_get_functiondef(p.oid) AS definition
    FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public' AND p.prokind = 'f' AND p.prolang <> 13
      AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.objid = p.oid AND d.deptype = 'e')
    ORDER BY p.proname, pg_get_function_identity_arguments(p.oid)
  SQL
  columns = connection.select_all(<<~SQL).to_a
    SELECT c.relname AS table_name, a.attname AS name, format_type(a.atttypid, a.atttypmod) AS type,
           a.attnotnull AS not_null, a.attidentity AS identity, a.attgenerated AS generated,
           pg_get_expr(d.adbin, d.adrelid, true) AS default_expression
    FROM pg_attribute a JOIN pg_class c ON c.oid = a.attrelid JOIN pg_namespace n ON n.oid = c.relnamespace
    LEFT JOIN pg_attrdef d ON d.adrelid = c.oid AND d.adnum = a.attnum
    WHERE n.nspname = 'public' AND c.relkind = 'r' AND a.attnum > 0 AND NOT a.attisdropped
    ORDER BY c.relname, a.attname
  SQL
  indexes = connection.select_all(<<~SQL).to_a
    SELECT c.relname AS table_name, x.relname AS name, i.indisunique AS is_unique,
           i.indisvalid AS is_valid, i.indisready AS is_ready, i.indisprimary AS is_primary,
           i.indnullsnotdistinct AS nulls_not_distinct, pg_get_indexdef(i.indexrelid) AS definition
    FROM pg_index i JOIN pg_class c ON c.oid = i.indrelid JOIN pg_class x ON x.oid = i.indexrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace WHERE n.nspname = 'public'
    ORDER BY c.relname, x.relname
  SQL
  enums = {
    ['jrc_culture_assets', 'culture_asset_kind'] => ['kind', %w[pdf pptx docx xlsx mp4]],
    ['jrc_culture_grants', 'culture_grant_role'] => ['role', %w[employee administrator]],
    ['jrc_culture_versions', 'culture_version_state'] => ['state', %w[draft published inactive withdrawn]],
    ['jrc_service_desk_reply_identities', 'sd_reply_identity_channel'] => ['channel', %w[whatsapp email]],
    ['whatsapp_retry_attempts', 'whatsapp_retry_state'] => ['state', %w[queued submitting accepted delivered read failed unknown cancelled]],
    ['jrc_contact_center_ivr_draft_versions', 'cc_ivr_version_state'] => ['status', %w[draft archived]]
  }
  enum_checks = []
  enums.each do |(table, name), (field, values)|
    current = constraints.find { |row| row['table_name'] == table && row['name'] == name }
    next if current.nil? && ENV['CC_DATABASE_BASELINE'] == '1'
    raise 'Reviewed validated enum is missing' unless current && current['kind'] == 'c' && current['validated'] == true
    whole = values.map { |value| "#{connection.quote(value)}::character varying" }.join(', ')
    each = values.map { |value| "#{connection.quote(value)}::character varying::text" }.join(', ')
    forms = ["CHECK (#{field}::text = ANY (ARRAY[#{whole}]::text[]))",
             "CHECK (#{field}::text = ANY (ARRAY[#{each}]))"]
    ivr = name == 'cc_ivr_version_state'
    if ivr
      forms.map! { |form| "CHECK (revision > 0 AND btrim(name::text) <> ''::text AND (#{form.delete_prefix('CHECK (').delete_suffix(')')}))" }
    end
    raise 'Unreviewed enum expression' unless forms.include?(current['definition'])
    expression = current.fetch('definition').delete_prefix('CHECK ')
    context = ivr ? ", 1 AS revision, 'test'::varchar AS name" : ''
    if ivr
      [[0, 'test'], [-1, 'test'], [1, ''], [1, '   ']].each do |revision, title|
        result = connection.select_value(
          "SELECT #{expression} FROM (SELECT 'draft'::varchar AS status, #{revision} AS revision, #{connection.quote(title)}::varchar AS name) source"
        )
        raise 'Invalid IVR version accepted' unless result == false
        enum_checks << { 'table' => table, 'name' => name, 'revision' => revision, 'title' => title, 'result' => result }
      end
    end
    (values + ['', '__SYNTHETIC_DENIED__', "' OR true", 'á'] + values.map(&:upcase) + [nil]).uniq.each do |value|
      result = connection.select_value(
        "SELECT #{expression} FROM (SELECT #{connection.quote(value)}::character varying AS #{connection.quote_column_name(field)}#{context}) source"
      )
      expected = value.nil? ? nil : values.include?(value)
      raise 'Actual PostgreSQL enum accepted an invalid value' unless result == expected
      enum_checks << { 'table' => table, 'name' => name, 'value' => value, 'result' => result }
    end
  end
  cast_checks = [nil, '', '101', '  ', 'á', "' OR true"].map do |value|
    quoted = connection.quote(value)
    same = connection.select_value("SELECT NULLIF(#{quoted}::text, ''::text) IS NOT DISTINCT FROM " \
                                   "NULLIF(#{quoted}::text, (''::character varying)::text)")
    raise 'Native empty text cast differs' unless same == true
    { 'value' => value, 'equal' => same }
  end

  versions = connection.select_values('SELECT version FROM schema_migrations ORDER BY version')
  result = { 'versions' => versions, 'constraints' => constraints, 'triggers' => triggers, 'functions' => functions,
             'columns' => columns, 'indexes' => indexes, 'enum_checks' => enum_checks, 'empty_text_cast_checks' => cast_checks }
  File.write(snapshot, JSON.pretty_generate(result) + "\n")
else
  raise 'Unknown database mode'
end
