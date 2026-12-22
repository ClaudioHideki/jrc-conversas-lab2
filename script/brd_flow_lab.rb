# frozen_string_literal: true

# Standalone, no Rails boot, no real network client or credentials.
abort 'Run standalone' if defined?(Rails) || defined?(Pabx)

module JrcContactCenter; end

module Pabx
  class Settings
    def initialize(_integration); end

    def enabled? = true
    def configured? = true
  end

  class Client
    def initialize(integration)
      @fixtures = integration.fixtures
    end

    def request(method, path)
      raise 'Unexpected mutation' unless method == :get

      @fixtures.fetch(path)
    end
  end
end

require_relative '../app/services/pabx/error'
require_relative '../app/services/pabx/scope_mapping'
require_relative '../app/services/pabx/brd_inventory'
require_relative '../app/services/jrc_contact_center/brd_flow_plan'
require_relative '../app/services/jrc_contact_center/ivr_simulator'
require_relative '../app/services/jrc_contact_center/ivr_queue_dispatch'

Graph = Struct.new(:data, :nodes, :unit_id) do
  def authorized_copy = self
end

def verify(condition)
  raise "Failed at #{caller.first}" unless condition
end

def measure(label)
  samples = Array.new(10_000) do
    start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    yield
    (Process.clock_gettime(Process::CLOCK_MONOTONIC) - start) * 1000
  end.sort
  puts "#{label} n=10000 ms p50=#{samples[4999].round(5)} p95=#{samples[9499].round(5)} p99=#{samples[9899].round(5)}"
end

fixtures = {}
integration = Struct.new(:pabx_settings, :fixtures).new({ 'expected_tenant' => '71' }, fixtures)
account = Struct.new(:id, :telephony_integration).new(8, integration)
inventory = Pabx::BrdInventory.new(account)
ENV['JRC_BRD_READ_ACCOUNT_ID'] = '7'
verify(inventory.call[:status] == 'disabled')
ENV['JRC_BRD_READ_ACCOUNT_ID'] = '8'
dashboard = fixtures['/api/v1/admin/dashboard-extension'] = { 'status' => 'ok', 'filters' => { 'accountcode' => 71 } }
queue = { 'accountcode' => 71, 'id' => 22, 'name' => 'LAB' }
fixtures['/api/v1/admin/dashboard-queue'] = { 'status' => 'ok', 'queues' => [queue] }
verify(inventory.call == { status: 'ok', queues: [{ id: '22', name: 'LAB' }] })
dashboard['accountcode'] = 72
verify(inventory.call == { status: 'unavailable' })
dashboard.delete('accountcode')
queue['accountcode'] = 72
verify(inventory.call == { status: 'unavailable' })
queue['accountcode'] = 71
fixtures['/api/v1/admin/dashboard-queue']['queues'] << queue
verify(inventory.call == { status: 'unavailable' })
dashboard.delete('filters')
fixtures['/api/v1/admin/dashboard-queue']['queues'].pop
verify(inventory.call == { status: 'unavailable' })

menu = { 'id' => 'menu', 'type' => 'menu', 'options' => [{ 'digit' => '1', 'target' => 'sales' }],
         'on_timeout' => 'end', 'on_invalid' => 'end', 'max_attempts' => 2, 'timeout_seconds' => 6 }
graph = Graph.new({ 'start' => 'menu' }, { 'menu' => menu, 'sales' => { 'id' => 'sales', 'type' => 'queue', 'queue_id' => '11' },
                                           'end' => { 'id' => 'end', 'type' => 'end' } })
plan = JrcContactCenter::BrdFlowPlan.new(graph)
result = plan.call
verify(!result[:publishable] && !result[:provider_applied])
verify(result[:nodes].first[:routes].first[:redir] == 'Q')
verify(result[:nodes].first[:issues].include?('audio_required'))
simulate = ->(digits) { JrcContactCenter::IvrSimulator.new(graph: graph).call(input: digits) }
verify(simulate.call('1')[:queue_id] == '11')
verify(simulate.call('91')[:queue_id] == '11')
verify(simulate.call('99')[:outcome] == 'ended')
verify(simulate.call('')[:trace].first[:event] == 'timeout')
measure('DTMF') { simulate.call('1') }
measure('Plan 3 nodes') { plan.call }
menu['timeout_seconds'] = 11
menu['max_attempts'] = 6
menu['options'].first['digit'] = '#'
verify((%w[timeout_range attempts_range digit_review] - plan.call[:nodes].first[:issues]).empty?)
puts '14 checks passed'

class FakeVoiceTransport
  attr_reader :commands

  def initialize
    @commands = {}
  end

  def transfer_once(**command)
    key = command.values_at(:account_id, :call_id)
    return 'duplicate' if commands.key?(key)

    commands[key] = command
    raise Timeout::Error if command[:call_id] == 'uncertain'

    'accepted'
  end
end

menu.merge!('timeout_seconds' => 5, 'max_attempts' => 2)
menu['options'].first['digit'] = '1'
graph.unit_id = '9'
local = Struct.new(:id, :account_id, :unit_id, :status, :service_kind, :external_ref, :active_from, :active_until)
              .new(11, 8, 9, 'active', 'voice', 'brd:queue:22', 10, 30)
remote = { id: '22', name: 'LAB' }
directory = { status: 'ok', queues: [remote] }
dispatch = JrcContactCenter::IvrQueueDispatch.new(graph: graph, account_id: 8, queues: [local], inventory: directory, now: 20)
adapter = FakeVoiceTransport.new
route = lambda do |digits, id = 'test'|
  dispatch.call(digits: digits, at: nil, transport: adapter, call_id: id)
end
verify(dispatch.call(digits: '1', at: nil)[:dispatch] == 'ready')
verify(route.call('')[:outcome] == 'ended')
verify(route.call('99')[:outcome] == 'ended')
{ account_id: 7, unit_id: 8, status: 'inactive', service_kind: 'chat', active_from: 21, active_until: 20 }.each do |key, value|
  previous = local[key]
  local[key] = value
  verify(route.call('1')[:dispatch] == 'inactive')
  local[key] = previous
end
local.external_ref = '22'
verify(route.call('1')[:dispatch] == 'unmapped')
local.external_ref = 'brd:queue:22'
directory[:queues] << remote
verify(route.call('1')[:dispatch] == 'unmapped')
directory[:queues].pop
directory[:status] = 'disabled'
verify(route.call('1')[:dispatch] == 'inventory_required')
directory[:status] = 'ok'
verify(adapter.commands.empty?)
verify(route.call('91')[:dispatch] == 'accepted')
verify(adapter.commands[[8, 'test']].values_at(:queue_id, :provider_queue_id) == %w[11 22])
verify(route.call('1')[:dispatch] == 'duplicate')
verify(route.call('1', 'uncertain')[:dispatch] == 'unknown')
verify(route.call('1', 'uncertain')[:dispatch] == 'duplicate')
verify(adapter.commands.size == 2)
puts '19 dispatch checks passed'
