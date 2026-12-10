# frozen_string_literal: true

class Api::V1::Accounts::JrcServiceDesk::AssetCategoriesController < Api::V1::Accounts::JrcServiceDesk::OperationsController
  FIELDS = %w[name description parent_id icon color tracking position active field_definitions status_transitions].freeze

  def index
    authorize ::JrcServiceDesk::OperationalResource, :index?
    values = ::JrcServiceDesk::Input.attributes(query_values, %w[unit_id])
    unit = context.unit_scope.find(::JrcServiceDesk::Input.id(values.fetch('unit_id')))
    items = unit.asset_categories.where(account_id: Current.account.id).order(:position, :id)
    counts = policy_scope(::JrcServiceDesk::OperationalResource).where(unit: unit, resource_kind: 'asset')
                                                                .group(:asset_category_id, :operational_status).sum(:physical_quantity)
    render json: base_payload.merge(unit_id: unit.id.to_s, can_manage: context.administrator?,
                                    items: items.map { |row| category_payload(row, counts) })
  end

  def create
    save_category
  end

  def update
    save_category(params[:category_id])
  end

  private

  def save_category(id = nil)
    authorize ::JrcServiceDesk::OperationalResource, :index?
    raise Pundit::NotAuthorizedError unless context.administrator?

    values = body_values(%w[unit_id category expected_lock_version])
    attributes = ::JrcServiceDesk::Input.attributes(values.fetch('category'), FIELDS)
    unit = context.unit_scope.find(::JrcServiceDesk::Input.id(values.fetch('unit_id')))
    category = unit.with_lock do
      rows = unit.asset_categories.where(account_id: Current.account.id)
      row = id ? rows.find(::JrcServiceDesk::Input.id(id)) : rows.new
      if id && row.lock_version != ::JrcServiceDesk::Input.version(values.fetch('expected_lock_version'))
        raise ActiveRecord::StaleObjectError.new(row, 'update')
      end

      if attributes.key?('parent_id')
        parent = attributes.delete('parent_id')
        row.parent = parent.present? ? rows.find(::JrcServiceDesk::Input.id(parent)) : nil
      end
      row.assign_attributes(attributes)
      changes = row.changes.except('created_at', 'updated_at')
      row.save!
      if changes.present?
        Audited::Audit.create!(auditable: row, associated: unit, user: context.user, action: id ? 'update' : 'create',
                               audited_changes: changes, request_uuid: SecureRandom.uuid)
      end
      row
    end
    render json: base_payload.merge(unit_id: unit.id.to_s, category: category_payload(category, {}))
  end

  def context
    @context ||= ::JrcServiceDesk::OperationalContext.new(pundit_user)
  end

  def category_payload(row, counts)
    amounts = counts.select { |(category_id, _), _| category_id == row.id }
    row.attributes.slice(*FIELDS, 'lock_version').merge(
      id: row.id.to_s, parent_id: row.parent_id&.to_s, count: amounts.values.sum,
      in_use: counts.fetch([row.id, 'in_use'], 0), stock: counts.fetch([row.id, 'stock'], 0)
    ).except('parent_id')
  end
end
