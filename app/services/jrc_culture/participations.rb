# frozen_string_literal: true

class JrcCulture::Participations
  class VersionUnavailable < StandardError; end
  class InvalidSignature < StandardError; end

  MAX_SIGNATURE_POINTS = 1_500

  def self.enroll!(version, grants)
    now = Time.current
    rows = grants.pluck(:id, :department).map do |grant_id, department|
      { version_id: version.id, grant_id: grant_id, department: department, created_at: now, updated_at: now }
    end
    JrcCulture::Participation.insert_all(rows, unique_by: :idx_culture_participation_identity) if rows.any?
  end

  def initialize(access)
    @access = access
  end

  def confirm!(version_id:, grant_id:, method: 'profile', strokes: nil, save_signature: false, document_photo: nil)
    photo_blob = nil
    @access.account.with_lock('FOR NO KEY UPDATE') do
      grant = @access.employee_grants.find(grant_id)
      version = @access.version_scope.find(version_id)
      participation = @access.own_participations.find_by!(version: version, grant: grant)
      next participation if participation.confirmed_at?

      raise VersionUnavailable unless version.state == 'published'

      photo_required = version.evidence_mode.in?(%w[photo both])
      raise InvalidSignature if photo_required != document_photo.present?
      raise InvalidSignature if version.evidence_mode == 'both' && !method.in?(%w[drawn saved])

      if version.evidence_mode == 'photo'
        method = 'photo'
      elsif method == 'photo'
        raise InvalidSignature
      end
      if method == 'saved'
        strokes = JrcCulture::SavedSignature.find_by(account_user: @access.member)&.strokes
        method = 'drawn'
        save_signature = false
      end
      signature = signature_strokes(method, strokes)
      photo_blob = JrcCulture::Files.upload_document_photo!(document_photo) if photo_required
      participation.update!(document_photo_blob: photo_blob, confirmed_at: Time.current, signature_method: method,
                            signer_name: @access.user.name, signature_strokes: signature)
      if signature && save_signature
        saved = JrcCulture::SavedSignature.find_or_initialize_by(account_user: @access.member)
        saved.update!(strokes: signature)
      end
      JrcCulture::Event.record!(@access, 'awareness_confirmed', participation)
      participation
    end
  rescue StandardError
    JrcCulture::Files.discard_unowned(photo_blob)
    raise
  end

  private

  def signature_strokes(method, strokes)
    return nil if method.in?(%w[profile photo])

    unless method == 'drawn' && strokes.is_a?(Array) && strokes.size.between?(1, 80) &&
           strokes.all? { |stroke| stroke.is_a?(Array) && stroke.size >= 2 } &&
           strokes.sum(&:size) <= MAX_SIGNATURE_POINTS &&
           strokes.all? { |stroke| stroke.uniq.size >= 2 && stroke.all? { |point| valid_point?(point) } }
      raise InvalidSignature
    end

    strokes
  end

  def valid_point?(point)
    point.is_a?(Array) && point.size == 2 &&
      point.all? { |coordinate| coordinate.is_a?(Integer) && coordinate.between?(0, 1_000) }
  end
end
