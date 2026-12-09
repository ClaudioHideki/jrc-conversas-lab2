# frozen_string_literal: true

require 'digest'

# Coordination only, never a listening/provider grant. Shared by native manual
# requests and future ending requests, without holding an Account row lock over
# HTTP. The caller must authorize the current actor and exact recording.
class JrcVoiceQuality::CallProcessingLock
  LOCK_SQL = 'SELECT pg_try_advisory_lock(?)'
  UNLOCK_SQL = 'SELECT pg_advisory_unlock(?)'

  def initialize(account_id:, call_id:)
    unless account_id.is_a?(Integer) && account_id.positive? && call_id.is_a?(String) && call_id.present?
      raise JrcVoiceQuality::ConfigurationError.new('Identidade da chamada indisponivel.', code: :configuration_missing)
    end

    identity = ['jrc_voice_quality_processing_v1', account_id, call_id]
    @key = Digest::SHA256.digest(identity.to_json).unpack1('q>')
  end

  def call
    ApplicationRecord.connection_pool.with_connection do |connection|
      locked = connection.select_value(ApplicationRecord.sanitize_sql_array([LOCK_SQL, @key]))
      unless locked == true
        raise JrcVoiceQuality::RecordingError.new('Ja existe uma analise em andamento para esta chamada.', code: :analysis_in_progress)
      end

      begin
        yield
      ensure
        released = connection.select_value(ApplicationRecord.sanitize_sql_array([UNLOCK_SQL, @key]))
        raise ActiveRecord::StatementInvalid, 'Native call analysis lock could not be released' unless released == true
      end
    end
  end
end
