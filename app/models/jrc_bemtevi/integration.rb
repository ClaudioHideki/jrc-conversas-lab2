# frozen_string_literal: true

class JrcBemtevi::Integration < ApplicationRecord
  self.table_name = 'jrc_bemtevi_integrations'
  self.filter_attributes += [:token]

  belongs_to :account
  belongs_to :business_unit, class_name: 'JrcCrm::BusinessUnit', optional: true
  belongs_to :service_desk_unit, class_name: 'JrcServiceDesk::Unit', optional: true
  has_many :customers, class_name: 'JrcBemtevi::Customer', dependent: :delete_all

  encrypts :token, support_unencrypted_data: false

  normalizes :base_url, with: ->(value) { value.strip.delete_suffix('/') }
  validates :base_url, presence: true, length: { maximum: 512 }
  validates :token, format: { with: /\A[!-~]{1,256}\z/ }
  validates :radius_agent_code, numericality: { only_integer: true, greater_than: 0, less_than: 2**31 }, allow_nil: true
  validates :business_unit_id, :service_desk_unit_id, uniqueness: { scope: :account_id }, allow_nil: true
  validate :https_url
  validate :active_unit_belongs_to_account
  before_update :invalidate_previous_source

  def eligible?
    return false unless account&.active? && (business_unit_id.nil? ^ service_desk_unit_id.nil?)

    if service_desk_unit_id
      self.class.service_desk_scope?(account) && self.class.eligible_service_desk_units(account).exists?(id: service_desk_unit_id)
    else
      self.class.eligible_units(account).exists?(id: business_unit_id)
    end
  end

  def unit
    service_desk_unit || business_unit
  end

  def self.service_desk_scope?(account)
    account.feature_enabled?(JrcServiceDesk::FEATURE_FLAG) && !account.jrc_crm_business_units.where.not(company_id: nil).exists?
  end

  def self.eligible_service_desk_units(account)
    JrcServiceDesk::Unit.joins(:operator_company).where(account_id: account.id, active: true)
                        .where(jrc_service_desk_operator_companies: { account_id: account.id, active: true })
  end

  def self.eligible_units(account)
    companies = account.master_companies.where(relationship_type: 'internal', active: true)
    account.jrc_crm_business_units.active.where(company_id: companies.select(:id))
  end

  private

  def https_url
    return if JrcBemtevi::Client.valid_url?(base_url)

    errors.add(:base_url, :invalid)
  end

  def active_unit_belongs_to_account
    return if eligible?

    errors.add(:base, :invalid)
  end

  def invalidate_previous_source
    source_changed = will_save_change_to_base_url? || will_save_change_to_token? || will_save_change_to_radius_agent_code?
    return unless source_changed || will_save_change_to_enabled?

    self.run_id = nil
    self.sync_state = 'idle'
    self.sync_error = nil
    self.sync_error_source = nil
    self.requested_at = nil
    self.synced_at = nil if source_changed
  end
end
