# frozen_string_literal: true

# Paths and HTTP verbs come only from the client contract.
class Pabx::BrdCommand
  ROUTES = {
    'extensions' => 'admin/ramais', 'queues' => 'admin/filas', 'ivr' => 'admin/uras', 'hours' => 'admin/expediente',
    'numbers' => 'dids', 'audio' => 'admin/audios'
  }.freeze

  def initialize(plan, bytes: nil)
    @plan = plan
    @bytes = bytes
    @id = plan['external_id']
    raise Pabx::Error, 'INVALID_REQUEST' if @id && !@id.to_s.match?(/\A[1-9]\d{0,14}\z/)
    raise Pabx::Error, 'INVALID_REQUEST' if !@id && plan['resource'] == 'numbers'
  end

  REMOVAL_MESSAGES = {
    'extensions' => 'Ramal deletado com sucesso', 'numbers' => 'DID deletado com sucesso.', 'ivr' => 'URA excluída com sucesso.'
  }.freeze

  def self.deletion_confirmed?(resource, result)
    return false if result['error'].present? || result['errors'].present?

    result['message'] == REMOVAL_MESSAGES.fetch(resource) &&
      (!result.key?('success') || result['success'] == true) &&
      (!result.key?('status') || [true, 1, '1', 'ok', 'success'].include?(result['status']))
  end

  def deleting?
    return false unless @plan['operation'] == 'delete'
    raise Pabx::Error, 'INVALID_REQUEST' unless @id && REMOVAL_MESSAGES.key?(@plan['resource'])

    true
  end

  def verb
    return :delete if deleting?

    @id ? :put : :post
  end

  def path
    return "/api/v1/#{ROUTES.fetch(@plan['resource'])}/delete/#{@id}" if deleting?

    resource = @plan.fetch('resource')
    action = @id ? 'update' : 'store'
    if resource == 'audio'
      action += @plan.fetch('kind') == 'moh' ? '-musica-espera' : '-audio'
    end
    "/api/v1/#{ROUTES.fetch(resource)}/#{action}" + (@id ? "/#{@id}" : '')
  end

  def encode(headers)
    return nil if deleting?

    fields = @plan.fetch('retained', {}).merge(@plan.fetch('fields'))
    return fields.to_json unless @plan['resource'] == 'audio' && !@id

    encode_audio(headers, fields)
  end

  def encode_audio(headers, fields)
    media = @plan.fetch('media')
    raise Pabx::Error, 'INVALID_REQUEST' unless @bytes && Digest::SHA256.hexdigest(@bytes) == media.fetch('sha256')

    mime = media.fetch('mime')
    extension = { 'audio/wav' => 'wav', 'audio/mpeg' => 'mp3' }.fetch(mime)
    boundary = "jrc#{SecureRandom.hex(24)}"
    headers['Content-Type'] = "multipart/form-data; boundary=#{boundary}"
    body = "--#{boundary}\r\nContent-Disposition: form-data; name=\"alias\"\r\n\r\n#{fields.fetch('alias')}\r\n".b
    if fields['categoria_id']
      body << "--#{boundary}\r\nContent-Disposition: form-data; name=\"categoria_id\"\r\n\r\n#{fields.fetch('categoria_id')}\r\n".b
    end
    body << "--#{boundary}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"audio.#{extension}\"\r\n"
    body << "Content-Type: #{mime}\r\n\r\n" << @bytes.b << "\r\n--#{boundary}--\r\n"
  end

  private :encode_audio

  def inspect
    '#<Pabx::BrdCommand [FILTERED]>'
  end
end
