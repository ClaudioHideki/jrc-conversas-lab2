# frozen_string_literal: true

require 'rails_helper'

# Transport is synthetic; storage, native inspection, versions, scopes and IVR writes are real.
RSpec.describe JrcContactCenter::IvrDraftWrite do
  self.use_transactional_tests = false
  include_context 'with an institutional synthesis request'

  let(:generated_version) do
    JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: key, parameters: parameters)
    JrcContactCenter::AudioSynthesisSave.new(context: context).call(
      unit_id: unit.id, key: key, attributes: { name: 'SYNTHETIC Nico IVR announcement' }
    )
  end

  def generated_definition(version)
    { 'schema_version' => 2, 'start' => 'entry', 'nodes' => [
      { 'id' => 'entry', 'type' => 'menu', 'timeout_seconds' => 10, 'max_attempts' => 2,
        'options' => [{ 'digit' => '1', 'target' => 'end' }], 'on_timeout' => 'end', 'on_invalid' => 'end',
        'audio_reference' => { 'asset_id' => version.audio_asset_id.to_s, 'version_id' => version.id.to_s, 'sha256' => version.sha256 } },
      { 'id' => 'end', 'type' => 'end' }
    ] }
  end

  def generated_input(version)
    JrcContactCenter::IvrDraftInput.new(
      name: 'SYNTHETIC generated announcement draft', status: 'draft', definition: generated_definition(version),
      expected_revision: 0, request_id: SecureRandom.uuid
    )
  end

  def write_generated(version, scope: context, target: unit.id)
    described_class.new(context: scope).call(input: generated_input(version), unit_id: target)
  end

  it 'pins an inspected generated version and its real observation in a native private IVR draft' do
    version = generated_version
    result = write_generated(version)
    audit = Audited.audit_class.find_by!(auditable: result.fetch(:version))
    pin = result.fetch(:version).definition.fetch('nodes').first.fetch('audio_reference')
    expect(version.latest_inspection.ready?).to be(true)
    expect(pin).to eq('asset_id' => version.audio_asset_id.to_s, 'version_id' => version.id.to_s, 'sha256' => version.sha256)
    expect(audit.audited_changes.fetch('validated_audio_versions').sole.fetch('inspection_id')).to eq(version.latest_inspection.id.to_s)
    expect(audit.user).to eq(actor)
    expect(result.fetch(:version).status).to eq('draft')
    expect(audit.audited_changes.to_json).not_to include(parameters.fetch('text'), 'blob_id', 'api_key', 'recording_url')
    expect(a_request(:post, speech_endpoint)).to have_been_made.once
  end

  it 'does not redirect an existing IVR pin when another generated library version is saved' do
    version = generated_version
    draft = write_generated(version).fetch(:version)
    next_key = 'synthetic-next-speech-version-0002'
    JrcContactCenter::AudioSynthesisGeneration.new(context: context).call(unit_id: unit.id, key: next_key, parameters: parameters)
    expected = JrcContactCenter::AudioAssetRevision.token(version.audio_asset, version: version)
    latest = JrcContactCenter::AudioSynthesisSave.new(context: context).call(
      unit_id: unit.id, key: next_key, asset_id: version.audio_asset_id, attributes: nil, expected: expected
    )
    scope = JrcContactCenter::AccessScope.new(user_context: context)
    graph = JrcContactCenter::IvrGraph.new(draft.definition, access: scope, unit_id: unit.id)
    expect(latest.number).to eq(2)
    expect(latest.id).not_to eq(version.id)
    expect(graph.audio_proofs.sole.fetch('version_id')).to eq(version.id.to_s)
    expect(draft.reload.definition).to eq(generated_definition(version))
    expect(version.reload.blob.download).to eq(bytes)
  end

  it 'revalidates the current configure permission before linking generated audio' do
    version = generated_version
    member.custom_role.update!(permissions: ['jrc_contact_center_view'])
    before = [JrcContactCenter::IvrDraft.count, JrcContactCenter::IvrDraftVersion.count]
    expect { write_generated(version) }.to raise_error(Pundit::NotAuthorizedError)
    expect([JrcContactCenter::IvrDraft.count, JrcContactCenter::IvrDraftVersion.count]).to eq(before)
    expect(version.reload.source_kind).to eq('nico_synthesis')
  end

  it 'refuses cross-unit reuse without moving or copying the native source' do
    version = generated_version
    before = JrcContactCenter::IvrDraft.count
    expect { write_generated(version, target: units.last.id) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(JrcContactCenter::IvrDraft.count).to eq(before)
    expect(version.reload.unit_id).to eq(unit.id)
    expect(version.blob.download).to eq(bytes)
  end

  it 'blocks a formerly valid generated pin when the current real inspection is unavailable' do
    version = generated_version
    access = JrcContactCenter::AudioLibraryAccess.new(context: context)
    with_modified_env JRC_CC_AUDIO_CLAMAV_SOCKET: nil do
      JrcContactCenter::AudioInspections.new(access: access).create!(
        asset_id: version.audio_asset_id, version_id: version.id, key: 'synthetic-nico-ivr-inspection-unavailable'
      )
    end
    expect { write_generated(version) }.to raise_error(JrcContactCenter::OperationError, 'ivr_audio_not_verified')
    expect(JrcContactCenter::IvrDraft.where(account: account)).to be_empty
    expect(version.reload.source_kind).to eq('nico_synthesis')
  end

  it 'shares the saved native library version only with another currently authorized unit editor' do
    version = generated_version
    other = create(:user, :contact_center_eligible, account: account)
    link = account.account_users.find_by!(user: other)
    role = create(:custom_role, account: account, permissions: %w[jrc_contact_center_view jrc_contact_center_configure])
    link.update!(custom_role: role)
    account.jrc_crm_user_business_units.create!(user: other, scope: 'BUSINESS_UNIT', company: company,
                                                business_unit_id: unit.settings.fetch('business_unit_id'), active: true, structure_managed: true)
    scope = { account: account, user: other, account_user: link }
    result = write_generated(version, scope: scope)
    expect(Audited.audit_class.find_by!(auditable: result.fetch(:version)).user).to eq(other)
    expect(result.fetch(:version).definition).to eq(generated_definition(version))
    private_receipt = JrcContactCenter::AudioSynthesisAccess.new(context: scope)
    expect { private_receipt.find!(unit_id: unit.id, key: key) }.to raise_error(ActiveRecord::RecordNotFound)
    expect(JrcContactCenter::AudioSynthesisVersion.where(audio_version: version).count).to eq(1)
  end
end
