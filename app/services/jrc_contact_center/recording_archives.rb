# frozen_string_literal: true

require 'zip'
require 'digest'
require 'json'
require 'securerandom'

# A transient ZIP over the existing private reader. No new recording catalogue,
# storage locator, provider endpoint, privilege, persisted archive or retention rule.
class JrcContactCenter::RecordingArchives
  Result = Struct.new(:bytes, :sha256, :selection_sha256, :account_id, :entry_count, keyword_init: true)

  def initialize(context:)
    @access = JrcContactCenter::RecordingArchiveAccess.new(context: context)
  end

  def call(items:)
    selection = JrcContactCenter::RecordingArchiveInput.call(items)
    entries = @access.capture(selection)
    bytes = build(entries)
    @access.finalize!(entries, SecureRandom.uuid)
    Result.new(bytes: bytes, sha256: Digest::SHA256.hexdigest(bytes), account_id: @access.account.id.to_s,
               selection_sha256: Digest::SHA256.hexdigest(JSON.generate(selection)), entry_count: entries.length)
  end

  private

  def build(entries)
    total = 0
    Zip::OutputStream.write_buffer do |output|
      manifest = entries.map do |entry|
        result = @access.bytes(entry)
        body = result.fetch(:body)
        total += body.bytesize
        if total > JrcContactCenter::RecordingArchiveInput::MAX_BYTES
          raise JrcContactCenter::OperationError, 'recording_archive_limit_exceeded'
        end
        write_entry(output, entry, result)
      end
      output.put_next_entry('manifesto.json')
      output.write(JSON.generate('schema' => 'jrc-private-recording-archive-v1', 'account_id' => @access.account.id.to_s, 'items' => manifest))
    end.string
  end

  def write_entry(output, entry, result)
    type = media_type(result)
    extension = Api::V1::Accounts::JrcContactCenter::RecordingsController::MEDIA_EXTENSIONS.fetch(type)
    filename = "call-#{entry.fetch(:record).id}.#{extension}"
    output.put_next_entry(filename)
    output.write(result.fetch(:body))
    entry.fetch(:selection).merge('archive_name' => filename, 'content_type' => type,
                                 'byte_size' => result.fetch(:body).bytesize, 'sha256' => Digest::SHA256.hexdigest(result.fetch(:body)))
  end

  def media_type(result)
    controller = Api::V1::Accounts::JrcContactCenter::RecordingsController
    type = result.fetch(:content_type)
    if type == 'application/octet-stream'
      header = result.fetch(:body).byteslice(0, 12).b
      type, = controller::MEDIA_SIGNATURES.find { |_name, signature| signature.match?(header) }
    end
    raise Pabx::Error, 'INVALID_RECORDING' unless controller::MEDIA_EXTENSIONS.key?(type)

    type
  end
end
