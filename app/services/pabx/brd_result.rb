# frozen_string_literal: true

require 'csv'

class Pabx::BrdResult
  AUDIO = { 'audio/wav' => 'audio/wav', 'audio/x-wav' => 'audio/wav', 'audio/mpeg' => 'audio/mpeg' }.freeze

  def initialize(mapping, command)
    @projection = Pabx::BrdProjection.new(mapping)
    @command = command
    @mapping = mapping
  end

  def call(reply)
    return media(reply) if @command.media?
    return csv(reply) if reply.is_a?(String)

    check_queue!(reply) if @command.operation.id == 'C029'
    @projection.call(reply)
  end

  private

  def check_queue!(reply)
    valid = reply.is_a?(Hash) && reply['status'] == 'success' &&
            Pabx::Provider.waiting_scope?(reply['payload'], @mapping, @command.values['queue'])
    raise Pabx::Error, 'TENANT_MISMATCH' unless valid
  end

  def csv(text)
    data = text.dup.force_encoding(Encoding::UTF_8)
    raise Pabx::Error, 'INVALID_RESPONSE' unless data.valid_encoding?

    separator = data.lines.first.to_s.count(';') > data.lines.first.to_s.count(',') ? ';' : ','
    parsed = CSV.parse(data.delete_prefix("\uFEFF"), headers: true, col_sep: separator, field_size_limit: 16_384)
    @projection.call(parsed.map { |row| row.to_h.transform_keys { |name| name.to_s.strip.downcase } })
  rescue CSV::MalformedCSVError
    raise Pabx::Error, 'INVALID_RESPONSE', cause: nil
  end

  def media(reply)
    blob = reply.fetch(:body).b
    audio = AUDIO[reply.fetch(:content_type)]
    wav = blob.start_with?('RIFF') && blob[8, 4] == 'WAVE'
    raise Pabx::Error, 'INVALID_RESPONSE' unless (wav && audio == 'audio/wav') || (mp3?(blob) && audio == 'audio/mpeg')

    { rows: [], media: { mime: audio, data: Base64.strict_encode64(blob) } }
  end

  def mp3?(blob)
    blob.start_with?('ID3') || (blob.getbyte(0) == 255 && blob.getbyte(1).to_i >= 224)
  end
end
