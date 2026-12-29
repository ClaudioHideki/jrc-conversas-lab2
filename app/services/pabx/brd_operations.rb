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
    spec.fetch('fields', {}).merge(identifiers.index_with { 'identifier' })
  end

  def recording?
    %w[C108 C110 C111 C114 C115].include?(id)
  end

  def describe
    if recording?
      return spec.slice('area', 'title', 'mode').merge('id' => id, 'fields' => { 'record_id' => 'integer' },
                                                      'required' => ['record_id'], 'operator' => false)
    end
    if id == 'C011'
      return { 'id' => id, 'area' => 'Sessão', 'mode' => 'read', 'fields' => { 'two_factor_code' => 'private' }, 'required' => ['two_factor_code'],
               'operator' => false, 'title' => 'Autenticar integração com segundo fator' }
    end
    spec.slice('area', 'title', 'mode', 'required', 'choices').merge('id' => id, 'fields' => fields, 'operator' => operator?)
  end

  def prepare(input)
    raise Pabx::Error, 'FORBIDDEN' unless direct?

    Pabx::BrdForm.new(self, input).call
  end
end
