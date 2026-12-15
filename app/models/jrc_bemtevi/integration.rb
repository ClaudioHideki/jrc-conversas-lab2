# frozen_string_literal: true

class JrcBemtevi::Integration < ApplicationRecord
  self.table_name = 'jrc_bemtevi_integrations'
  self.filter_attributes += [:token]

  belongs_to :account
  belongs_to :business_unit, class_name: 'JrcCrm::BusinessUnit'
  has_many :customers, class_name: 'JrcBemtevi::Customer', dependent: :delete_all

  encrypts :token, support_unencrypted_data: false

  normalizes :base_url, with: ->(value) { value.strip.delete_suffix('/') }
  validates :base_url, presence: true, length: { maximum: 512 }
  validates :token, format: { with: /\A[!-~]{1,256}\z/ }
  validates :business_unit_id, uniqueness: { scope: :account_id }
  validate :https_url
  validate :active_unit_belongs_to_account
  before_update :invalidate_previous_source

  def eligible?
    account.active? && self.class.eligible_units(account).exists?(id: business_unit_id)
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
    return if account && self.class.eligible_units(account).exists?(id: business_unit_id)

    errors.add(:business_unit, :invalid)
  end

  def invalidate_previous_source
    return unless will_save_change_to_base_url? || will_save_change_to_token? || will_save_change_to_enabled?

    self.run_id = nil
    self.sync_state = 'idle'
    self.sync_error = nil
    self.requested_at = nil
    self.synced_at = nil if will_save_change_to_base_url? || will_save_change_to_token?
  end
end
