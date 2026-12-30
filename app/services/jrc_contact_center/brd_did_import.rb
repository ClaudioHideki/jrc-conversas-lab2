# frozen_string_literal: true

# Verify a new DID in a separate customer read, after the operator session closes.
# An import conflict must never replay or undo the provider submission.
module JrcContactCenter::BrdDidImport
  private

  def import_created_did
    return false unless @rule['resources'].include?('numbers')

    item = Pabx::BrdInventory.new(@account).with_catalog(@account.telephony_integration) do |client, mapping|
      Pabx::BrdCatalog.new(mapping).number_by_id(client, @operator_probe.created_id)
    end
    return false unless item && item[:did] == @command.values.fetch('alias')

    JrcContactCenter::AuthorityTransaction.call(account: @account, member: @member) do
      current!(lock: true)
      allowed?(nil) && store_created_did(item)
    end
  rescue JSON::ParserError, Pabx::Error, Pundit::NotAuthorizedError, ActiveRecord::ActiveRecordError, JrcContactCenter::OperationError
    false
  end

  def store_created_did(item)
    numbers = JrcContactCenter::PabxEntry.where(account: @account, resource: 'numbers', origin: @origin)
    return false if numbers.exists?(external_id: item.fetch(:id))
    return false if numbers.find_each.any? { |entry| JSON.parse(entry.content)['did'] == item[:did] }

    numbers.create!(external_id: item.fetch(:id), unit: @unit, scope_snapshot: @scope, content: item.to_json)
    true
  end
end
