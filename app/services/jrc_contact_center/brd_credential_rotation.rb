# frozen_string_literal: true

# Only the signed-in owner can rotate an already provisioned device. Never
# distribute an existing password or write a credential to a catalog entry.
class JrcContactCenter::BrdCredentialRotation
  def initialize(account:, user_id:, unit:, source:, domain:)
    @account = account
    @user_id = user_id
    @unit = unit
    @scope = source.fetch(:scope)
    @origin = source.fetch(:origin)
    @domain = domain
  end

  def bind!(client, mapping, external_id)
    items, rows = Pabx::BrdCatalog.new(mapping).validated_pairs(client, 'extensions')
    item, row = items.zip(rows).find { |entry, _| entry[:id] == external_id }
    forbidden! unless item && mapping.matches?(row['accountcode'])

    @technical = row['name'].to_s
    @number = mapping.extension_number(@technical)
    forbidden! unless @number && @number == item[:name]
    forbidden! unless unique_device?(rows)

    @external_id = external_id
    @binding = binding_for(false)
    { snapshot: @binding }
  end

  def check!
    forbidden! unless @binding && binding_for(true) == @binding
  end

  def apply!(reply)
    value = reply['nova_senha'] if reply.is_a?(Hash)
    raise Pabx::Error, 'INVALID_RESPONSE' unless value.is_a?(String) && value.match?(/\A[!-~]{8,128}\z/)

    check!
    @credential.update!(password: value)
  end

  private

  def unique_device?(rows)
    rows.one? { |other| other['name'].to_s == @technical }
  end

  def binding_for(lock)
    row = JrcContactCenter::PabxEntry.where(account: @account, unit: @unit, scope_snapshot: @scope,
                                            resource: 'extensions', origin: @origin).lock(lock).find_by!(external_id: @external_id)
    forbidden! unless JSON.parse(row.content)['name'] == @number
    relation = @account.sip_credentials.where(username: @technical, sip_domain: @domain)
    @credential = relation.lock(lock).find_by!(user_id: @user_id, enabled: true)
    forbidden! unless @domain.present? && relation.count == 1 && [@number, @technical].include?(@credential.extension)

    [row.id, row.updated_at, @credential.id, @credential.updated_at, @technical]
  end

  def forbidden!
    raise Pundit::NotAuthorizedError
  end
end
