# frozen_string_literal: true

# Input is a freshly authorized IvrGraph. References are local, never provider IDs.
class JrcContactCenter::BrdFlowPlan
  def initialize(graph)
    @nodes = graph.nodes
    @start = graph.data.fetch('start')
  end

  def call
    { start: @start, provider_applied: false, publishable: false, nodes: @nodes.values.map { |node| describe(node) } }
  end

  private

  def describe(node)
    row = { id: node.fetch('id'), type: node.fetch('type'), issues: [], routes: [] }
    case row[:type]
    when 'menu' then menu(node, row)
    when 'calendar'
      row[:issues] << 'calendar_review'
      row[:routes] = %w[on_open on_closed].map { |key| { event: key, target: node.fetch(key) } }
    when 'queue'
      row[:queue_id] = node.fetch('queue_id')
      row[:issues] << 'queue_mapping'
    when 'end' then row[:issues] << 'end_review'
    else row[:issues] << 'unsupported'
    end
    row
  end

  def menu(node, row)
    issues = row[:issues]
    issues << (node['audio_reference'] ? 'audio_mapping' : 'audio_required')
    issues << 'timeout_range' unless (1..10).cover?(node.fetch('timeout_seconds'))
    issues << 'attempts_range' unless (1..5).cover?(node.fetch('max_attempts'))
    issues << 'fallback_review'
    node.fetch('options').each do |option|
      digit = option.fetch('digit')
      issues << 'digit_review' unless digit.match?(/\A[0-9]\z/)
      target = option.fetch('target')
      code = { 'queue' => 'Q', 'menu' => 'U', 'calendar' => 'H', 'end' => 'F' }[@nodes.fetch(target).fetch('type')]
      row[:routes] << { digit: digit, target: target, redir: code }
    end
    issues.uniq!
    %w[on_timeout on_invalid].each { |key| row[:routes] << { event: key, target: node.fetch(key) } }
  end
end
