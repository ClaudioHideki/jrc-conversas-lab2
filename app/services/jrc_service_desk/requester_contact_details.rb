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

  # A directory address can belong to an existing native contact. Use it for
  # replies only when both addresses and the name agree on one visible person.
  def self.matching_reply_contact(requester, channel, context:, details: call(requester), lock: false)
    field = address_field(channel)
    return if requester.account_id != context.account.id || requester[field].present?
    return if JrcCustomers::RequesterIdentity.reason(requester)

    email, phone = normalized_addresses(details)
    return unless email && phone

    matches = JrcCustomers::IdentityResolver.new(account: context.account)
                                            .call(email: email, phone: phone, country: 'BR', exclude_id: requester.id).limit(2).ids
    return unless matches.one?

    visible = JrcServiceDesk::RequesterDirectory.new(context).visible_contacts
    people = JrcBroker::GroupContactAccess.new(account: context.account, user: context.user).excluding_groups(visible)
    people = people.lock if lock
    contact = JrcCustomers::RequesterIdentity.people(people).find_by(id: matches.first)
    return unless contact && contact[field].present? && Pundit.policy!(context.to_h, contact).show?
    return unless requester.name.to_s.squish.casecmp?(contact.name.to_s.squish) && requester.name.present?

    contact if normalized_addresses(call(contact)) == [email, phone]
  end

  def self.normalized_addresses(details)
    [JrcCustomers::Identity.email(details['email']), JrcCustomers::Identity.phone(details['phone_number'], country: 'BR')]
  end
  private_class_method :normalized_addresses
end
