# Shared authority for callback-free history receivers. Call only inside a transaction.
class JrcBroker::HistoryScope
  Result = Struct.new(:account, :inbox, :integration, :binding, keyword_init: true)

  def initialize(authority, allow_standby: false)
    @authority = authority
    @allow_standby = allow_standby
  end

  def call(inbox_id, organization_id, integration_id)
    @authority.authorize!(lock: true)
    account = @authority.account
    raise ActiveRecord::RecordNotFound unless JrcBroker::Configuration.enabled? && account.feature_enabled?('jrc_broker')
    raise ArgumentError, 'identity' unless [organization_id, integration_id].all? { |value| JrcBroker::HistoryImport::UUID.match?(value.to_s) }

    registered_scope(account, inbox_id, organization_id, integration_id)
  end

  private

  def registered_scope(account, inbox_id, organization_id, integration_id)
    integration = JrcBrokerIntegration.lock('FOR SHARE').find_by!(account_id: account.id)
    binding = JrcBrokerInboxBinding.lock('FOR SHARE').find_by(account_id: account.id, inbox_id: Integer(inbox_id))
    return standby_scope!(account, integration, Integer(inbox_id), organization_id, integration_id) unless binding

    raise ArgumentError, 'scope' unless integration.organization_id == organization_id && binding.integration_id == integration_id

    inbox = account.inboxes.lock('FOR SHARE').where(channel_type: 'Channel::Api').find(binding.inbox_id)
    Result.new(account: account, inbox: inbox, integration: integration, binding: binding).freeze
  end

  # An explicit text import grant never becomes a binding for live traffic, media or control.
  def standby_scope!(account, integration, inbox_id, organization_id, integration_id)
    expected = [organization_id, integration_id, account.id, inbox_id, integration.destination_revision].join('/')
    raise ActiveRecord::RecordNotFound unless @allow_standby && ENV['JRC_BROKER_STANDBY_TARGET'] == expected
    raise ActiveRecord::RecordNotFound unless integration.organization_id == organization_id
    raise ActiveRecord::RecordNotFound if JrcBrokerInboxBinding.exists?(account_id: account.id, integration_id: integration_id)

    inbox = account.inboxes.lock('FOR SHARE').where(channel_type: 'Channel::Api').find(inbox_id)
    channel = Channel::Api.lock('FOR SHARE').find_by!(account_id: account.id, id: inbox.channel_id)
    origin = JrcBroker::Configuration.allowed_origin!(integration.broker_origin)
    callback = "#{origin}/v1/integrations/chatwoot/#{integration_id}/events"
    raise ActiveRecord::RecordNotFound unless channel.webhook_url == callback && channel.secret.present?

    Result.new(account: account, inbox: inbox, integration: integration, binding: nil).freeze
  rescue JrcBroker::Configuration::InvalidConfiguration
    raise ActiveRecord::RecordNotFound
  end
end
