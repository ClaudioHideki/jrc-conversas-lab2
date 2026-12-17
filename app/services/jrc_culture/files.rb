# frozen_string_literal: true

require 'zip'
require 'vips'

class JrcCulture::Files
  class Invalid < StandardError; end

  MARKER = 'jrc_culture_private'
  TYPES = {
    'jpeg' => 'image/jpeg',
    'pdf' => 'application/pdf',
    'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'xlsx' => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'mp4' => 'video/mp4'
  }.freeze

  PACKAGE_MAIN_PARTS = { 'xlsx' => 'xl/workbook.xml', 'pptx' => 'ppt/presentation.xml', 'docx' => 'word/document.xml' }.freeze

  def self.upload!(file, kind:, preserve_filename: false)
    raise Invalid unless file.respond_to?(:tempfile) && file.size.between?(5, 15.megabytes)

    io = file.tempfile
    validate_type!(io, kind)
    blob = ActiveStorage::Blob.create_after_unfurling!(
      io: io, filename: filename(file, kind, preserve_filename: preserve_filename), content_type: TYPES.fetch(kind),
      identify: false, metadata: { MARKER => true }
    )
    raise Invalid if blob.service.public?

    blob.upload_without_unfurling(io)
    result = JrcServiceDesk::AttachmentScanner.new.scan(blob)
    blob.update!(metadata: blob.metadata.merge(result))
    raise Invalid unless JrcServiceDesk::AttachmentScanner.clean?(blob)

    blob
  rescue StandardError
    discard_unowned(blob)
    raise
  end

  def self.upload_document_photo!(file)
    raise Invalid unless file.respond_to?(:tempfile) && file.size.between?(8, 5.megabytes)

    bytes = file.tempfile.read
    image = if bytes.start_with?("\xFF\xD8\xFF".b)
              Vips::Image.jpegload_buffer(bytes, fail_on: :error)
            elsif bytes.start_with?("\x89PNG\r\n\x1A\n".b)
              Vips::Image.pngload_buffer(bytes, fail_on: :error)
            else
              raise Invalid
            end
    raise Invalid if image.width * image.height > 30_000_000

    image = image.autorot
    scale = [1600.0 / [image.width, image.height].max, 1.0].min
    image = image.resize(scale) if scale < 1
    image = image.flatten if image.has_alpha?
    Tempfile.create(['foto-documento', '.jpeg'], binmode: true) do |io|
      io.write(image.jpegsave_buffer(Q: 88, strip: true))
      io.rewind
      upload!(ActionDispatch::Http::UploadedFile.new(tempfile: io, filename: 'foto-documento.jpeg'), kind: 'jpeg')
    end
  rescue Vips::Error
    raise Invalid
  end

  def self.download(blob)
    raise Invalid unless blob.metadata[MARKER] == true && !blob.service.public?

    JrcServiceDesk::AttachmentScanner.download(blob)
  rescue JrcServiceDesk::AttachmentScanError
    raise Invalid
  end

  def self.discard_unowned(blob)
    return unless blob&.persisted? && blob.metadata[MARKER] == true
    return if JrcCulture::Asset.exists?(blob_id: blob.id) || JrcCulture::Import.exists?(blob_id: blob.id) ||
              JrcCulture::Participation.exists?(document_photo_blob_id: blob.id)

    blob.purge
  rescue StandardError => e
    Rails.logger.warn("jrc_culture_blob_cleanup_pending class=#{e.class.name}")
  end

  def self.filename(file, kind, preserve_filename:)
    return "manual-de-cultura.#{kind}" if kind == 'xlsx' && !preserve_filename

    stem = ActiveStorage::Filename.new(file.original_filename.to_s).base
    "#{stem.truncate(180, omission: '').presence || 'manual-de-cultura'}.#{kind}"
  end
  private_class_method :filename

  def self.validate_type!(io, kind)
    io.rewind
    case kind
    when 'jpeg'
      raise Invalid unless io.read(3) == "\xFF\xD8\xFF".b
    when 'pdf'
      raise Invalid unless io.read(5) == '%PDF-'
    when 'mp4'
      header = io.read(16)
      raise Invalid unless header&.bytesize == 16 && header.byteslice(4, 4) == 'ftyp'

      size = header.unpack1('N')
      raise Invalid unless size.between?(16, [4096, io.size].min) && ((size - 16) % 4).zero?

      brands = [header.byteslice(8, 4), *io.read(size - 16).scan(/.{4}/m)]
      raise Invalid if (brands & %w[isom iso2 iso4 iso5 iso6 mp41 mp42 avc1]).empty?
    when *PACKAGE_MAIN_PARTS.keys
      main = PACKAGE_MAIN_PARTS.fetch(kind)
      Zip::File.open(io.path) do |archive|
        raise Invalid unless archive.find_entry('[Content_Types].xml') && archive.find_entry(main)
        raise Invalid if archive.any? { |entry| entry.name.downcase.end_with?('vbaproject.bin') }
      end
    else
      raise Invalid
    end
  rescue Zip::Error
    raise Invalid
  ensure
    io.rewind
  end
  private_class_method :validate_type!
end
