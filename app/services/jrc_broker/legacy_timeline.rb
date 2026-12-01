class JrcBroker::LegacyTimeline
  class InvalidCursor < StandardError; end

  PAGE_SIZE = 20
  CURSOR_TTL = 15.minutes
  CURSOR_PURPOSE = 'jrc-legacy-timeline'.freeze
  IDENTITY_REFRESH_BUDGET = 2.seconds
  IDENTITY_REFRESH_INTERVAL = 30.seconds
  MESSAGE_METADATA = <<~SQL.squish.freeze
    CASE
      WHEN json_typeof(messages.content_attributes) = 'object' THEN messages.content_attributes::jsonb
      WHEN json_typeof(messages.content_attributes) = 'string'
       AND pg_input_is_valid(messages.content_attributes #>> '{}', 'jsonb')
        THEN (messages.content_attributes #>> '{}')::jsonb
      ELSE '{}'::jsonb
    END
  SQL

  def self.configured?(conversation)
    JrcBroker::Configuration.enabled? && !binding_for(conversation).nil?
  end

  def self.binding_for(conversation)
    JrcBroker::LegacyTimelineBinding.lookup(ENV[JrcBroker::LegacyTimelineBinding::ENV_KEY],
                                            account_id: conversation.account_id, inbox_id: conversation.inbox_id)
  end

  def initialize(conversation:, user:)
    @conversation = conversation
    @account = conversation.account
    @user = user
  end

  def page(before:)
    return [[], nil] unless load_authorized_origin

    rows = original_messages
    if before.present?
      time, id = read_cursor(before)
      rows = rows.where('(messages.created_at, messages.id) < (?, ?)', time, id)
    end
    records = rows.reorder(created_at: :desc, id: :desc).limit(PAGE_SIZE + 1).to_a
    page = records.first(PAGE_SIZE)
    next_cursor = cursor_for(page.last) if records.length > PAGE_SIZE
    return [[], nil] unless @binding.matches_legacy?(@legacy_inbox.reload) && authorized_target? &&
                            unique_contact_inbox(@legacy_inbox.id) == @legacy_contact_inbox_id

    duplicate_ids = verified_duplicates(page)
    payloads = page.reverse.map do |message|
      payload(message, duplicate_ids.fetch([message.message_type, message.source_id], []))
    end
    [payloads, next_cursor]
  end

  def attachment(attachment_id)
    return unless attachment_id.to_s.match?(/\A[1-9]\d{0,18}\z/) && load_authorized_origin

    attachment = Attachment.where(account_id: @account.id, message_id: original_messages.select(:id)).find_by(id: attachment_id)
    attachment.file if attachment && attachment_readable?(attachment)
  end

  private

  def load_authorized_origin
    return false unless @user.is_a?(User) && JrcBroker::Configuration.enabled?

    @binding = self.class.binding_for(@conversation)
    return false unless @binding

    @legacy_inbox = @account.inboxes.find_by(id: @binding.legacy_inbox_id)
    return false unless @binding.matches_legacy?(@legacy_inbox)

    @legacy_contact_inbox_id = unique_contact_inbox(@legacy_inbox.id)
    @legacy_contact_inbox_id.present? && authorized_target?(refresh_identity: true)
  end

  def authorized_target?(refresh_identity: false)
    contact_inbox = @conversation.contact_inbox
    return false unless contact_inbox && contact_inbox.inbox_id == @conversation.inbox_id && contact_inbox.contact_id == @conversation.contact_id
    return false unless unique_contact_inbox(@conversation.inbox_id) == contact_inbox.id
    return false if JrcBroker::GroupContactAccess.new(account: @account, user: @user).group?(@conversation.contact)

    active = JrcBrokerInboxBinding.enabled_for_account(@account).find_by(inbox_id: @conversation.inbox_id)
    return true if @binding.matches_current?(active)

    refresh_identity && active && refresh_current_identity(active)
  end

  def refresh_current_identity(active)
    account_user = @account.account_users.find_by(user_id: @user.id)
    policy = JrcBrokerPolicy.new({ account: @account, user: @user, account_user: account_user }, active)
    return false unless @binding.refreshable_current?(active) && policy.status?

    key = "jrc-legacy-timeline:identity-refresh:#{active.id}:#{@binding.revision}"
    if Redis::Alfred.set(key, true, nx: true, ex: IDENTITY_REFRESH_INTERVAL.to_i)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + IDENTITY_REFRESH_BUDGET
      JrcBroker::Control.new(account: @account, user: @user, account_user: account_user, binding: active).status(deadline: deadline)
    end
    @binding.matches_current?(active.reload)
  rescue JrcBroker::Client::Error, ActiveRecord::RecordNotFound, Redis::BaseError, ConnectionPool::TimeoutError
    false
  end

  def unique_contact_inbox(inbox_id)
    ids = ContactInbox.where(inbox_id: inbox_id, contact_id: @conversation.contact_id).limit(2).pluck(:id)
    ids.first if ids.one?
  end

  def original_messages
    origin = @account.conversations.joins(:contact_inbox).where(inbox_id: @legacy_inbox.id, contact_id: @conversation.contact_id,
                                                              contact_inbox_id: @legacy_contact_inbox_id)
                     .where(contact_inboxes: { inbox_id: @legacy_inbox.id, contact_id: @conversation.contact_id })
                     .where("contact_inboxes.source_id NOT LIKE '%@g.us%'")
                     .where("conversations.additional_attributes->>'jrc_broker_historical' IS DISTINCT FROM 'true'")
    visible = Conversations::PermissionFilterService.new(origin, @user, @account).for_read

    @account.messages.where(conversation_id: visible.select(:id), inbox_id: @legacy_inbox.id, private: false, message_type: [:incoming, :outgoing])
            .where(created_at: @binding.valid_from...@binding.cutover_at)
            .where("(#{MESSAGE_METADATA})->>'jrc_broker_historical' IS DISTINCT FROM 'true'")
            .includes(:conversation, :sender, attachments: { file_attachment: :blob })
  end

  def payload(message, duplicate_ids)
    media = message.attachments.filter_map { |attachment| readable_attachment(attachment) }
    {
      id: message.id, inbox_id: @legacy_inbox.id, conversation_id: @conversation.display_id,
      legacy_origin_conversation_id: message.conversation.display_id,
      content: message.content, content_type: 'text', status: message.status, created_at: message.created_at.to_i,
      message_type: message.message_type_before_type_cast, private: false, content_attributes: {}, additional_attributes: {},
      sender: sender_of(message), attachments: media, legacy_history: true, legacy_inbox_name: @legacy_inbox.name,
      legacy_created_at: message.created_at.utc.iso8601(6), legacy_attachment_unavailable: media.size < message.attachments.size,
      legacy_duplicate_message_ids: duplicate_ids
    }
  end

  def verified_duplicates(page)
    proof = @binding.legacy_history_account_identity
    source_ids = page.filter_map { |message| message.source_id.presence }.uniq
    return {} unless proof && source_ids.present?

    provider_id = "(#{MESSAGE_METADATA})->>'jrc_broker_provider_message_id'"
    copies = @conversation.messages.where(account_id: @account.id, inbox_id: @conversation.inbox_id, private: false)
                          .where("(#{MESSAGE_METADATA})->>'jrc_broker_historical' = 'true'")
                          .where("(#{MESSAGE_METADATA})->>'jrc_broker_history_account_identity' = ?", proof)
                          .where("(#{provider_id}) IN (?)", source_ids)
                          .where("coalesce((#{MESSAGE_METADATA})->>'jrc_broker_participant_jid', '') = ''")
                          .reorder(nil)
                          .group(:message_type, Arel.sql(provider_id))
                          .having('count(*) = 1')
                          .pluck(Arel.sql('messages.message_type AS legacy_message_type'), Arel.sql(provider_id), Arel.sql('MIN(messages.id)'))
    copies.to_h { |type, source_id, id| [[Message.message_types.key(type), source_id], [id]] }
  end

  def sender_of(message)
    sender = message.sender
    { id: sender.id, name: sender.name, type: message.sender_type.to_s.downcase } if sender&.respond_to?(:name)
  end

  def readable_attachment(attachment)
    return unless attachment_readable?(attachment)

    blob = attachment.file.blob
    path = "/api/v1/accounts/#{@account.id}/conversations/#{@conversation.display_id}/legacy_history/attachments/#{attachment.id}"
    { id: attachment.id, message_id: attachment.message_id, file_type: attachment.file_type, legacy_download_url: path,
      extension: attachment.extension, filename: blob.filename.to_s, file_size: blob.byte_size }
  end

  def attachment_readable?(attachment)
    return false unless attachment.account_id == @account.id && attachment.file.attached? && !attachment.service_desk_protected?
    return false unless %w[image audio video file].include?(attachment.file_type)

    !JrcServiceDesk::ProtectedBlobAccess.new(blob: attachment.file.blob, user: @user).protected?
  end

  def verifier
    Rails.application.message_verifier(CURSOR_PURPOSE)
  end

  def cursor_scope
    [@account.id, @user.id, @conversation.id, @binding.revision]
  end

  def cursor_for(row)
    verifier.generate([cursor_scope, row.created_at.utc.iso8601(6), row.id], purpose: CURSOR_PURPOSE, expires_in: CURSOR_TTL)
  end

  def read_cursor(token)
    raise InvalidCursor unless token.is_a?(String) && token.bytesize <= 2048

    value = verifier.verified(token, purpose: CURSOR_PURPOSE)
    raise InvalidCursor unless value.is_a?(Array) && value.length == 3 && value[0] == cursor_scope

    time = Time.iso8601(value[1])
    id = value[2]
    raise InvalidCursor unless time >= @binding.valid_from && time < @binding.cutover_at && id.is_a?(Integer) && id.positive?

    [time, id]
  rescue ArgumentError, TypeError
    raise InvalidCursor
  end
end
