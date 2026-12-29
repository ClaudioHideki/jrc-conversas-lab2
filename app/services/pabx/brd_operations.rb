# frozen_string_literal: true

# Immutable inventory from the two OpenAPI documents. Transport, authorization
# and exposure of response fields are independent of the provider's schemas.
class Pabx::BrdOperations
  CATALOG = JSON.parse(Rails.root.join('config/brd/operations.json').read, freeze: true)
  DIRECT = %w[read write].freeze
  attr_reader :id, :spec

  def initialize(id)
    @id = id
    @spec = CATALOG.fetch(id) { raise Pabx::Error, 'INVALID_REQUEST' }
  end

  def operator?
    id.start_with?('A')
  end

  def direct?
    DIRECT.include?(spec['mode'])
  end

  def writing?
    spec['mode'] == 'write'
  end

  def identifiers
    spec.fetch('path').scan(/\{(\w+)\}/).flatten
  end

  def fields
    identifiers.index_with { 'identifier' }.merge(spec.fetch('fields', {}))
  end

  def describe
    spec.slice('area', 'title', 'mode', 'required', 'choices').merge('id' => id, 'fields' => fields, 'operator' => operator?)
  end

  def prepare(input)
    raise Pabx::Error, 'FORBIDDEN' unless direct?

    Pabx::BrdForm.new(self, input).call
  end
end
