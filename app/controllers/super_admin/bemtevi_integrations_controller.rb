# frozen_string_literal: true

class SuperAdmin::BemteviIntegrationsController < SuperAdmin::ApplicationController
  before_action :no_store
  before_action :selected_connection, except: :index

  def index
    @accounts = Account.order(:name, :id)
    @account = params[:account_id].present? ? @accounts.find(params[:account_id]) : @accounts.first
    return unless @account

    @units = JrcBemtevi::Integration.eligible_units(@account).ordered
    @unit = params[:business_unit_id].present? ? @units.find(params[:business_unit_id]) : @units.first
    return unless @unit

    @connection = connection
    return unless @connection&.synced_at

    pending = @connection.customers.where.not(link_state: 'linked')
    @review_total = pending.count
    @page = params.fetch(:page, 1).to_i.clamp(1, 1 + ([@review_total - 1, 0].max / 25))
    @review = pending.order(:id).offset((@page - 1) * 25).limit(25)
  end

  def save_configuration
    values = params.require(:bemtevi).permit(:base_url, :token, :enabled).to_h
    values.delete('token') if values['token'].blank?
    row = @connection || scope.new(business_unit: @unit)
    row.with_lock do
      row.update!(values)
    end
    redirect_to settings_path, notice: message('saved')
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique, ActiveRecord::Encryption::Errors::Base
    redirect_to settings_path, alert: message('invalid_configuration')
  end

  def test_connection
    return redirect_to(settings_path, alert: message('missing_configuration')) unless @connection&.eligible?

    JrcBemtevi::Client.new(@connection).fetch(:plans)
    redirect_to settings_path, notice: message('connected')
  rescue JrcBemtevi::Client::Error => e
    redirect_to settings_path, alert: message("errors.#{e.message}", default: message('test_failed'))
  rescue ActiveRecord::Encryption::Errors::Base
    redirect_to settings_path, alert: message('invalid_configuration')
  end

  def synchronize
    if @connection&.enabled? && JrcBemtevi::Synchronization.new(@connection).enqueue!
      redirect_to settings_path, notice: message('queued')
    else
      redirect_to settings_path, alert: message('not_queued')
    end
  end

  private

  def no_store
    response.headers['Cache-Control'] = 'no-store'
    response.headers['X-Content-Type-Options'] = 'nosniff'
  end

  def selected_connection
    @account = Account.find(params[:account_id])
    @unit = JrcBemtevi::Integration.eligible_units(@account).find(params[:business_unit_id])
    @connection = connection
  end

  def scope
    JrcBemtevi::Integration.where(account_id: @account.id)
  end

  def connection
    scope.find_by(business_unit_id: @unit.id)
  end

  def settings_path
    super_admin_bemtevi_integrations_path(account_id: @account.id, business_unit_id: @unit.id)
  end

  def message(key, **options)
    I18n.t("super_admin.bemtevi.#{key}", **options)
  end
end
