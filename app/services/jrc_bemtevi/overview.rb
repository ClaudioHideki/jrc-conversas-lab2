# frozen_string_literal: true

class JrcBemtevi::Overview
  MAX_DATA_AGE = 24.hours

  def initialize(account:, user:, company:)
    @account = account
    @user = user
    @company = company
  end

  def call
    return [] unless @company.account_id == @account.id && @account.feature_enabled?('jrc_operator')

    JrcOperator::Access.new(account: @account, user: @user).authorize!('read')
    cnpj = JrcCustomers::TaxIdentifier.normalize(@company.tax_id)
    coverage = JrcCrm::CorporateCoverage.new(account: @account, user: @user)
    units = JrcBemtevi::Integration.eligible_units(@account).where(id: coverage.unit_ids)
    integrations = JrcBemtevi::Integration.where(account_id: @account.id, enabled: true, business_unit_id: units.select(:id))
                                          .includes(:business_unit)
    integrations.map { |connection| present(connection, cnpj) }
  rescue Pundit::NotAuthorizedError
    []
  end

  private

  def present(connection, cnpj)
    result = {
      unit_id: connection.business_unit_id, unit: connection.business_unit.name, synced_at: connection.synced_at, sync_state: connection.sync_state,
      stale: connection.synced_at.present? && (connection.synced_at < MAX_DATA_AGE.ago || connection.sync_state == 'failed')
    }
    return result.merge(link_state: 'unavailable') if connection.synced_at.blank?
    return result.merge(link_state: 'not_linked') if cnpj.blank?

    records = connection.customers.where(cnpj: cnpj)
    customer = records.find_by(company_id: @company.id, link_state: 'linked') if @company.active? && @company.relationship_type != 'internal'
    return result.merge(link_state: records.exists? ? 'review' : 'not_linked') unless customer

    result.merge(link_state: 'linked', customer_code: customer.customer_code, cnpj: customer.cnpj, details: customer.details)
  end
end
