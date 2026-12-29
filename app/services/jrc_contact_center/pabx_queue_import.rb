# frozen_string_literal: true

# The original single link and a reviewed batch have the same write boundary.
class JrcContactCenter::PabxQueueImport
  def initialize(catalog:, context:, access:)
    @catalog = catalog
    @account = context.fetch(:account)
    @member = context.fetch(:account_user)
    @access = access
    @writer = JrcContactCenter::ConfigurationWrite.new(account: @account, access: access, reauthorize: catalog.method(:verify_write!))
  end

  def call(unit_id, items)
    snapshot = @catalog.consult
    conflict! unless snapshot[:state] == 'ok' && snapshot.fetch(:units).any? { |unit| unit[:id] == unit_id }

    @unit_id = unit_id
    @sources = snapshot.fetch(:items).index_by { |row| row[:id] }
    @available = snapshot.fetch(:available).index_by { |row| row[:id] }
    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @member) do
      items.each { |item| import!(item) }
    end
  end

  private

  def import!(item)
    source = @sources[item[:remote_id]]
    conflict! unless source && !source[:local]
    JrcContactCenter::ConfigurationRevision.check_token!(source.fetch(:revision), item[:revision])
    reference = "brd:queue:#{source.fetch(:id)}"
    return link!(item, reference) if item[:queue_id]

    @writer.create!(JrcContactCenter::Queue) do
      { unit_id: @unit_id, code: "BRD-#{source.fetch(:id)}", name: source.fetch(:name), external_ref: reference,
        service_kind: 'voice', strategy: 'provider', status: 'inactive' }
    end
  end

  def link!(item, reference)
    candidate = @available[item[:queue_id]]
    conflict! unless candidate && candidate[:unit_id] == @unit_id
    JrcContactCenter::ConfigurationRevision.check_token!(candidate.fetch(:revision), item[:local_revision])
    @writer.update!(@access.queues, candidate[:id], expected_revision: candidate.fetch(:revision)) { { external_ref: reference } }
  end

  def conflict!
    raise JrcContactCenter::OperationError.new('pabx_catalog_changed', status: :conflict)
  end
end
