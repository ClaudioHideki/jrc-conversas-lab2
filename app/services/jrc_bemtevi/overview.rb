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

    access = JrcOperator::Access.new(account: @account, user: @user)
    access.authorize!('read')
    cnpj = JrcCustomers::TaxIdentifier.normalize(@company.tax_id)
    integrations = visible_integrations(access)
    integrations.map { |connection| present(connection, cnpj) }
  rescue Pundit::NotAuthorizedError
    []
  end

  private

  def visible_integrations(access)
    integration = JrcBemtevi::Integration
    connections = integration.where(account_id: @account.id, enabled: true)
    if integration.service_desk_scope?(@account)
      context = JrcServiceDesk::OperationalContext.new(account: @account, user: @user, account_user: access.member!)
      return connections.none unless context.native_operator?

      connections.where(service_desk_unit_id: context.unit_scope.select(:id)).includes(:service_desk_unit)
    else
      coverage = JrcCrm::CorporateCoverage.new(account: @account, user: @user)
      units = integration.eligible_units(@account).where(id: coverage.unit_ids)
      connections.where(business_unit_id: units.select(:id)).includes(:business_unit)
    end
  end

  def present(connection, cnpj)
    unit = connection.unit
    result = {
      unit_id: unit.id, unit: unit.name, synced_at: connection.synced_at, sync_state: connection.sync_state,
      reference_date: Time.current.in_time_zone(@account.reporting_timezone).to_date.iso8601,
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
