# frozen_string_literal: true

class CreateJrcBemteviIntegration < ActiveRecord::Migration[7.1]
  def change
    create_table :jrc_bemtevi_integrations do |t|
      t.references :account, null: false, index: false, foreign_key: { on_delete: :cascade }
      t.references :business_unit, null: false, index: false, foreign_key: { to_table: :jrc_crm_business_units, on_delete: :cascade }
      t.string :base_url, null: false
      t.text :token, null: false
      t.boolean :enabled, null: false, default: false
      t.string :sync_state, null: false, default: 'idle'
      t.string :sync_error
      t.uuid :run_id
      t.datetime :requested_at
      t.datetime :synced_at
      t.timestamps
      t.index %i[account_id business_unit_id], unique: true, name: 'index_jrc_bemtevi_integrations_on_scope'
    end

    create_table :jrc_bemtevi_customers do |t|
      t.references :integration, null: false, index: false, foreign_key: { to_table: :jrc_bemtevi_integrations, on_delete: :cascade }
      t.references :company, index: false, foreign_key: { on_delete: :nullify }
      t.string :customer_code, null: false
      t.string :cnpj, limit: 14
      t.string :link_state, null: false
      t.jsonb :details, null: false, default: {}
      t.uuid :run_id, null: false
      t.timestamps
      t.index %i[integration_id customer_code], unique: true, name: 'index_jrc_bemtevi_customers_on_code'
      t.index %i[integration_id company_id], name: 'index_jrc_bemtevi_customers_on_company'
      t.index %i[integration_id cnpj], name: 'index_jrc_bemtevi_customers_on_cnpj'
    end
  end
end
