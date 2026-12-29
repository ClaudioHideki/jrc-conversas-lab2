# frozen_string_literal: true

# A full provider update must not silently remove people or reset state that
# the publication form cannot express.
class Pabx::BrdQueueGuard
  NOT_PAUSED = [nil, false, '0', 0].freeze
  NO_PENALTY = [nil, '0', 0].freeze

  def initialize(fields)
    @number = fields.fetch('qId')
    @proposed = fields.fetch('selectto').map(&:to_s)
  end

  def validate!(raw)
    changed! unless raw.fetch('qId', raw['name']).to_s == @number
    validate_pagination!(raw) if raw[:paginated]
    changed! if raw.slice('timeout', 'wrapuptime', 'weight', 'redirto').values.any?(&:present?)

    preserve!(Array(raw['selectto']).map(&:to_s))
    preserve!(Array(raw['membros']).map { |member| extension(member, raw['name']) })
  end

  private

  def validate_pagination!(raw)
    changed! unless raw['qId'] && raw['membros']
  end

  def preserve!(members)
    changed! unless members.uniq.size == members.size && @proposed.select { |id| members.include?(id) } == members
  end

  def extension(member, code)
    changed! unless member['queue_name'].nil? || member['queue_name'].to_s == code.to_s
    changed! unless NOT_PAUSED.include?(member['paused']) && NO_PENALTY.include?(member['penalty'])

    member.dig('ramal', 'id').to_s
  end

  def changed!
    raise JrcContactCenter::OperationError.new('pabx_catalog_changed', status: :conflict)
  end
end
