# frozen_string_literal: true

class Pabx::BrdResourcePages < Pabx::BrdPages
  COMMON = %w[id accountcode updated_at].freeze
  FIELDS = {
    'numbers' => %w[alias did via forward_alias obs tipo status did_destino ramais filas uras audios times regras can_delete],
    'audio' => %w[alias type categoria_id created_at],
    'hours' => %w[nome],
    'ivr' => %w[nome audio_id timeout repeticao ddr next interacao tipo can_delete],
    'queues' => %w[name qId descricao strategy timeout wrapuptime qtimeout weight record ringinuse musiconhold
                   announce_position redirto announce redir redirRamal redirFila]
  }.freeze

  def initialize(client, path, verify, resource)
    super(client, path, verify)
    @resource = resource
  end

  private

  def envelope(data)
    invalid! unless data.is_a?(Array) || data.is_a?(Hash)
    data
  end

  def fields(row, keys)
    invalid! unless row.is_a?(Hash)
    @verify.call(row) if row.key?('accountcode')
    result = row.slice(*keys)
    invalid! if result.values.any? { |v| v.is_a?(Array) || v.is_a?(Hash) }
    result
  end

  def project(row)
    result = fields(row, COMMON + FIELDS.fetch(@resource))
    menu(result, row) if @resource == 'ivr'
    queue(result, row) if @resource == 'queues'
    result
  end

  def menu(result, row)
    result['audio'] = fields(row['audio'], %w[id alias]) if row['audio']
    options = row.fetch('opcoes', [])
    invalid! unless options.is_a?(Array) && options.size <= 100
    result['opcoes'] = options.map do |option|
      route = fields(option, %w[id opcao redir via idioma timeout default])
      route['forward_num'] = 'hangup' if option['forward_num'] == 'hangup'
      route['destino'] = fields(option['destino'], %w[id tipo]) if option['destino']
      route
    end
  end

  def queue(result, row)
    result['selectto'] = selected_members(row['selectto']) if row.key?('selectto')
    return unless row.key?('membros')

    invalid! unless row['membros'].is_a?(Array)
    result['membros'] = row['membros'].map do |member|
      item = fields(member, %w[queue_name penalty paused uniqueid])
      item['ramal'] = fields(member['ramal'], %w[id name]) if member['ramal']
      item
    end
  end

  def selected_members(ids)
    invalid! unless ids.is_a?(Array) && ids.all? { |id| id.to_s.match?(/\A[1-9]\d{0,14}\z/) }

    ids
  end
end
