class JrcBrokerHistoryReceipt < ApplicationRecord
  self.filter_attributes += [:origin_context]
  belongs_to :account
  belongs_to :inbox
  belongs_to :contact
  belongs_to :conversation
  belongs_to :message, optional: true

  def self.bound_chats(account)
    where(account_id: account.id, record_kind: 'CHAT')
      .joins('INNER JOIN jrc_broker_inbox_bindings b ON b.account_id=jrc_broker_history_receipts.account_id ' \
             'AND b.inbox_id=jrc_broker_history_receipts.inbox_id AND b.integration_id=jrc_broker_history_receipts.integration_id')
      .joins('INNER JOIN jrc_broker_integrations i ON i.account_id=b.account_id AND i.organization_id=jrc_broker_history_receipts.organization_id')
  end

  def self.current_chats(account)
    bound_chats(account).where(<<~SQL.squish)
        (jrc_broker_history_receipts.origin_context->>'instance_id' = b.instance_id::text
          AND jrc_broker_history_receipts.origin_context->>'destination_revision' = i.destination_revision::text)
        OR (jrc_broker_history_receipts.origin_context IS NULL
          AND ((b.updated_at <= jrc_broker_history_receipts.created_at AND i.updated_at <= jrc_broker_history_receipts.created_at)
            OR EXISTS (
              SELECT 1 FROM jrc_broker_history_receipts m
              WHERE m.account_id = b.account_id AND m.inbox_id = b.inbox_id AND m.integration_id = b.integration_id
                AND m.organization_id = i.organization_id AND m.record_kind = 'MESSAGE'
                AND m.conversation_id = jrc_broker_history_receipts.conversation_id
                AND m.history_account_identity = jrc_broker_history_receipts.history_account_identity
                AND m.broker_conversation_id = jrc_broker_history_receipts.broker_conversation_id
                AND m.origin_context->>'instance_id' = b.instance_id::text
                AND m.origin_context->>'destination_revision' = i.destination_revision::text
            )))
    SQL
  end

  def readonly?
    persisted?
  end
end
