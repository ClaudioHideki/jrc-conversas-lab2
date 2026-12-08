require 'digest'
require 'json'

measurements = []
RSpec.configure do |config|
  config.around do |example|
    queries = []
    listener = lambda do |_event, started, finished, _id, payload|
      sql = payload[:sql].to_s
      next unless sql.lstrip.start_with?('SELECT', 'WITH') &&
                  (sql.include?('"jrc_crm_audit_events"') || sql.include?('"jrc_relationship_playbook_executions"'))

      queries << { bytes: sql.bytesize, elapsed_ms: ((finished - started) * 1000).round(3),
                   sha256: Digest::SHA256.hexdigest(sql), cached: !!payload[:cached],
                   error: payload[:exception]&.first }
    end
    ActiveSupport::Notifications.subscribed(listener, 'sql.active_record') { example.run }
    measurements << { example: example.id, status: example.execution_result.status, queries: queries }
  end
  config.after(:suite) do
    File.write('/tmp/call-center-timeline-sql-metrics.json',
               JSON.pretty_generate({ diagnostic_only: true, raw_SQL_saved: false, measurements: measurements }) + "\n")
  end
end
