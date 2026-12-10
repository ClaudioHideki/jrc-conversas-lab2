# frozen_string_literal: true

# No cleanup or connection to an existing environment; only the owned CI databases.
RSpec.shared_context 'with owned native voice analysis IO' do
  around do |example|
    config = ApplicationRecord.connection_db_config.configuration_hash
    database = ApplicationRecord.connection.current_database
    owned = Rails.env.test? && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' &&
            config[:host] == '127.0.0.1' && ENV['REDIS_URL'] == 'redis://127.0.0.1:6379/15' &&
            %w[jrc_sd_bc_portal_concurrency_20261025_test corporate_gratuity_disposable].include?(database)
    raise 'Owned native voice analysis database required' unless owned && !ApplicationRecord.connection.transaction_open?

    example.run
  end
end
