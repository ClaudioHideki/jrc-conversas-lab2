# frozen_string_literal: true

# Contact channels are presentation/delivery data, never evidence of identity.
class JrcServiceDesk::RequesterContactDetails
  def self.call(contact)
    points = JrcCustomers::ContactPoint.where(account_id: contact.account_id, contact_id: contact.id).order(:id)
    email = points.find { |row| JrcCustomers::Identity::EMAIL_KINDS.include?(row.kind) }&.normalized_value
    phone = points.find { |row| JrcCustomers::Identity::PHONE_KINDS.include?(row.kind) }&.normalized_value
    { 'name' => contact.name, 'company_id' => contact.company_id,
      'email' => contact.email.presence || email, 'phone_number' => contact.phone_number.presence || phone }
  end

  def self.notification_recipient(contact, channel)
    value = call(contact).fetch(address_field(channel))
    return if value.blank?

    value unless shared_address?(contact, channel, value)
  end

  def self.address_field(channel)
    channel == 'email' ? 'email' : 'phone_number'
  end

  def self.shared_address?(contact, channel, address)
    lookup = channel == 'email' ? { email: address } : { phone: address }
    JrcCustomers::IdentityResolver.new(account: contact.account).call(**lookup, exclude_id: contact.id, country: 'BR').exists?
  end
end
