require 'rails_helper'

RSpec.describe 'Reviewed local queue audio references use native current scope and immutable versions', type: :request do
  include_context 'with a local IVR audio reference'

  let(:headers) { actor.create_new_auth_token }
  let(:queue) { JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'SYNTHETIC-AUDIO-Q', name: 'SYNTHETIC audio queue') }
  let(:base) { "/api/v1/accounts/#{account.id}/jrc_contact_center/queue_audio_bindings/#{queue.id}?unit_id=#{unit.id}" }
  let(:version) do
    audio_proof
    audio_version.reload
  end
  let(:input) do
    { 'unit_id' => unit.id.to_s, 'queue_id' => queue.id.to_s,
      'queue_revision' => JrcContactCenter::ConfigurationRevision.token(queue.reload), 'idempotency_key' => SecureRandom.uuid,
      'reviewed' => true, 'status' => 'linked',
      'audio_reference' => { 'asset_id' => version.audio_asset_id.to_s, 'version_id' => version.id.to_s, 'sha256' => version.sha256 } }
  end

  it 'reads no local reference without creating a default or claiming a provider acknowledgement' do
    get base, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('item')).to include('binding' => nil, 'local_only' => true,
                                                          'provider_applied' => false, 'external_impact' => 'unknown')
    expect(queue.reload.settings).not_to have_key(JrcContactCenter::QueueAudioBindingState::KEY)
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
    expect(response.headers['Cache-Control']).to eq('no-store')
  end

  it 'persists the exact inspected version and current actor in a native configuration audit' do
    requested = input
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:ok)
    binding = response.parsed_body.fetch('item').fetch('binding')
    expect(binding.fetch('audio_reference')).to include(requested.fetch('audio_reference'))
    expect(binding).to include('unit_id' => unit.id.to_s, 'queue_id' => queue.id.to_s,
                               'actor_user_id' => actor.id.to_s, 'actor_account_user_id' => member.id.to_s,
                               'local_only' => true, 'provider_applied' => false)
    expect(queue.reload.settings.fetch(JrcContactCenter::QueueAudioBindingState::KEY)).to eq(binding)
    audit = Audited.audit_class.where(auditable: queue, action: 'update').last!
    expect(audit.audited_changes.dig('attributes', 1, 'settings', JrcContactCenter::QueueAudioBindingState::KEY)).to eq(binding)
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  it 'recovers the same reviewed request with no second write or audit despite its old revision' do
    requested = input
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:ok)
    accepted = response.parsed_body
    count = Audited.audit_class.where(auditable: queue).count
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq(accepted)
    expect(Audited.audit_class.where(auditable: queue).count).to eq(count)
  end

  it 'rejects a stale queue revision and preserves the existing configuration' do
    requested = input.merge('queue_revision' => 'f' * 64)
    previous = queue.reload.attributes.deep_dup
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('stale_configuration_revision')
    expect(queue.reload.attributes).to eq(previous)
  end

  it 'never uses another account asset or unit to build a native reference' do
    requested = input.deep_merge('audio_reference' => { 'asset_id' => '999999999' })
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(queue.reload.settings).not_to have_key(JrcContactCenter::QueueAudioBindingState::KEY)
  end

  it 'reauthorizes an existing request after configuration permission is withdrawn' do
    requested = input
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:ok)
    stored = queue.reload.attributes.deep_dup
    member.custom_role.update!(permissions: %w[jrc_contact_center_view])
    get base, headers: headers
    expect(response).to have_http_status(:unauthorized)
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(queue.reload.attributes).to eq(stored)
  end

  it 'requires explicit reviewed input to unlink and records the real removal without deleting the audio' do
    patch base, headers: headers, params: { binding: input }, as: :json
    expect(response).to have_http_status(:ok)
    original = version.attributes.deep_dup
    removal = input.merge('status' => 'unlinked', 'audio_reference' => nil,
                          'queue_revision' => JrcContactCenter::ConfigurationRevision.token(queue.reload),
                          'idempotency_key' => SecureRandom.uuid)
    patch base, headers: headers, params: { binding: removal }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('item').fetch('binding')).to include('status' => 'unlinked', 'audio_reference' => nil)
    expect(version.reload.attributes).to eq(original)
    expect(version.blob.download).to eq(bytes)
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  { review: { 'reviewed' => false }, actor: { 'actor_user_id' => '999' },
    malformed_reference: { 'audio_reference' => false }, unknown_status: { 'status' => 'applied' } }.each do |name, changes|
    it "rejects #{name} without silently applying a local or provider operation" do
      requested = input.merge(changes)
      patch base, headers: headers, params: { binding: requested }, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
      expect(queue.reload.settings).not_to have_key(JrcContactCenter::QueueAudioBindingState::KEY)
      expect(JrcContactCenter::Command.where(account: account)).to be_empty
    end
  end

  it 'refuses a separately authorized audio file from another native unit without revealing its metadata' do
    hidden = other_scope_audio(units.last)
    requested = input.deep_merge('audio_reference' => audio_reference_for(hidden))
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).not_to include(hidden.file_name)
    expect(queue.reload.settings).not_to have_key(JrcContactCenter::QueueAudioBindingState::KEY)
    expect(hidden.reload.blob.download).to eq(bytes)
  end

  it 'does not resolve a hidden queue even when its real ID and unit are supplied' do
    hidden = JrcContactCenter::Queue.create!(account: account, unit: units.last, code: 'SYNTHETIC-HIDDEN-Q', name: 'SYNTHETIC hidden queue')
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/queue_audio_bindings/#{hidden.id}?unit_id=#{units.last.id}"
    requested = input.merge('queue_id' => hidden.id.to_s, 'unit_id' => units.last.id.to_s)
    get endpoint, headers: headers
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(hidden.name)
    patch endpoint, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:not_found)
    expect(hidden.reload.settings).not_to have_key(JrcContactCenter::QueueAudioBindingState::KEY)
  end

  it 'rejects a foreign account queue through the same authenticated API' do
    other = create(:account)
    hidden_unit = JrcContactCenter::Unit.create!(account: other, code: 'SYNTHETIC-F', name: 'SYNTHETIC foreign', kind: 'sac')
    hidden = JrcContactCenter::Queue.create!(account: other, unit: hidden_unit, code: 'SYNTHETIC-FQ', name: 'SYNTHETIC foreign queue')
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/queue_audio_bindings/#{hidden.id}?unit_id=#{unit.id}"
    patch endpoint, headers: headers, params: { binding: input.merge('queue_id' => hidden.id.to_s) }, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(hidden.name)
    expect(hidden.reload.settings).not_to have_key(JrcContactCenter::QueueAudioBindingState::KEY)
  end

  it 'blocks a replay after the latest native inspection becomes unavailable and retains its historical binding' do
    requested = input
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:ok)
    stored = queue.reload.attributes.deep_dup
    with_modified_env JRC_CC_AUDIO_CLAMAV_SOCKET: nil do
      JrcContactCenter::AudioInspections.new(access: library).create!(
        asset_id: version.audio_asset_id, version_id: version.id, key: 'synthetic-queue-latest-inspection-unavailable'
      )
    end
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('queue_audio_not_verified')
    expect(queue.reload.attributes).to eq(stored)
  end

  it 'preserves a pinned version and the previous audit after a library replacement and a new explicit review' do
    first = input
    patch base, headers: headers, params: { binding: first }, as: :json
    expect(response).to have_http_status(:ok)
    audit = Audited.audit_class.where(auditable: queue, action: 'update').last!
    original_audit = audit.attributes.deep_dup
    expected = JrcContactCenter::AudioAssetRevision.token(version.audio_asset, version: version)
    second = JrcContactCenter::AudioUploads.new(access: library).replace!(
      asset_id: version.audio_asset_id, file: upload, key: 'synthetic-queue-library-version-0002', expected: expected
    )
    expect(queue.reload.settings.dig(JrcContactCenter::QueueAudioBindingState::KEY, 'audio_reference', 'version_id')).to eq(version.id.to_s)
    requested = first.merge('queue_revision' => JrcContactCenter::ConfigurationRevision.token(queue.reload),
                            'idempotency_key' => SecureRandom.uuid, 'audio_reference' => audio_reference_for(second))
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:ok)
    expect(queue.reload.settings.dig(JrcContactCenter::QueueAudioBindingState::KEY, 'audio_reference', 'version_id')).to eq(second.id.to_s)
    expect(audit.reload.attributes).to eq(original_audit)
    expect(version.reload.blob.download).to eq(bytes)
  end

  it 'cannot erase the typed local association through the generic queue settings endpoint or a raw model update' do
    patch base, headers: headers, params: { binding: input }, as: :json
    stored = queue.reload.settings.deep_dup
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/queues/#{queue.id}"
    patch endpoint, headers: headers, params: { queue: { settings: { JrcContactCenter::QueueAudioBindingState::KEY => false } } }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    patch endpoint, headers: headers, params: { queue: { settings: { 'legacy' => true } } }, as: :json
    expect(response).to have_http_status(:ok)
    expect(queue.reload.settings).to eq(stored.merge('legacy' => true))
    expect(queue.update(settings: {})).to be(false)
    expect(queue.reload.settings).to eq(stored.merge('legacy' => true))
  end

  it 'refuses a malformed false snapshot instead of treating it as an absent configuration' do
    patch base, headers: headers, params: { binding: input }, as: :json
    previous = queue.reload.attributes.deep_dup
    expect(queue.update(settings: { JrcContactCenter::QueueAudioBindingState::KEY => false })).to be(false)
    expect(queue.reload.attributes).to eq(previous)
  end

  it 'does not let an old repeated intent revert a later explicitly reviewed local link' do
    first = input
    patch base, headers: headers, params: { binding: first }, as: :json
    newer = first.merge('queue_revision' => JrcContactCenter::ConfigurationRevision.token(queue.reload), 'idempotency_key' => SecureRandom.uuid)
    patch base, headers: headers, params: { binding: newer }, as: :json
    expect(response).to have_http_status(:ok)
    stored = queue.reload.attributes.deep_dup
    count = Audited.audit_class.where(auditable: queue).count
    patch base, headers: headers, params: { binding: first }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(queue.reload.attributes).to eq(stored)
    expect(Audited.audit_class.where(auditable: queue).count).to eq(count)
  end

  it 'does not commit settings when the mandatory native audit fails' do
    requested = input
    previous = queue.reload.attributes.deep_dup
    allow(JrcContactCenter::ConfigurationAudit).to receive(:write!).and_wrap_original do |original, record, **values|
      raise ActiveRecord::RecordInvalid, record if record.is_a?(JrcContactCenter::Queue) && values[:action] == 'update'

      original.call(record, **values)
    end
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(queue.reload.attributes).to eq(previous)
  end

  it 'lists only the current local links of the authorized asset and never claims a provider configuration' do
    patch base, headers: headers, params: { binding: input }, as: :json
    expect(response).to have_http_status(:ok)
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_assets/#{version.audio_asset_id}/queue_usages"
    get endpoint, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include('coverage' => 'current_local_queue_bindings_only',
                                            'provider_configuration_verified' => false, 'unit_id' => unit.id.to_s)
    expect(response.parsed_body.fetch('items').sole.fetch('queue_id')).to eq(queue.id.to_s)
    expect(response.body).not_to match(/blob_id|signed_id|service_url/)
  end

  it 'counts native queue links before pagination and applies the same authorized search' do
    source = version
    writer = JrcContactCenter::QueueAudioBindings.new(context: context, unit_id: unit.id)
    21.times do |index|
      record = JrcContactCenter::Queue.create!(account: account, unit: unit, code: "SYNTHETIC-A-#{index}",
                                               name: format('SYNTHETIC linked queue %02d', index))
      writer.save!('unit_id' => unit.id.to_s, 'queue_id' => record.id.to_s,
                   'queue_revision' => JrcContactCenter::ConfigurationRevision.token(record),
                   'idempotency_key' => SecureRandom.uuid, 'reviewed' => true, 'status' => 'linked',
                   'audio_reference' => audio_reference_for(source))
    end
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_assets/#{source.audio_asset_id}/queue_usages"
    get endpoint, headers: headers, params: { page: 2, per_page: 20 }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('meta')).to include('page' => 2, 'pages' => 2, 'total' => 21)
    expect(response.parsed_body.fetch('items').sole.fetch('queue_name')).to eq('SYNTHETIC linked queue 20')
    get endpoint, headers: headers, params: { q: 'queue 03', page: 1, per_page: 20 }
    expect(response.parsed_body.fetch('meta')).to include('pages' => 1, 'total' => 1)
  end

  it 'reauthorizes link-list metadata after native configuration access is removed' do
    requested = input
    patch base, headers: headers, params: { binding: requested }, as: :json
    member.custom_role.update!(permissions: %w[jrc_contact_center_view])
    get "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_assets/#{version.audio_asset_id}/queue_usages", headers: headers
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include(queue.name)
  end

  it 'does not transfer a pinned local reference by changing the queue unit through a model caller' do
    patch base, headers: headers, params: { binding: input }, as: :json
    previous = queue.reload.attributes.deep_dup
    expect(queue.update(unit: units.last)).to be(false)
    expect(queue.reload.attributes).to eq(previous)
  end

  it 'audits only the typed audio reference while leaving unrelated queue settings private' do
    queue.update!(settings: { 'provider_password' => 'SYNTHETIC-PRIVATE-DO-NOT-EXPOSE' })
    requested = input
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:ok)
    audit = Audited.audit_class.where(auditable: queue, action: 'update').last!
    snapshot = audit.audited_changes.fetch('attributes').last
    expect(snapshot.fetch('settings').keys).to eq([JrcContactCenter::QueueAudioBindingState::KEY])
    expect(snapshot.dig('settings', JrcContactCenter::QueueAudioBindingState::KEY, 'audio_reference')).to include(requested.fetch('audio_reference'))
    expect(audit.audited_changes.to_json).not_to include('SYNTHETIC-PRIVATE-DO-NOT-EXPOSE')
    expect(queue.reload.settings.fetch('provider_password')).to eq('SYNTHETIC-PRIVATE-DO-NOT-EXPOSE')
  end

  it 'revalidates the historical queue audio audit against the current corporate unit coverage' do
    patch base, headers: headers, params: { binding: input }, as: :json
    expect(response).to have_http_status(:ok)
    audit = Audited.audit_class.where(auditable: queue, action: 'update').last!
    endpoint = "/api/v1/accounts/#{account.id}/jrc_contact_center/configuration_audits/#{audit.id}"
    get endpoint, headers: headers
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(JrcContactCenter::QueueAudioBindingState::KEY)
    account.jrc_crm_user_business_units.find_by!(user: actor).update!(business_unit_id: units.last.settings.fetch('business_unit_id'))
    get endpoint, headers: headers
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(version.sha256)
    expect(audit.reload.audited_changes.dig('attributes', 1, 'settings', JrcContactCenter::QueueAudioBindingState::KEY)).to be_present
  end

  def retire_current_queue_audio
    asset = version.audio_asset
    expected = JrcContactCenter::AudioAssetRevision.token(asset, version: version)
    JrcContactCenter::AudioCatalogRetirements.new(context: context).call(asset_id: asset.id, expected: expected, reviewed: true)
  end

  it 'preserves the same current queue link and keeps a completed request idempotent after catalogue retirement' do
    requested = input
    patch base, headers: headers, params: { binding: requested }, as: :json
    accepted = response.parsed_body
    expect(response).to have_http_status(:ok)
    retire_current_queue_audio
    audit_count = Audited.audit_class.where(auditable: queue).count
    patch base, headers: headers, params: { binding: requested }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to eq(accepted)
    expect(Audited.audit_class.where(auditable: queue).count).to eq(audit_count)
    changed = requested.merge('queue_revision' => JrcContactCenter::ConfigurationRevision.token(queue.reload), 'idempotency_key' => SecureRandom.uuid)
    patch base, headers: headers, params: { binding: changed }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.dig('item', 'binding', 'audio_reference')).to include(requested.fetch('audio_reference'))
    expect(version.reload.blob.download).to eq(bytes)
  end

  it 'does not reuse an old queue reference to select a retired audio in a different queue' do
    requested = input
    patch base, headers: headers, params: { binding: requested }, as: :json
    retire_current_queue_audio
    other = JrcContactCenter::Queue.create!(account: account, unit: unit, code: 'SYNTHETIC-RETIRED-Q', name: 'SYNTHETIC different queue')
    values = requested.merge('queue_id' => other.id.to_s, 'queue_revision' => JrcContactCenter::ConfigurationRevision.token(other),
                             'idempotency_key' => SecureRandom.uuid)
    patch base.sub("/#{queue.id}?", "/#{other.id}?"), headers: headers, params: { binding: values }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('institutional_audio_retired')
    expect(other.reload.settings).not_to have_key(JrcContactCenter::QueueAudioBindingState::KEY)
    expect(queue.reload.settings.fetch(JrcContactCenter::QueueAudioBindingState::KEY).fetch('audio_reference'))
      .to include(requested.fetch('audio_reference'))
    expect(JrcContactCenter::Command.where(account: account)).to be_empty
  end

  it 'can unlink a retired audio but cannot reactivate it from immutable audit history as a new selection' do
    requested = input
    patch base, headers: headers, params: { binding: requested }, as: :json
    retire_current_queue_audio
    removal = requested.merge('status' => 'unlinked', 'audio_reference' => nil,
                              'queue_revision' => JrcContactCenter::ConfigurationRevision.token(queue.reload),
                              'idempotency_key' => SecureRandom.uuid)
    patch base, headers: headers, params: { binding: removal }, as: :json
    expect(response).to have_http_status(:ok)
    restoration = requested.merge('queue_revision' => JrcContactCenter::ConfigurationRevision.token(queue.reload),
                                  'idempotency_key' => SecureRandom.uuid)
    patch base, headers: headers, params: { binding: restoration }, as: :json
    expect(response).to have_http_status(:conflict)
    expect(response.parsed_body.fetch('error')).to eq('institutional_audio_retired')
    expect(queue.reload.settings.fetch(JrcContactCenter::QueueAudioBindingState::KEY).fetch('status')).to eq('unlinked')
    expect(version.reload.blob.download).to eq(bytes)
  end
end
