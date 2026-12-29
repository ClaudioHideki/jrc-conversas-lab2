# frozen_string_literal: true

# Translate a typed Control Desk form. There is no client-provided path, verb,
# accountcode, credential, tenant, audio URL or arbitrary provider payload.
class JrcContactCenter::PabxPublicationPlan
  TYPES = { 'extensions' => 'R', 'queues' => 'Q', 'ivr' => 'U', 'audio' => 'A', 'hours' => 'T', 'custom' => 'P' }.freeze
  DID_FIELDS = { 'extensions' => 'ramais', 'queues' => 'filas', 'audio' => 'audios', 'ivr' => 'uras',
                 'hours' => 'times', 'custom' => 'regras' }.freeze
  IVR_FIELDS = { 'extensions' => 'ramal', 'queues' => 'queue', 'ivr' => 'ura', 'hours' => 'horario' }.freeze

  def initialize(resource, options, input)
    @resource = resource
    @options = options
    @input = input
    @links = []
    @source = @options.option(resource, input['source']) if input['source'].present?
    @id = @source&.fetch('external_id')
    invalid! if %w[numbers queues].include?(resource) && !@source
  end

  def call
    fields = case @resource
             when 'audio' then audio
             when 'hours' then hours
             when 'extensions' then extension
             when 'queues' then queue
             when 'numbers' then number
             when 'ivr' then ivr
             else invalid!
             end
    { 'resource' => @resource, 'external_id' => @id, 'fields' => fields, 'kind' => @kind, 'media' => @media, 'number' => @number,
      'source' => @source, 'links' => @links, 'operation' => @id ? 'update' : 'create' }.compact
  end

  private

  def invalid!
    raise JrcContactCenter::OperationError, 'invalid_pabx_publication'
  end

  def value(key, pattern = nil)
    raw = @input[key]
    invalid! unless raw.is_a?(String) || raw.is_a?(Integer)
    str = raw.to_s.strip
    invalid! unless str.size.between?(1, 80) && !str.match?(/[[:cntrl:]]/) && (!pattern || str.match?(pattern))

    str
  end

  def choice(key, list)
    selected = value(key)
    invalid! unless list.include?(selected)
    selected
  end

  def link(resource, local)
    record = resource == 'hours' ? @options.option(resource, local, routing: true) : @options.option(resource, local)
    invalid! if !record['external_id'] || (resource == @resource && record['external_id'] == @id)
    invalid! if resource == 'audio' && record['kind'] != 'aud'

    @links << record.merge('resource' => resource)
    record['external_id'].to_i
  end

  def extension
    trunk = value('trunk', /\A[1-9][0-9]{0,14}\z/).to_i
    invalid! unless Array(@options.rule['trunks']).include?(trunk)
    number = value('extension', /\A[0-9]{3,4}\z/)
    invalid! if @source && @source['name'] != number

    # Unspecified dial restrictions default to open at the provider.
    blocks = %w[bloqfixo bloqcel bloqinterno bloqintl].index_with { |key| choice(key, %w[0 1]) }
    invalid! if blocks['bloqintl'] != '1'
    blocks.merge!(extension_options)
    blocks.merge!(forwarding(number)) if @input['forwarding'].present?
    blocks.merge('tronco' => trunk, 'ramal' => number, 'ddd' => value('area', /\A[0-9]{2}\z/), 'alias_name' => value('name'))
  end

  def forwarding(number)
    mode = choice('forwarding', %w[0 R Q E])
    return { 'sigame' => '0' } if mode == '0'

    target = forward_target(mode, number)
    conditions = @input['forward_when']
    invalid! unless conditions.is_a?(Array) && conditions.any? && conditions.uniq == conditions && (conditions - %w[O D N]).empty?

    fields = { 'sigame' => mode, Pabx::BrdExtensionGuard::DESTINATIONS.fetch(mode) => target, 'fw_qdo' => conditions }
    fields['segsqdo'] = value('forward_after', /\A[1-9]\d{0,3}\z/).to_i if conditions.include?('N')
    fields
  end

  def forward_target(mode, number)
    target = @input['forward_target']
    return link('queues', target).to_s if mode == 'Q'

    if mode == 'E'
      digits = value('forward_target', /\A[1-9]\d{7,14}\z/)
      invalid! unless Array(@options.rule['forward_numbers']).include?(digits)
      return digits
    end

    link('extensions', target)
    destination = @links.last
    invalid! if destination['name'] == number
    destination['verified_technical'] = @options.technical_number(destination['name'])
  end

  def extension_options
    values = @input.slice(*Pabx::BrdExtensionGuard::OPTIONAL.keys).compact_blank
    selected = values.delete('expediente')
    if selected
      invalid! unless selected.to_s.match?(/\A[1-9]\d{0,17}\z/)
      shift = @options.entries('hours').find(selected)
      values['expediente'] = shift.external_id.to_s
      @links << { 'resource' => 'hours', 'external_id' => shift.external_id.to_s, 'name' => JSON.parse(shift.content).fetch('name') }
    end
    Pabx::BrdExtensionGuard.options(values)
  end

  def number
    @number = JSON.parse(@options.entries('numbers').find(@source.fetch('id')).content).fetch('did')
    kind = choice('destination', DID_FIELDS.keys)
    fields = { 'did_destino' => TYPES.fetch(kind), DID_FIELDS.fetch(kind) => link(kind, @input['target']) }
    fields['obs'] = value('name') if @input['name'].present? && @input['name'] != @source['description']
    fields
  end

  def queue
    members = @input['members']
    invalid! unless members.is_a?(Array) && members.size.between?(1, 100)
    agents = members.map { |id| link('extensions', id) }
    invalid! unless agents.uniq.size == agents.size

    fields = { 'descricao' => @source['name'], 'qId' => value('extension', /\A[0-9]{3,4}\z/),
               'record' => choice('record', %w[0 1]), 'strategy' => choice('strategy', %w[ringall random rrmemory linear]),
               'qtimeout' => choice('wait', %w[0 15 45 90 120 180]), 'announce_position' => choice('position', %w[yes no]),
               'musiconhold' => choice('music', %w[default not custom] + @options.category_ids),
               'ringinuse' => choice('busy', %w[0 1]), 'selectto' => agents }
    fields['announce'] = link('audio', @input['audio']) if @input['audio'].present?
    unless fields['qtimeout'] == '0'
      kind = choice('destination', %w[extensions queues])
      fields['redir'] = kind == 'extensions' ? 'R' : 'F'
      fields[kind == 'extensions' ? 'redirRamal' : 'redirFila'] = link(kind, @input['target'])
    end
    fields
  end

  def ivr
    keys = @input['routes']
    invalid! unless keys.is_a?(Array) && keys.size.between?(1, 11)
    routes = keys.map do |route|
      invalid! unless route.is_a?(Hash) && route['key'].to_s.match?(/\A(?:[0-9]|99)\z/)
      kind = route['type']
      next { 'op' => route['key'].to_i, 'redir' => 'F', 'funcao_interna' => 'hangup' } if kind == 'hangup'

      invalid! unless IVR_FIELDS.key?(kind)
      redirect = kind == 'hours' ? 'H' : TYPES.fetch(kind)
      { 'op' => route['key'].to_i, 'redir' => redirect, IVR_FIELDS.fetch(kind) => link(kind, route['target']) }
    end
    invalid! unless routes.pluck('op').uniq.size == routes.size

    { 'descricao' => value('name'), 'audio' => link('audio', @input['audio']), 'timeout' => value('timeout', /\A(?:[1-9]|10)\z/).to_i,
      'repeticao' => value('repeat', /\A[1-5]\z/).to_i, 'ddr' => choice('ddr', %w[0 1]).to_i, 'opcao' => routes }
  end

  def hours
    days = @input.fetch('days', [])
    invalid! unless days.is_a?(Array) && days.size.between?(1, 7) && days.all? { |d| d.to_s.match?(/\A[0-6]\z/) }
    days = days.map(&:to_i).uniq.sort
    week = days & (1..5).to_a
    fields = { 'nome' => value('name'), 'semana' => week }
    fields.merge!(period('')) if week.any?
    fields.merge!(period('_saturday')).merge!('sabado' => '6') if days.include?(6)
    fields.merge!(period('_sunday')).merge!('domingo' => '0') if days.include?(0)
    fields
  end

  def period(suffix)
    from, to = %w[start end].map { |key| value(key + suffix, /\A(?:[01]\d|2[0-3]):[0-5]\d\z/) }
    invalid! unless from < to
    { "hour_ini#{suffix}" => from, "hour_fin#{suffix}" => to }
  end

  def audio
    @kind = @source ? @source['kind'] : choice('kind', %w[aud moh])
    invalid! unless %w[aud moh].include?(@kind)
    unless @source
      version = @options.media(@input['asset'])
      @media = { 'asset' => version.audio_asset_id, 'version' => version.id, 'sha256' => version.sha256,
                 'mime' => version.content_type, 'size' => version.byte_size, 'inspection' => version.latest_inspection.id }
    end
    fields = { 'alias' => value('name') }
    fields['categoria_id'] = choice('category', @options.category_ids).to_i if @kind == 'moh' && @input['category'].present?
    fields
  end
end
