# frozen_string_literal: true

# A unit grant must never delete a queue or a destination referenced by a
# different local unit of the same tenant. Never expose the conflicting unit.
class JrcContactCenter::BrdRemovalGuard
  TYPES = { 'C009' => 'A', 'C035' => 'E', 'C041' => 'Q', 'C047' => 'P', 'C092' => 'T', 'A057' => 'D' }.freeze
  CATALOG = { 'A' => 'audio', 'E' => 'hours', 'D' => 'numbers' }.freeze

  def initialize(account, origin)
    @account = account
    @origin = origin
  end

  def check!(operation, id)
    @kind = TYPES[operation]
    return unless @kind

    @id = id
    conflict! if @kind == 'Q' && JrcContactCenter::Queue.where(account: @account, external_ref: "brd:queue:#{id}").exists?
    entries = JrcContactCenter::PabxEntry.where(account: @account, origin: @origin)
    resource = CATALOG[@kind]
    conflict! if resource && entries.exists?(resource: resource, external_id: id)
    entries.where(resource: %w[numbers ivr]).find_each do |item|
      conflict! if linked?(JSON.parse(item.content))
    end
  rescue JSON::ParserError
    conflict!
  end

  private

  def conflict!
    raise JrcContactCenter::OperationError.new('pabx_catalog_changed', status: :conflict)
  end

  def linked?(row)
    return true if row['route_code'] == @kind && row['route_ref'].to_s == @id
    return true if @kind == 'A' && row['audio_id'].to_s == @id

    code = @kind == 'T' ? 'H' : @kind
    Array(row['options']).any? { |route| route['redirect'] == code && route['id'].to_s == @id }
  end
end
