# frozen_string_literal: true

require 'prawn'

class JrcCulture::Receipt
  def initialize(participation)
    @participation = participation
    @version = participation.version
  end

  def pdf
    document = Prawn::Document.new(page_size: 'A4')
    document.font(JrcCulture::Export.pdf_font)
    document.fill_color '123052'
    document.text('Comprovante de ciência', size: 22)
    document.move_down(14)
    document.text(@version.title, size: 16)
    document.fill_color '243548'
    document.text("Versão #{@version.number} · #{@participation.grant.account.name}", size: 10)
    document.move_down(16)
    document.text("Eu, #{signer}, #{declaration}", size: 12)
    videos.each { |asset| document.text(asset.blob.filename.to_s, size: 10) }
    document.move_down(12)
    date = @participation.confirmed_at.in_time_zone(JrcCulture::Report::TIMEZONE).strftime('%d/%m/%Y às %H:%M %Z')
    document.text("Confirmação registrada em #{date}")
    document.text("Registro de ciência nº #{@participation.id}", size: 9)
    document.move_down(18)
    document.text('Assinatura', size: 12)
    draw_signature(document)
    document.text(signer, size: 11)
    if @version.content.present?
      document.start_new_page
      document.text('Conteúdo da versão', size: 17)
      document.move_down(10)
      document.text(@version.content, size: 10)
    end
    document.render
  end

  private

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

  def draw_signature(document)
    if @participation.signature_strokes.blank?
      document.text(@participation.signature_method == 'profile' ? 'Nome do perfil' : 'Ciência registrada no sistema', size: 9)
      return
    end

    document.bounding_box([0, document.cursor], width: 280, height: 80) do
      document.line_width(1.4)
      document.stroke_color '194A82'
      @participation.signature_strokes.each do |stroke|
        points = stroke.map { |x, y| [x * 0.28, 80 - y * 0.08] }
        document.stroke do
          document.move_to(points.first)
          points.drop(1).each { |point| document.line_to(point) }
        end
      end
    end
  end
end
