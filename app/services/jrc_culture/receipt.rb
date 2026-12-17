# frozen_string_literal: true

require 'prawn'

class JrcCulture::Receipt
  def initialize(participation)
    @participation = participation
    @version = participation.version
  end

  def pdf
    document = Prawn::Document.new(page_size: 'A4')
    font = JrcCulture::Export.pdf_font
    bold = font.sub(/\.ttf\z/, '-Bold.ttf')
    document.font_families.update('Receipt' => { normal: font, bold: File.file?(bold) ? bold : font })
    document.font('Receipt')
    render_header(document)
    document.fill_color '0B254D'
    panel(document, 42) do
      document.text("CIÊNCIA REGISTRADA     |     Registro nº #{@participation.id}", size: 11, style: :bold)
    end
    document.move_down(24)
    section_label(document, '01  /  IDENTIFICAÇÃO DO DOCUMENTO')
    document.text(@version.title, size: 21, style: :bold)
    document.move_down(8)
    document.text("Versão #{@version.number}    /    #{@participation.grant.account.name}", size: 11, color: '475D7A')
    document.move_down(24)
    statement = "Eu, #{signer}, #{declaration}"
    text_width = document.bounds.width - 30
    height = 53 + document.height_of(statement, size: 13, leading: 4, width: text_width)
    height += videos.sum { |asset| document.height_of(asset.blob.filename.to_s, size: 10, width: text_width) }
    panel(document, height) do
      section_label(document, '02  /  DECLARAÇÃO DE CIÊNCIA')
      document.text(statement, size: 13, leading: 4)
      videos.each { |asset| document.text(asset.blob.filename.to_s, size: 10) }
    end
    document.move_down(24)
    section_label(document, '03  /  REGISTRO DA CONFIRMAÇÃO')
    date = @participation.confirmed_at.in_time_zone(JrcCulture::Report::TIMEZONE).strftime('%d/%m/%Y às %H:%M %Z')
    document.text('Data e hora', size: 10, color: '475D7A')
    document.move_down(3)
    document.text(date, size: 14, style: :bold)
    document.move_down(20)
    divider(document)
    document.move_down(16)
    render_evidence(document)
    document.move_down(28)
    divider(document)
    document.move_down(10)
    document.text("JRC Conversas • Manuais e cultura • Registro nº #{@participation.id}", size: 9, color: '475D7A')
    if @version.content.present?
      document.start_new_page
      document.text('Conteúdo da versão', size: 17)
      document.move_down(10)
      document.text(@version.content, size: 10)
    end
    document.render
  end

  private

  def render_header(document)
    document.canvas do
      document.fill_color '0B254D'
      document.fill_rectangle [0, document.bounds.top], document.bounds.width, 138
      document.fill_color '0865EE'
      document.fill_rectangle [0, document.bounds.top - 132], document.bounds.width, 6
      document.fill_color 'FFFFFF'
      document.draw_text('JRC Conversas', at: [42, document.bounds.top - 44], size: 24, style: :bold)
      document.draw_text('MANUAIS E CULTURA  /  CENTRAL DE DOCUMENTOS', at: [42, document.bounds.top - 67], size: 9)
      document.draw_text('Comprovante de ciência', at: [42, document.bounds.top - 108], size: 26, style: :bold)
    end
    document.move_down(118)
  end

  def section_label(document, text)
    document.text(text, size: 10, style: :bold, color: '075BE0')
    document.move_down(7)
  end

  def divider(document)
    document.stroke_color 'D5E0F0'
    document.stroke_horizontal_rule
  end

  def panel(document, height)
    document.start_new_page if document.cursor < height
    document.fill_color 'EDF4FF'
    document.fill_rounded_rectangle [0, document.cursor], document.bounds.width, height, 9
    document.fill_color '0B254D'
    document.indent(15, 15) do
      document.move_down(13)
      yield
      document.move_down(13)
    end
  end

  def videos
    @videos ||= @version.assets.includes(:blob).where(kind: 'mp4').order(:id).to_a
  end

  def signer
    @signer ||= @participation.signer_name.presence || @participation.grant.account_user&.user&.name || "Usuário #{@participation.grant.user_key}"
  end

  def declaration
    return 'confirmo que recebi e consultei o conteúdo desta versão.' if videos.empty?
    return 'confirmo que assisti ao vídeo e consultei os demais materiais desta versão.' if @version.content.present? ||
                                                                                          @version.assets.where.not(kind: 'mp4').exists?

    'confirmo que assisti ao conteúdo em vídeo desta versão.'
  end

  def render_evidence(document)
    photo = @participation.document_photo_blob
    unless photo
      section_label(document, '04  /  ASSINATURA')
      draw_signature(document)
      document.move_down(6)
      document.text(signer, size: 13, style: :bold)
      return
    end

    document.start_new_page if document.cursor < 210
    section_label(document, '04  /  EVIDÊNCIAS DA CONFIRMAÇÃO')
    top = document.cursor
    width = (document.bounds.width - 16) / 2
    document.bounding_box([0, top], width: width, height: 170) do
      section_label(document, 'FOTO COM DOCUMENTO')
      document.image(StringIO.new(JrcCulture::Files.download(photo)), fit: [width, 143])
    end
    if @participation.signature_method != 'photo'
      document.bounding_box([width + 16, top], width: width, height: 170) do
        section_label(document, 'ASSINATURA')
        draw_signature(document)
        document.text(signer, size: 11, style: :bold)
      end
    end
    document.move_cursor_to(top - 170)
  end

  def draw_signature(document)
    if @participation.signature_strokes.blank?
      document.text(@participation.signature_method == 'profile' ? 'Nome do perfil' : 'Ciência registrada no sistema', size: 9)
      return
    end

    width = [280, document.bounds.width].min
    document.bounding_box([0, document.cursor], width: width, height: 80) do
      document.line_width(1.4)
      document.stroke_color '194A82'
      @participation.signature_strokes.each do |stroke|
        points = stroke.map { |x, y| [x * width / 1000.0, 80 - (y * 0.08)] }
        document.stroke do
          document.move_to(points.first)
          points.drop(1).each { |point| document.line_to(point) }
        end
      end
    end
  end
end
