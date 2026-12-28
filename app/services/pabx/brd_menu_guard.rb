# frozen_string_literal: true

# Walk only reachable menus in the verified provider snapshot. A finished
# submenu may be shared by many keys. A back edge would trap a caller.
class Pabx::BrdMenuGuard
  def initialize(source)
    @visiting = Set.new([source.to_s])
    @done = Set.new
  end

  def validate!(targets)
    stack = targets.map { |id| [id, false] }
    until stack.empty?
      id, leaving = stack.pop
      next if @done.include?(id)

      if leaving
        @visiting.delete(id)
        @done.add(id)
      else
        conflict! unless @visiting.add?(id)
        stack << [id, true]
        destinations(yield(id)).each { |child| stack << [child, false] }
      end
    end
  end

  def matches?(fields, row, raw)
    @fields = fields
    return false unless menu_configuration?(row)

    options = raw.fetch('opcoes', [])
    options.size == @fields['opcao'].size && @fields['opcao'].all? { |expected| same_option?(options, expected) }
  end

  private

  def menu_configuration?(row)
    return false if row[:options].any? { |route| route[:unconfirmed] }

    row.values_at(:audio_id, :timeout, :repeat, :ddr) == @fields.values_at('audio', 'timeout', 'repeticao', 'ddr').map(&:to_s)
  end

  def same_option?(options, expected)
    option = options.find { |o| o['opcao'].to_s == expected['op'].to_s && o['redir'] == expected['redir'] }
    return false unless option
    return option['forward_num'] == 'hangup' if expected['redir'] == 'F'

    option.dig('destino', 'id').to_s == expected.except('op', 'redir').values.first.to_s
  end

  def destinations(options)
    options.filter_map do |option|
      conflict! if option[:unconfirmed]
      next unless option[:redirect] == 'U'

      conflict! if option[:id].blank?
      option[:id].to_s
    end
  end

  def conflict!
    raise JrcContactCenter::OperationError.new('pabx_catalog_changed', status: :conflict)
  end
end
