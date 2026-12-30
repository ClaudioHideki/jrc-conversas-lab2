prefix = "jrc-bo-candidate-#{ENV.fetch('GITHUB_RUN_ID')}-1"
raise unless Rails.env.production? && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' && ENV['GITHUB_ACTIONS']=='true'
raise unless ENV['POSTGRES_HOST'] == "#{prefix}-pg" && ENV['REDIS_URL']=="redis://#{prefix}-redis:6379/15"
raise unless ActiveRecord::Base.connection.current_database=='backoffice_candidate_smoke_test'
raise unless File.read('/app/.git_sha').strip==ENV.fetch('CANDIDATE_SHA')
raise if ENV['SUPABASE_URL'].present? || ENV['OPENAI_API_KEY'].present? || ENV['DATABASE_URL'].present?
raise unless ActiveRecord::Base.connection.table_exists?('installation_configs')
raise unless Account.count.zero? && User.count.zero?


schema_path = Rails.root.join('db/schema.rb')
original_digest = Digest::SHA256.file(schema_path).hexdigest
context = ActiveRecord::MigrationContext.new(Rails.root.join('db/migrate'))
context.migrate
raise 'Pending migrations remain' if context.needs_migration?
raise 'Schema source was modified' unless Digest::SHA256.file(schema_path).hexdigest == original_digest

connection = ActiveRecord::Base.connection
guards = connection.select_values(<<~SQL.squish)
  SELECT tgname FROM pg_trigger
  WHERE tgrelid = 'jrc_migration_media_objects'::regclass AND NOT tgisinternal
SQL
expected_guards = %w[jrc_migration_media_owner_rows jrc_migration_media_owner_truncate]
raise 'Media ownership SQL guards missing' unless (expected_guards - guards).empty?

constraints = connection.check_constraints(:jrc_migration_media_objects).map(&:name)
raise 'Destination identity guard missing' unless constraints.include?('jrc_migration_media_destination_identity')

puts "Candidate test schema verified: version=#{context.current_version}, ownership_guards=#{guards.size}, source_unchanged=true"
raise unless context.get_all_versions.include?(20261228151000)
raise unless context.get_all_versions.include?(20261229184000)
puts 'SCHEMA_READY'
