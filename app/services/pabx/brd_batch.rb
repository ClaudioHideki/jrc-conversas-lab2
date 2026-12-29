# frozen_string_literal: true

# The provider silently skips existing numbers. A mixed or ambiguous range
# should not be sent. A partial result must never lead to an automatic retry.
class Pabx::BrdBatch
  def initialize(values, mapping)
    initial = values.fetch('inicial')
    @numbers = Array.new(values.fetch('qtde')) { |index| (initial.to_i + index).to_s.rjust(initial.length, '0') }
    @mapping = mapping
  end

  def before(client)
    raise JrcContactCenter::OperationError.new('pabx_catalog_changed', status: :conflict) if occupied(client).any?

    { snapshot: @numbers }
  end

  def after(client)
    occupied(client).sort == @numbers.sort ? 'accepted' : 'uncertain'
  end

  private

  def occupied(client)
    entries, rows = Pabx::BrdCatalog.new(@mapping).validated_pairs(client, 'extensions')
    entries.zip(rows).filter_map do |entry, row|
      number = @mapping.extension_number(row['name'])
      valid = @mapping.matches?(row['accountcode']) && number && number == entry[:name]
      raise Pabx::Error, 'INVALID_RESPONSE' unless valid

      number if @numbers.include?(number)
    end
  end
end
