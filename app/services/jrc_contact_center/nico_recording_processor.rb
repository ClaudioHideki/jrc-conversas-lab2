# frozen_string_literal: true

# A native recording input adapter for the existing analysis engine. It does
# not create privileged destination actions, a provider or a parallel analysis store.
class JrcContactCenter::NicoRecordingProcessor < JrcVoiceQuality::Processor
  def initialize(account:, member:, recording_id:, guard: nil)
    @source = JrcContactCenter::NicoRecordingSource.new(account: account, member: member, recording_id: recording_id, guard: guard)
    super(account: account, user: member.user, credential: nil, call: { unique_id: @source.call_id })
  end

  def call
    if Account.connection.transaction_open?
      raise JrcContactCenter::OperationError, 'native_recording_requires_independent_transaction'
    end

    @source.prepare_attempt!
    result = super
    @source.authorize!
    result
  end

  def provenance
    @source.provenance
  end

  private

  def validate_call!
    @source.authorize!
    raise JrcVoiceQuality::RecordingError.new('Chamada sem identificador.', code: :missing_call_id) if call_id.blank?
    raise JrcVoiceQuality::ConfigurationError.new('Supabase nao configurado.', code: :supabase_not_configured) unless @supabase.configured?
    return if @openai.configured?

    raise JrcVoiceQuality::TranscriptionError.new('Configure o provedor de IA desta conta.', code: :openai_not_configured)
  end

  def process_call
    @source.authorize!
    super
  rescue Pundit::NotAuthorizedError, ActiveRecord::RecordNotFound, JrcContactCenter::OperationError
    update_error_status
    raise
  end

  def download_recording(registered_call_id)
    @source.with_audio { |download| process_recording(download, registered_call_id) }
  end

  def transcribe(download)
    @source.authorize!
    super
  end

  def persist_transcription(transcript, registered_call_id)
    @source.authorize!
    super
  end

  def analyze(transcript, timing)
    @source.authorize!
    super
  end

  def persist_analysis(analysis, registered_call_id)
    @source.authorize!
    super
  end

  def call_metadata
    @source.metadata
  end
end
