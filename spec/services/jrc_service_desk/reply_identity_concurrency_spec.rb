# frozen_string_literal: true

require 'rails_helper'

RSpec.describe JrcServiceDesk::ReplyIdentityService, :sd_concurrency do
  self.use_transactional_tests = false
  include JrcServiceDeskConcurrency
  include_context 'JRC Service Desk domain'

  it 'records only one confirmation and one revocation under concurrent submissions' do
    sd_as_admin!
    ticket = sd_ticket
    suffix = SecureRandom.hex(8)
    inbox = create(:channel_email, account: sd_account, email: "support-#{suffix}@example.test",
                                   forward_to_email: "forward-#{suffix}@example.test").inbox
    create(:inbox_member, inbox: inbox, user: sd_user)
    address = 'shared-mailbox@example.test'
    sd_contact.contact_points.create!(account: sd_account, kind: 'email', value: address)
    recipient = create(:contact, account: sd_account, email: address)
    scope = { ticket_id: ticket.id, inbox_id: inbox.id }
    context = sd_context

    confirm = -> { described_class.new(user_context: context).confirm(**scope, recipient_id: recipient.id, reason: 'Verified mailbox') }
    confirmations = concurrently([confirm, confirm])
    expect(confirmations).to all(include(status: 'confirmed'))
    expect(confirmations.pluck(:id).uniq.size).to eq(1)
    identity_id = confirmations.first.fetch(:id)

    revoke = -> { described_class.new(user_context: context).revoke(**scope, identity_id: identity_id, reason: 'Mailbox reassigned') }
    revocations = concurrently([revoke, revoke])
    expect(revocations).to all(include(id: identity_id, status: 'revoked'))
    expect(JrcServiceDesk::ReplyIdentity.where(ticket: ticket).count).to eq(1)
    expect(ticket.ticket_events.where(event_type: %w[reply_identity_confirmed reply_identity_revoked]).pluck(:event_type))
      .to contain_exactly('reply_identity_confirmed', 'reply_identity_revoked')
  end
end
