# frozen_string_literal: true

class Api::V1::Accounts::Crm::BackofficeOrdersController < Api::V1::Accounts::Crm::SalesOrdersController
  private

  def customer_segment_scope(relation, module_key: 'backoffice')
    super(relation, module_key: module_key)
  end

  def order_scope
    JrcBackoffice::ContractAccess.new(account: crm_scope, actor: Current.user).orders(shared: true)
  end

  def allowed_order_statuses(_order)
    []
  end
end
