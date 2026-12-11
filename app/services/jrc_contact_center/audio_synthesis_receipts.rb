# frozen_string_literal: true

require 'digest'

# Claim commits before any provider I/O; a repeated key never creates another charged generation.
class JrcContactCenter::AudioSynthesisReceipts
  def initialize(access:)
    @access = access
    @library = access.library
  end

  def claim!(unit_id:, key:, parameters:)
    @access.validate_key!(key)
    @access.transaction do
      unit = @access.unit(unit_id)
      existing = @access.relation.lock.find_by(unit_id: unit.id, idempotency_key: key)
      next replay!(existing, parameters) if existing

      configuration = JrcAi::SpeechSynthesis::Configuration.new(account: @library.account).call
      JrcAi::SpeechSynthesis::Request.new(configuration: configuration).call(parameters)
      record = JrcContactCenter::AudioSynthesisRequest.create!(attributes(unit, key, parameters, configuration))
      [record, true]
    end
  end

  def cancel!(unit_id:, key:)
    blob = nil
    result = @access.transaction do
      record = @access.find!(unit_id: unit_id, key: key).lock!
      raise JrcContactCenter::OperationError.new('speech_already_saved', status: :conflict) if record.state == 'saved'

      blob = record.blob
      record.update!(state: 'cancelled', blob: nil, input_parameters: {}, provenance: {}) unless record.state == 'cancelled'
      record
    end
    JrcContactCenter::PrivateAudioBlob.clean_uncommitted(blob)
    result
  end

  # Limited technical outcome only. Permission loss must not trigger another request.
  def failed!(record, error)
    Account.find(record.account_id).with_lock do
      current = JrcContactCenter::AudioSynthesisRequest.where(account_id: record.account_id).lock.find(record.id)
      next unless current.state == 'processing'

      known = error.is_a?(JrcAi::SpeechSynthesis::Error) || error.is_a?(JrcContactCenter::OperationError)
      code = known ? error.code.to_s : 'speech_generation_unconfirmed'
      state = code == 'speech_provider_rejected' ? 'failed' : 'uncertain'
      current.update!(state: state, result_code: code)
    end
  rescue StandardError => failure
    Rails.logger.error("institutional_speech_outcome_recording_failed class=#{failure.class.name}")
  end

  private

  def replay!(record, parameters)
    @access.authorize!(record)
    raise JrcContactCenter::OperationError.new('speech_request_cancelled', status: :conflict) if record.state == 'cancelled'

    raise JrcContactCenter::OperationError.new('speech_request_key_conflict', status: :conflict) unless record.input_parameters == parameters

    [record, false]
  end

  def attributes(unit, key, parameters, configuration)
    identity = [@library.account.id, unit.id, @library.actor.id, parameters.sort.to_h]
    { account: @library.account, unit: unit, actor_user_id: @library.actor.id, actor_account_user_id: @library.member.id,
      provider_id: configuration.provider.id, idempotency_key: key, input_parameters: parameters,
      input_digest: Digest::SHA256.hexdigest(JSON.generate(identity)), configuration: configuration.descriptor.stringify_keys,
      configuration_fingerprint: configuration.fingerprint, scope_snapshot: @access.scope_for(unit), state: 'processing' }
  end
end
