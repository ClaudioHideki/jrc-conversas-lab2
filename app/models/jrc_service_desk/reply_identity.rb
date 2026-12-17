# frozen_string_literal: true

class JrcServiceDesk::ReplyIdentity < JrcServiceDesk::TicketRecord
  self.filter_attributes += %i[address reason revocation_reason]

  scope :active, -> { where(revoked_at: nil) }

  belongs_to :requester, class_name: '::Contact', optional: true
  belongs_to :recipient, class_name: '::Contact', optional: true
  belongs_to :inbox, class_name: '::Inbox', optional: true
  belongs_to :conversation, class_name: '::Conversation', optional: true
  belongs_to :confirmed_by_membership, class_name: 'JrcServiceDesk::UnitMembership'
  belongs_to :revoked_by_membership, class_name: 'JrcServiceDesk::UnitMembership', optional: true

  validates :channel, inclusion: { in: %w[email whatsapp] }
  validates :origin, inclusion: { in: %w[service_desk server] }
  validates :address, :fingerprint, presence: true
  validates :reason, length: { in: 3..500 }
  validates :revocation_reason, length: { in: 3..500 }, if: :revoked_at?
  validate :scope_is_consistent

  def self.lock_contacts(ticket, recipient_id)
    Contact.where(account_id: ticket.account_id, id: [ticket.requester_id, recipient_id]).order(:id).lock.load
  end

  protected

  def ownership_columns
    super + %i[requester_id recipient_id inbox_id conversation_id confirmed_by_membership_id channel address scope_snapshot fingerprint origin reason]
  end

  private

  def scope_is_consistent
    if new_record?
      %i[requester recipient inbox].each { |name| errors.add(name, :required) unless public_send(name) }
      %i[requester recipient inbox conversation].each { |name| validate_account_reference(name) }
      validate_actor_reference(:confirmed_by_membership)
      errors.add(:requester, :invalid) if requester_id != ticket.requester_id
    end
    validate_actor_reference(:revoked_by_membership) if will_save_change_to_revoked_at?
    errors.add(:recipient, :invalid) if requester_id == recipient_id
    return unless new_record? && conversation
    return if conversation.contact_id == recipient_id && conversation.inbox_id == inbox_id

    errors.add(:conversation, :invalid)
  end
end
