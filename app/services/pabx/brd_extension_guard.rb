# frozen_string_literal: true

# Never replay a provider object. Only carry forward known, non-credential
# settings. A mailbox or an incomplete forwarding rule needs manual review.
class Pabx::BrdExtensionGuard
  OPTIONAL = {
    'gravacao' => /\A[YN]\z/, 'identify' => /\A\+?\d{3,20}\z/, 'expediente' => /\A\d{1,15}\z/,
    'pinCode' => /\A[YN]\z/, 'hubId' => /\A\d{1,20}\z/, 'exactStatus' => /\A[01]\z/,
    'movidesk_status' => /\A(active|inactive)\z/, 'movidesk_queue' => /\A\d{1,15}\z/
  }.freeze
  DESTINATIONS = { 'R' => 'sigameto_ramal', 'Q' => 'sigameto_fila', 'E' => 'sigameto_exten' }.freeze
  ROUTING = (DESTINATIONS.values + %w[fw_qdo segsqdo sigame]).freeze

  def self.options(input)
    invalid = input.keys - OPTIONAL.keys
    raise Pabx::Error, 'INVALID_REQUEST' if invalid.any?

    input.to_h do |key, value|
      raise Pabx::Error, 'INVALID_REQUEST' unless OPTIONAL.fetch(key).match?(value.to_s)

      [key, key == 'movidesk_queue' ? value.to_i : value.to_s]
    end
  end

  def initialize(row)
    @row = row
  end

  def retained(fields)
    options = @row.slice(*OPTIONAL.keys).reject { |_, value| value.to_s.empty? }
    previous = forwarding
    self.class.options(options).except(*fields.keys).merge(fields.key?('sigame') ? {} : previous)
  end

  private

  def conflict!
    raise JrcContactCenter::OperationError.new('pabx_catalog_changed', status: :conflict)
  end

  def forwarding
    mode = @row['sigame'].to_s
    return { 'sigame' => '0' } if mode == '0' && DESTINATIONS.values.none? { |key| @row[key].present? }

    key = forward_key(mode)
    conditions = forward_conditions
    route = { 'sigame' => mode, key => @row[key].to_s, 'fw_qdo' => conditions }
    return route unless conditions.include?('N')

    conflict! unless @row['segsqdo'].to_s.match?(/\A[1-9]\d{0,3}\z/)
    route.merge('segsqdo' => @row['segsqdo'].to_i)
  end

  def forward_key(mode)
    key = DESTINATIONS[mode]
    conflict! unless key && @row[key].to_s.match?(/\A\+?\d{1,20}\z/)
    conflict! if (DESTINATIONS.values - [key]).any? { |field| @row[field].present? }
    key
  end

  def forward_conditions
    conditions = @row['fw_qdo']
    conflict! unless conditions.is_a?(Array) && conditions.any? && conditions.uniq == conditions && (conditions - %w[O D N]).empty?
    conditions
  end
end
