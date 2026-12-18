# frozen_string_literal: true

# Native admission, scan/decode, revision, idempotency and final audit are shared with upload/copy.
class JrcContactCenter::AudioSynthesisSave < JrcContactCenter::AudioUploads
  def initialize(context:)
    @synthesis_access = JrcContactCenter::AudioSynthesisAccess.new(context: context)
    super(access: @synthesis_access.library)
  end

  def call(unit_id:, key:, attributes:, asset_id: nil, expected: nil)
    record = @synthesis_access.transaction { @synthesis_access.find!(unit_id: unit_id, key: key) }
    origin = JrcContactCenter::AudioSynthesisOrigin.new(access: @synthesis_access, record: record)
    request = Request.new(unit_id: record.unit_id, asset_id: asset_id,
                          attributes: asset_id ? {} : JrcContactCenter::AudioAssetAttributes.parse(attributes),
                          key: "institutional-synthesis-#{record.id}", expected: expected, source_kind: 'nico_synthesis', origin: origin)
    prepare_request!(request)
    digest = input_digest(request, origin.metadata)
    existing = replay_before_stage!(request, digest)
    return existing if existing

    origin.with_upload { |upload| receive!(request, upload) }
  ensure
    JrcContactCenter::PrivateAudioBlob.clean_uncommitted(origin&.released_blob)
  end
end
