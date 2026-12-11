# frozen_string_literal: true

class JrcContactCenter::AudioSynthesisGeneration
  def initialize(context:)
    @access = JrcContactCenter::AudioSynthesisAccess.new(context: context)
    @receipts = JrcContactCenter::AudioSynthesisReceipts.new(access: @access)
  end

  def call(unit_id:, key:, parameters:)
    raise JrcAi::SpeechSynthesis::Error, :speech_requires_independent_execution if ApplicationRecord.connection.transaction_open?

    record, claimed = @receipts.claim!(unit_id: unit_id, key: key, parameters: parameters)
    return record unless claimed

    authorize = proc do
      @access.transaction do
        current = @access.find!(unit_id: record.unit_id, key: record.idempotency_key)
        current.state == 'processing'
      end
    end
    JrcContactCenter::AudioSynthesisClient.new(account: @access.library.account).with_audio(
      parameters: record.input_parameters, authorize: authorize, expected_fingerprint: record.configuration_fingerprint
    ) do |upload, provenance|
      JrcContactCenter::AudioSynthesisReceive.new(access: @access).call(record: record, upload: upload, provenance: provenance)
    end
  rescue StandardError => error
    @receipts.failed!(record, error) if claimed
    raise
  end
end
