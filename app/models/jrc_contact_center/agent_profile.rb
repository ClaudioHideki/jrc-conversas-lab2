# frozen_string_literal: true

# Operational preferences only. Native grants, SIP ownership, schedules and
# queue membership remain the exclusive sources for their respective powers.
class JrcContactCenter::AgentProfile < JrcContactCenter::ApplicationRecord
  include JrcContactCenter::AdministrativeAuditable

  belongs_to :unit, class_name: 'JrcContactCenter::Unit'
  belongs_to :account_user
  belongs_to :team, optional: true, class_name: '::Team'
  belongs_to :sip_credential, optional: true, class_name: '::SipCredential'

  attr_readonly :account_id, :unit_id, :account_user_id, :scope_snapshot
  validates :account_user_id, uniqueness: { scope: %i[account_id unit_id] }
  validates :participation, inclusion: { in: %w[fixed dynamic] }
  validates :notes, length: { maximum: 200 }
  validates :voice_capacity, :chat_capacity, numericality: { only_integer: true, in: 0..100 }
  validate :local_sources
  validate :skill_names

  private

  def local_sources
    errors.add(:account, :invalid) unless unit&.account_id == account_id && account_user&.account_id == account_id
    if team_id && !(team&.account_id == account_id && TeamMember.exists?(team_id: team_id, user_id: account_user&.user_id))
      errors.add(:team, :invalid)
    end
    return unless sip_credential_id
    return if sip_credential&.account_id == account_id && sip_credential.user_id == account_user&.user_id

    errors.add(:sip_credential, :invalid)
  end

  def skill_names
    valid = skills.is_a?(Array) && skills.size <= 20 && skills.all? do |name|
      name.is_a?(String) && name.size.between?(1, 40) && name == name.strip && !name.match?(/[[:cntrl:]]/)
    end
    errors.add(:skills, :invalid) unless valid && skills.map(&:downcase).uniq.size == skills.size
  end
end
