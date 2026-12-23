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

  def deleting?
    return false unless @plan['operation'] == 'delete'
    raise Pabx::Error, 'INVALID_REQUEST' unless @id && @plan['resource'] == 'extensions'

    true
  end

  def verb
    return :delete if deleting?

    @id ? :put : :post
  end

  def path
    return "/api/v1/admin/ramais/delete/#{@id}" if deleting?

    resource = @plan.fetch('resource')
    action = @id ? 'update' : 'store'
    if resource == 'audio'
      action += @plan.fetch('kind') == 'moh' ? '-musica-espera' : '-audio'
    end
    "/api/v1/#{ROUTES.fetch(resource)}/#{action}" + (@id ? "/#{@id}" : '')
  end

  def encode(headers)
    return nil if deleting?

    fields = @plan.fetch('fields')
    return fields.to_json unless @plan['resource'] == 'audio' && !@id

    media = @plan.fetch('media')
    raise Pabx::Error, 'INVALID_REQUEST' unless @bytes && Digest::SHA256.hexdigest(@bytes) == media.fetch('sha256')

    mime = media.fetch('mime')
    extension = { 'audio/wav' => 'wav', 'audio/mpeg' => 'mp3' }.fetch(mime)
    boundary = "jrc#{SecureRandom.hex(24)}"
    headers['Content-Type'] = "multipart/form-data; boundary=#{boundary}"
    body = "--#{boundary}\r\nContent-Disposition: form-data; name=\"alias\"\r\n\r\n#{fields.fetch('alias')}\r\n".b
    body << "--#{boundary}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"audio.#{extension}\"\r\n"
    body << "Content-Type: #{mime}\r\n\r\n" << @bytes.b << "\r\n--#{boundary}--\r\n"
  end

  def inspect
    '#<Pabx::BrdCommand [FILTERED]>'
  end
end
