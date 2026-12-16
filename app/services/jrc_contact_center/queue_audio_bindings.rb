# frozen_string_literal: true

# Reuses the native account mutex, current unit/queue scope, immutable audio versions and configuration audit.
class JrcContactCenter::QueueAudioBindings
  INPUT = %w[unit_id queue_id queue_revision idempotency_key reviewed status audio_reference].freeze

  def initialize(context:, unit_id:)
    @context = context.slice(:account, :account_user, :user)
    @unit_id = JrcServiceDesk::Input.id(unit_id)
    @library = JrcContactCenter::AudioLibraryAccess.new(context: @context)
  rescue ArgumentError
    raise JrcContactCenter::OperationError, 'invalid_queue_audio_binding'
  end

  def show(queue_id)
    @library.transaction { receipt(queue(queue_id)) }
  end

  def save!(input)
    validate_input!(input)
    @library.transaction do
      JrcServiceDesk::NativeExecutionContext.with(account: @library.account, account_user: @library.member, user: @library.actor) do
        record = queue(input.fetch('queue_id')).lock!
        write!(record, input)
        receipt(record.reload)
      end
    end
  end

  private

  def write!(record, input)
    reference = verify_audio!(input)
    previous = JrcContactCenter::QueueAudioBindingState.new(queue: record).call
    digest = JrcContactCenter::ConfigurationRevision.content_token(input)
    return check_replay!(previous, digest) if previous && previous.fetch('id') == input.fetch('idempotency_key')

    JrcContactCenter::ConfigurationRevision.check!(record, input.fetch('queue_revision'))
    check_catalog_selection!(record, reference, previous) if reference
    value = build(input, record, reference, digest)
    JrcContactCenter::QueueAudioBindingState.new(queue: record).validate!(value)
    record.update!(settings: record.settings.merge(JrcContactCenter::QueueAudioBindingState::KEY => value))
  end

  def check_catalog_selection!(record, reference, previous)
    retained = previous && previous['status'] == 'linked' ? previous.fetch('audio_reference') : nil
    selections = [{ reference: reference, previous: retained }]
    JrcContactCenter::AudioCatalogSelection.new(context: @context, unit_id: record.unit_id).call(selections)
  end

  def check_replay!(previous, digest)
    return if previous.fetch('request_digest') == digest

    raise JrcContactCenter::OperationError.new('queue_audio_identity_conflict', status: :conflict)
  end

  def queue(id)
    unit = @library.unit(@unit_id)
    @library.scope.queues.where(unit_id: unit.id).find(@library.identifier!(id))
  end

  def validate_input!(input)
    require_valid!(input.is_a?(Hash) && input.keys.all?(String) && input.keys.sort == INPUT.sort)
    require_valid!(input['reviewed'] == true && input['unit_id'] == @unit_id.to_s)
    require_valid!(input['queue_revision'].is_a?(String) && input['queue_revision'].match?(/\A[0-9a-f]{64}\z/))
    validate_intent!(input)
  end

  def validate_intent!(input)
    require_valid!(input['idempotency_key'].is_a?(String) && JrcContactCenter::CalendarCatalogState::UUID.match?(input['idempotency_key']))
    require_valid!(%w[linked unlinked].include?(input['status']))
    return require_valid!(input['audio_reference'].nil?) if input['status'] == 'unlinked'

    validate_reference_input!(input['audio_reference'])
  end

  def validate_reference_input!(reference)
    require_valid!(reference.is_a?(Hash) && reference.keys.sort == %w[asset_id sha256 version_id])
    require_valid!(reference.values.all?(String) && reference['sha256'].match?(/\A[0-9a-f]{64}\z/))
  end

  def require_valid!(valid)
    raise JrcContactCenter::OperationError, 'invalid_queue_audio_binding' unless valid
  end

  def verify_audio!(input)
    return if input.fetch('status') == 'unlinked'

    JrcContactCenter::IvrAudioReferences.new(context: @context, unit_id: @unit_id).call([input.fetch('audio_reference')]).fetch(0)
  rescue JrcContactCenter::OperationError => e
    codes = { 'invalid_ivr_graph' => 'invalid_queue_audio_binding', 'ivr_unavailable_audio' => 'queue_audio_unavailable',
              'ivr_audio_not_verified' => 'queue_audio_not_verified' }
    raise unless codes.key?(e.code)

    raise JrcContactCenter::OperationError.new(codes.fetch(e.code), status: e.status)
  end

  def build(input, record, reference, digest)
    { 'id' => input.fetch('idempotency_key'), 'unit_id' => record.unit_id.to_s, 'queue_id' => record.id.to_s,
      'request_digest' => digest, 'status' => input.fetch('status'), 'audio_reference' => reference,
      'actor_user_id' => @library.actor.id.to_s, 'actor_account_user_id' => @library.member.id.to_s,
      'recorded_at' => Time.current.iso8601(6), 'local_only' => true, 'provider_applied' => false }
  end

  def receipt(record)
    { 'queue_id' => record.id.to_s, 'unit_id' => record.unit_id.to_s, 'queue_name' => record.name,
      'queue_revision' => JrcContactCenter::ConfigurationRevision.token(record),
      'binding' => JrcContactCenter::QueueAudioBindingState.new(queue: record).call,
      'local_only' => true, 'provider_applied' => false, 'external_impact' => 'unknown' }
  end
end
