# frozen_string_literal: true

class AddServiceDeskAssetCategories < ActiveRecord::Migration[7.1]
  COMMON_FIELDS = [
    ['department', 'Setor', 'text'], ['delivery_date', 'Data de entrega', 'date'], ['glpi_reference', 'Registro GLPI', 'text'],
    ['unit_value', 'Valor unitário', 'money'], ['purchase_invoice', 'Nota fiscal', 'text'], ['supplier', 'Fornecedor', 'text'],
    ['custody_reference', 'Termo de responsabilidade', 'text']
  ].freeze
  COMPUTER_FIELDS = [
    ['processor', 'Processador', 'text'], ['memory', 'Memória RAM', 'text'], ['storage', 'Armazenamento', 'text'], ['it_user', 'Usuário de TI', 'text']
  ].freeze
  MOBILE_FIELDS = [
    ['imei', 'IMEI', 'text'], ['color', 'Cor', 'text'], ['backup_email', 'E-mail de backup', 'email'], ['validation', 'Equipamento validado', 'boolean']
  ].freeze
  CONNECTION = [['connection_type', 'Tipo de conexão', 'text']].freeze
  CATEGORIES = [
    ['Celulares', 'smartphone', 'individual', MOBILE_FIELDS + [['did', 'DID', 'text'], ['chip', 'Chip', 'text']]],
    ['Notebooks', 'laptop', 'individual', COMPUTER_FIELDS + [['device_type', 'Tipo', 'text']]],
    ['Computadores e CPUs', 'server', 'individual', COMPUTER_FIELDS + [['device_identifier', 'Identificação do dispositivo', 'text']]],
    ['Monitores', 'monitor', 'individual', [['screen_inches', 'Polegadas', 'decimal']]],
    ['Tablets e iPads', 'tablet', 'individual', MOBILE_FIELDS + [['storage', 'Armazenamento', 'text']]],
    ['Headsets', 'headphones', 'both', CONNECTION], ['Teclados', 'keyboard', 'both', CONNECTION],
    ['Mouses', 'mouse', 'both', CONNECTION], ['Webcams', 'webcam', 'both', CONNECTION],
    ['Carregadores de celular', 'plug', 'both', [['charger_type', 'Tipo', 'text'], ['power', 'Potência', 'text'], ['compatibility', 'Compatibilidade', 'text']]],
    ['Outros equipamentos', 'box', 'both', []]
  ].freeze

  def change
    create_table :jrc_service_desk_asset_categories do |t|
      t.references :account, null: false, foreign_key: true, index: false
      t.references :unit, null: false, foreign_key: { to_table: :jrc_service_desk_units }, index: false
      t.references :parent, foreign_key: { to_table: :jrc_service_desk_asset_categories }, index: true
      t.string :name, null: false, limit: 100
      t.text :description
      t.string :icon, null: false, default: 'box'
      t.string :color, null: false, default: 'blue'
      t.string :tracking, null: false, default: 'individual'
      t.integer :position, null: false, default: 0
      t.boolean :active, null: false, default: true
      t.jsonb :field_definitions, null: false, default: []
      t.integer :lock_version, null: false, default: 0
      t.timestamps
      t.index %i[account_id unit_id name], unique: true, name: 'jrc_sd_asset_category_name'
    end

    change_table :jrc_service_desk_operational_resources, bulk: true do |t|
      t.references :asset_category, foreign_key: { to_table: :jrc_service_desk_asset_categories }, index: { name: 'jrc_sd_resource_asset_category' }
      t.jsonb :custom_values, null: false, default: {}
      t.string :operational_status
      t.integer :physical_quantity, null: false, default: 1
    end
    add_check_constraint :jrc_service_desk_operational_resources, 'physical_quantity >= 0', name: 'jrc_sd_asset_quantity_nonnegative'

    reversible do |dir|
      dir.up do
        seed_categories
      end
    end
  end

  private

  def seed_categories
    CATEGORIES.each_with_index do |(name, icon, tracking, definitions), position|
      fields = (COMMON_FIELDS + definitions).map do |key, label, type|
        { key: key, name: label, type: type, active: true, searchable: type == 'text',
          filterable: true, importable: true, exportable: true }
      end
      execute <<~SQL
        INSERT INTO jrc_service_desk_asset_categories
          (account_id, unit_id, name, icon, tracking, position, field_definitions, created_at, updated_at)
        SELECT account_id, id, #{connection.quote(name)}, #{connection.quote(icon)}, #{connection.quote(tracking)},
          #{position}, #{connection.quote(fields.to_json)}::jsonb, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
        FROM jrc_service_desk_units
      SQL
    end
  end
end
