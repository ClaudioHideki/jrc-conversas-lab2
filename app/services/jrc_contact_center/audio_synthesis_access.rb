# frozen_string_literal: true

# Generation receipts are private to the original native actor and exact corporate unit.
class JrcContactCenter::AudioSynthesisAccess
  attr_reader :library

  def initialize(context:)
    @library = JrcContactCenter::AudioLibraryAccess.new(context: context)
  end

  def transaction(&block)
    library.transaction(&block)
  end

  def unit(id)
    current = library.unit(id)
    raise ActiveRecord::RecordNotFound unless current.status == 'active'

    current
  end

  def scope_for(unit)
    JrcContactCenter::ConfigurationAuditSnapshot.capture(unit).fetch('scope')
  end

  def relation
    JrcContactCenter::AudioSynthesisRequest.where(account: library.account, unit_id: library.units.select(:id),
                                                 actor_user_id: library.actor.id, actor_account_user_id: library.member.id)
  end

  def find!(unit_id:, key:)
    validate_key!(key)
    record = relation.find_by!(unit_id: unit(unit_id).id, idempotency_key: key)
    authorize!(record)
    record
  end

  def authorize!(record)
    library.refresh!
    current = unit(record.unit_id)
    own = record.account_id == library.account.id && record.actor_user_id == library.actor.id &&
          record.actor_account_user_id == library.member.id
    raise ActiveRecord::RecordNotFound unless own && record.scope_snapshot == scope_for(current)

    true
  end

  def validate_key!(key)
    return if key.is_a?(String) && key.match?(/\A[A-Za-z0-9_-]{16,100}\z/)

    raise JrcAi::SpeechSynthesis::Error, :speech_request_key_invalid
  end
end
