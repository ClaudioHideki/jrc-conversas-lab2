# frozen_string_literal: true

# Receipt checks may observe the desired state, never replay a write. Restrict
# comparisons to public, stable fields. Opaque or masked updates stay pending.
module JrcContactCenter::BrdReceipts
  CHECKS = { 'C023' => %w[descricao], 'C046' => %w[name], 'C084' => %w[web webrtc] }.freeze
  CHECKABLE = %w[accepted uncertain].freeze

  def reconcile(id, unit_id, receipt_id)
    access = start!
    select!(access, unit_id)
    @operation = Pabx::BrdOperations.new(id)
    forbidden! unless CHECKS.key?(id) && permitted?(@operation, access)

    record = receipts.find(receipt_id)
    plan = JSON.parse(record.plan)
    forbidden! unless plan['operation_id'] == id && checkable?(record, plan, targets(@operation))

    reconcile_current(record, compare_receipt(record, plan))
  end

  private

  def reconcile_current(record, verified)
    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @member) do
      current!(lock: true)
      current = receipts.lock.find(record.id)
      conflict! unless current.state == record.state && current.plan == record.plan && latest?(current)
      current.update!(state: 'confirmed') if verified
      { state: current.state, receipt_id: current.id }
    end
  end

  def receipts
    JrcContactCenter::PabxPublication.where(
      account: @account, origin: @origin, resource: @resource, unit: @unit, scope_snapshot: @scope, actor_id: @member.user_id
    )
  end

  def latest?(record)
    JrcContactCenter::PabxPublication.where(account: @account, origin: @origin, resource: @resource, target: record.target)
                                     .order(id: :desc).pick(:id) == record.id
  end

  def recent_receipts(actions)
    enabled = actions.index_by { |item| item['id'] }
    receipts.order(id: :desc).limit(10).filter_map do |record|
      plan = JSON.parse(record.plan)
      action = enabled[plan['operation_id']]
      next unless action

      { id: record.id, operation: action['id'], state: record.state, at: record.created_at.iso8601,
        checkable: checkable?(record, plan, action['targets']) }
    end
  end

  def checkable?(record, plan, allowed)
    CHECKABLE.include?(record.state) && CHECKS.key?(plan['operation_id']) && plan['expected'].present? &&
      allowed.include?(plan['id'])
  end

  def receipt_plan
    plan = { 'operation_id' => @operation.id }
    keys = CHECKS[@operation.id]
    return plan unless keys && @command.values.keys.sort == (keys + ['id']).sort

    id = @command.values.fetch('id')
    plan.merge('id' => id, 'expected' => evidence(id, @command.values))
  end

  def evidence(id, row)
    values = row.values_at(*CHECKS.fetch(@operation.id))
    material = [@origin, @unit.id, @member.user_id, @operation.id, id, values]
    key = Rails.application.key_generator.generate_key('jrc/brd/readback/v1', 32)
    OpenSSL::HMAC.hexdigest('SHA256', key, material.to_json)
  end

  def compare_receipt(record, plan)
    conflict! unless latest?(record)

    Pabx::BrdInventory.new(@account).with_catalog(@account.telephony_integration) do |client, mapping|
      probe = JrcContactCenter::BrdSubmission::PROBES.fetch(@operation.id)
      row = read_probe(client, mapping, probe, { 'id' => plan.fetch('id') }).fetch(:row)
      ActiveSupport::SecurityUtils.secure_compare(plan.fetch('expected'), evidence(plan['id'], row))
    end
  end
end
