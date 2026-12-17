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
  versions = connection.select_values('SELECT version FROM schema_migrations ORDER BY version')
  result = { 'versions' => versions, 'constraints' => constraints, 'triggers' => triggers, 'functions' => functions }
  File.write(snapshot, JSON.pretty_generate(result) + "\n")
else
  raise 'Unknown database mode'
end
