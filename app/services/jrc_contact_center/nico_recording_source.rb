# frozen_string_literal: true

require 'digest'
require 'tempfile'

# Reuses the real PABX recording and native double scope. No guessed URLs,
# provider aliases, telephone matching or account mutex across provider I/O.
class JrcContactCenter::NicoRecordingSource
  Download = Struct.new(:tempfile, :filename, :content_type, keyword_init: true)
  TYPES = { 'audio/wav' => 'wav', 'audio/x-wav' => 'wav', 'audio/mpeg' => 'mp3', 'audio/ogg' => 'ogg',
            'audio/flac' => 'flac', 'audio/webm' => 'webm', 'audio/mp4' => 'm4a' }.freeze

  attr_reader :account_id, :user_id, :call_id, :recording_id, :call_session_id

  def initialize(account:, member:, recording_id:, guard: nil)
    raise ArgumentError, 'An additional guard must be an internal authority callback' unless guard.nil? || guard.is_a?(Proc)

    @account = account
    @member = member
    @account_id = account.id
    @user_id = member&.user_id
    @recording_id = identifier!(recording_id)
    @guard = guard
    @reader = JrcContactCenter::QualityReviewSource.new(account: account, member: member, action: :recordings_listen)
    with_current_record do |record, call|
      @record = record
      @call_session_id = call.id
      @call_id = record.external_unique_id
      @pin = identity(record, call)
      @metadata = metadata_for(record, call)
      @binding = binding_for(record, call)
    end
  end

  def prepare_attempt!
    @audio_sha256 = nil
    authorize!
  end

  def authorize!
    with_current_record { true }
  end

  def metadata
    authorize!
    @metadata.deep_dup
  end

  def provenance
    authorize!
    @binding.deep_dup.merge('observed_audio_sha256' => @audio_sha256, 'audio_read_for_execution' => @audio_sha256.present?)
  end

  def with_audio
    raise ArgumentError, 'An owned recording consumer is required' unless block_given?
    if Account.connection.transaction_open?
      raise JrcContactCenter::OperationError, 'native_recording_requires_independent_transaction'
    end

    authorize!
    result = Pabx::Provider.new(@account.telephony_integration).recording(@record)
    authorize!
    body = audio_body!(result)
    audit_source_read!
    output = with_download(body) { |download| yield download }
    authorize!
    output
  rescue Pabx::Error
    raise JrcVoiceQuality::RecordingError.new('Nao foi possivel validar a gravacao no PABX.', code: :native_recording_unavailable)
  end

  private

  def with_current_record
    @reader.with_record(@recording_id) do |record, call|
      validate_current_source!(record, call)
      yield record, call
    end
  end

  def validate_current_source!(record, call)
    raise Pundit::NotAuthorizedError if @guard && !@guard.call(record, call)
    raise JrcContactCenter::OperationError, 'nico_call_not_ended' unless call.status == 'ended' && call.ended_at
    return unless @pin && !ActiveSupport::SecurityUtils.secure_compare(@pin, identity(record, call))

    raise JrcContactCenter::OperationError.new('quality_analysis_source_changed', status: :conflict)
  end

  def identity(record, call)
    integration = @account.telephony_integration
    fields = record.attributes.slice(*JrcContactCenter::QualityReviewSource::RECORD_FIELDS)
    fields['synced_at'] = record.synced_at&.utc&.iso8601(6)
    values = [@account.id, fields, call.id, call.current_unit_id, call.current_queue_id,
              call.status, call.ended_at.utc.iso8601(6), integration.id, Pabx::Settings.new(integration).fingerprint]
    Digest::SHA256.hexdigest(JSON.generate(values))
  end

  def metadata_for(record, call)
    dto = JrcContactCenter::RecordedCalls.new(account: @account, member: @member).present(record)
    { account_id: @account.id, user_id: @user_id, call_id: record.external_unique_id,
      arquivo_audio: "native-recording-#{record.id}", telefone_origem: record.caller, telefone_destino: record.callee,
      ramal: record.extension, agente: dto[:attendant]&.fetch(:name), direction: record.direction,
      duracao_segundos: record.duration_seconds, data_chamada: call.started_at.utc.iso8601(6) }
  end

  def binding_for(record, call)
    { 'schema_version' => 1, 'account_id' => @account.id.to_s, 'provider' => record.provider,
      'external_tenant' => record.external_tenant, 'call_id' => record.external_unique_id,
      'recording_id' => record.id.to_s, 'call_session_id' => call.id.to_s,
      'unit_id' => call.current_unit_id&.to_s, 'queue_id' => call.current_queue_id&.to_s,
      'recording_reference_sha256' => Digest::SHA256.hexdigest(record.recording_reference.to_s) }
  end

  def audio_body!(result)
    body = result.fetch(:body)
    unless body.is_a?(String) && body.bytesize.positive?
      raise JrcVoiceQuality::RecordingError.new('Gravacao nativa indisponivel.', code: :recording_unavailable)
    end
    if body.bytesize > JrcVoiceQuality::Processor::MAX_AUDIO_BYTES
      raise JrcVoiceQuality::RecordingError.new('Gravacao nativa excede o limite permitido.', code: :recording_too_large)
    end

    body
  end

  def with_download(body)
    Tempfile.create(['jrc-cc-native-nico-', '.audio']) do |file|
      file.binmode
      file.write(body)
      file.flush
      file.rewind
      @audio_sha256 = Digest::SHA256.file(file.path).hexdigest
      type = Marcel::MimeType.for(file)
      extension = TYPES[type]
      raise JrcVoiceQuality::RecordingError.new('Formato nativo nao suportado.', code: :unsupported_audio) unless extension

      yield Download.new(tempfile: file, filename: "native-recording-#{@recording_id}.#{extension}", content_type: type)
    end
  end

  def audit_source_read!
    with_current_record do |record, call|
      Audited.audit_class.create!(
        auditable: record, associated: @account, user: @member.user, action: 'read',
        comment: 'jrc_contact_center_recording_access_v1', audited_changes: {
          'schema_version' => 1, 'operation' => 'analysis_source', 'call_session_id' => call.id.to_s
        }.merge(JrcContactCenter::RecordingAudit.scope_fields(call))
      )
    end
  end

  def identifier!(value)
    valid = (value.is_a?(String) || value.is_a?(Integer)) && value.to_s.match?(/\A[1-9][0-9]{0,18}\z/) &&
            value.to_i <= 9_223_372_036_854_775_807
    raise JrcContactCenter::OperationError, 'invalid_recording_request' unless valid

    value.to_s
  end
end
