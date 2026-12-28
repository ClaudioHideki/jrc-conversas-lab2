raise unless ENV['RAILS_ENV'] == 'test' && ENV['GITHUB_ACTIONS'] == 'true' && ENV['POSTGRES_HOST'] == '127.0.0.1'
require 'webmock'
WebMock.enable!
WebMock.disable_net_connect!(allow_localhost: true)
require_relative '../../config/environment'
Rails.cache = ActiveSupport::Cache::MemoryStore.new
# Only the HTTP transport of the test provider is replaced.
module LabExchange
  def exchange(method, path, payload = nil, **options)
    raise unless @settings.data.fetch('base_url') == 'https://fixture.example.test'
    rows = Array.new(40) { |i| { id: i + 1, accountcode: 41, name: "41#{1100+i}", alias: "Ramal #{1100+i}", web: i < 37, ativo: true } }
    page = ->(items) { { current_page: 1, last_page: 1, per_page: 50, total: items.length, data: items } }
    data = case [method,path]
           when [:post, '/api/v1/auth/login'] then { token: SecureRandom.hex }
           when [:get, '/api/v1/admin/dashboard-extension']
             { status: 'success', filters: {accountcode: 41}, summary: {totalCalls: 1, establishedCalls: 1, totalChannels: 2},
               statusMap: rows.to_h { |r| [r[:name], r[:id] < 6 ? 'FREE' : 'UNREGISTERED'] }.merge(8.times.to_h { |i| ["41990#{i}", 'FREE'] }), extensionsInCall: [] }
           when [:get, '/api/v1/admin/ramais'] then { ramais: page.call(rows), status: {} }
           when [:get, '/api/v1/admin/filas'] then page.call([{ id: 7, accountcode: 41, name: '411', qId: '6001', membros: [{ramal: rows.first, penalty: 2, paused: false}] }])
           when [:post, '/api/v1/admin/dashboard-queue/search'] then {}
           when [:get, '/api/v1/admin/dashboard-queue'] then { status: 'success', queues: [] }
           else raise Pabx::Error, 'INVALID_REQUEST'
           end
    { status: 200, content_type: 'application/json', body: data.to_json }
  end
end
Pabx::Client.prepend(LabExchange)
run Rails.application
