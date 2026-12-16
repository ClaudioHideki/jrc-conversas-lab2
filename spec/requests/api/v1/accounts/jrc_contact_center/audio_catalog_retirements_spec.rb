# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Non-destructive institutional audio catalogue retirement', type: :request do
  include_context 'with an institutional audio receipt'

  let(:headers) { actor.create_new_auth_token }
  let(:asset) { receipt.audio_asset }
  let(:receipt) do
    JrcContactCenter::AudioUploads.new(access: JrcContactCenter::AudioLibraryAccess.new(context: context))
                                  .create!(unit_id: unit.id, attributes: { name: 'SYNTHETIC catalogued audio' }, file: upload, key: key)
  end
  let(:base) { "/api/v1/accounts/#{account.id}/jrc_contact_center/audio_assets" }
  let(:selection_endpoint) { base.sub('/audio_assets', '/audio_catalog_retirements') }
  let(:endpoint) { "#{base}/#{asset.id}/catalog_retirement" }
  let(:revision) { JrcContactCenter::AudioAssetRevision.token(asset, version: receipt) }
  let(:body) { { expected_revision: revision, reviewed: true } }

  it 'retires only the catalogue entry and preserves exact file bytes, version and identity with one native audit' do
    before = [asset.reload.attributes, receipt.reload.attributes, receipt.blob.reload.attributes, receipt.blob.download]
    post endpoint, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:created)
    result = response.parsed_body
    expect(result).to include('account_id' => account.id.to_s, 'files_preserved' => true, 'references_preserved' => true, 'provider_applied' => false)
    expect(result.fetch('item')).to include('id' => asset.id.to_s, 'unit_id' => unit.id.to_s, 'catalog_state' => 'retired', 'revision' => revision)
    expect([asset.reload.attributes, receipt.reload.attributes, receipt.blob.reload.attributes, receipt.blob.download]).to eq(before)
    retirement = JrcContactCenter::AudioCatalogRetirement.where(account: account, audio_asset: asset).sole
    audit = Audited.audit_class.where(auditable: retirement, associated: account).sole
    expect([retirement.created_by_id, audit.user_id, audit.audited_changes.dig('cc_scope', 'after', 'unit_id')])
      .to eq([actor.id, actor.id, unit.id.to_s])
  end

  it 'requires an actual reviewed boolean and an exact current revision without a partial retirement' do
    [nil, false, 'true'].each do |value|
      post endpoint, headers: headers, params: body.merge(reviewed: value), as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end
    post endpoint, headers: headers, params: { reviewed: true }, as: :json
    expect(response).to have_http_status(:precondition_required)
    post endpoint, headers: headers, params: body.merge(expected_revision: 'a' * 64), as: :json
    expect(response).to have_http_status(:conflict)
    expect(JrcContactCenter::AudioCatalogRetirement.where(account: account)).to be_empty
  end

  it 'replays a completed retirement without another receipt or another audit' do
    2.times { post endpoint, headers: headers, params: body, as: :json }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('replayed')).to be(true)
    retirement = JrcContactCenter::AudioCatalogRetirement.where(account: account).sole
    expect(Audited.audit_class.where(auditable: retirement, associated: account).count).to eq(1)
    expect(receipt.reload.blob.download).to eq(bytes)
  end

  it 'removes retired entries from new selection while retaining authorized details and immutable version history' do
    post endpoint, headers: headers, params: body, as: :json
    get base, headers: headers, params: { unit_id: unit.id }
    expect(response.parsed_body.fetch('items')).to be_empty
    get base, headers: headers, params: { unit_id: unit.id, catalog_state: 'retired' }
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([asset.id.to_s])
    get "#{base}/#{asset.id}", headers: headers
    expect(response.parsed_body.fetch('item').fetch('catalog_state')).to eq('retired')
    get "#{base}/#{asset.id}/versions", headers: headers
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([receipt.id.to_s])
    expect(response.body).not_to include(receipt.blob.key, 'service_url', 'signed_id')
  end

  it 'does not grant retirement through a guessed foreign account, unit, actor or a client-supplied bypass' do
    hidden = JrcContactCenter::AudioAsset.create!(account: account, unit: units.last, name: 'SYNTHETIC denied audio')
    post "#{base}/#{hidden.id}/catalog_retirement", headers: headers, params: body, as: :json
    expect(response).to have_http_status(:not_found)
    other = create(:account)
    post endpoint.sub("accounts/#{account.id}", "accounts/#{other.id}"), headers: headers, params: body, as: :json
    expect(response).to have_http_status(:unauthorized)
    post endpoint, headers: headers, params: body.merge(created_by_id: actor.id, include_retired: true), as: :json
    expect(response).to have_http_status(:unprocessable_entity)
    expect(JrcContactCenter::AudioCatalogRetirement.where(account: account)).to be_empty
  end

  it 'revalidates current permissions instead of trusting a previously reviewed catalogue item' do
    values = body
    member.custom_role.update!(permissions: ['jrc_contact_center_view'])
    post endpoint, headers: headers, params: values, as: :json
    expect(response).to have_http_status(:unauthorized)
    expect(JrcContactCenter::AudioCatalogRetirement.where(account: account)).to be_empty
    expect(receipt.reload.blob.download).to eq(bytes)
  end

  it 'revalidates corporate unit coverage before retiring or listing the retired catalogue' do
    values = body
    account.jrc_crm_user_business_units.where(user: actor).find_each { |coverage| coverage.update!(active: false) }
    post endpoint, headers: headers, params: values, as: :json
    expect(response).to have_http_status(:not_found)
    get base, headers: headers, params: { unit_id: unit.id, catalog_state: 'retired' }
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(asset.name)
    expect(JrcContactCenter::AudioCatalogRetirement.where(account: account)).to be_empty
  end

  it 'does not receive another version or create a new copied identity after catalogue retirement' do
    post endpoint, headers: headers, params: body, as: :json
    access = JrcContactCenter::AudioLibraryAccess.new(context: context)
    expect do
      JrcContactCenter::AudioUploads.new(access: access).replace!(asset_id: asset.id, file: upload,
                                                                  key: 'synthetic-retired-replacement', expected: revision)
    end.to raise_error(JrcContactCenter::OperationError, 'institutional_audio_retired')
    expect do
      JrcContactCenter::AudioCopies.new(access: access).call(asset_id: asset.id, version_id: receipt.id,
                                                             attributes: { name: 'SYNTHETIC forbidden copy' },
                                                             key: 'synthetic-retired-copy-0001', expected: revision)
    end.to raise_error(JrcContactCenter::OperationError, 'institutional_audio_retired')
    expect(JrcContactCenter::AudioVersion.where(account: account).count).to eq(1)
    expect(JrcContactCenter::AudioAsset.where(account: account).count).to eq(1)
  end

  it 'keeps a completed upload receipt replayable without creating another version or restoring the catalogue' do
    original = receipt
    post endpoint, headers: headers, params: body, as: :json
    replay = JrcContactCenter::AudioUploads.new(access: JrcContactCenter::AudioLibraryAccess.new(context: context))
                                           .create!(unit_id: unit.id, attributes: { name: 'SYNTHETIC catalogued audio' }, file: upload, key: key)
    expect(replay.id).to eq(original.id)
    expect(JrcContactCenter::AudioVersion.where(account: account).count).to eq(1)
    expect(asset.reload.catalog_retirement).to be_present
    expect(replay.blob.download).to eq(bytes)
  end

  it 'keeps metadata-only retirement independent of the external PABX catalogue contract' do
    empty = JrcContactCenter::AudioAsset.create!(account: account, unit: unit, name: 'SYNTHETIC metadata only')
    expected = JrcContactCenter::AudioAssetRevision.token(empty, version: nil)
    post "#{base}/#{empty.id}/catalog_retirement", headers: headers, params: { expected_revision: expected, reviewed: true }, as: :json
    expect(response).to have_http_status(:created)
    expect(response.parsed_body.fetch('provider_applied')).to be(false)
    expect(JrcContactCenter::AudioVersion.where(audio_asset: empty)).to be_empty
    expect(empty.reload.catalog_retirement).to be_present
  end

  it 'rejects bypassing the native receiver through direct insertion of another version after retirement' do
    original = receipt
    post endpoint, headers: headers, params: body, as: :json
    values = original.attributes.except('id').merge('number' => 2, 'idempotency_key' => 'synthetic-retired-direct-0001')
    expect do
      ActiveRecord::Base.transaction(requires_new: true) { insert_audio_version(values) }
    end.to raise_error(ActiveRecord::StatementInvalid, /retired catalogue asset cannot receive new audio versions/)
    expect(JrcContactCenter::AudioVersion.where(audio_asset: asset).pluck(:id)).to eq([original.id])
    expect(original.reload.blob.download).to eq(bytes)
  end

  def insert_audio_version(values)
    connection = ActiveRecord::Base.connection
    columns = values.keys.map { |name| connection.quote_column_name(name) }.join(', ')
    attributes = values.values.map { |value| connection.quote(value) }.join(', ')
    connection.execute("INSERT INTO jrc_contact_center_audio_versions (#{columns}) VALUES (#{attributes})")
  end

  def selected_retirement_body(records)
    access = JrcContactCenter::AudioLibraryAccess.new(context: context)
    { unit_id: unit.id.to_s, reviewed: true, items: records.map do |record|
      expected = JrcContactCenter::AudioAssetRevision.token(record, version: access.latest(record))
      { 'audio_asset_id' => record.id.to_s, 'expected_revision' => expected }
    end }
  end

  it 'retires exactly the reviewed selection atomically and preserves an unselected identity and original file bytes' do
    original = receipt
    second = JrcContactCenter::AudioAsset.create!(account: account, unit: unit, name: 'SYNTHETIC second selected audio')
    untouched = JrcContactCenter::AudioAsset.create!(account: account, unit: unit, name: 'SYNTHETIC unselected audio')
    before = untouched.attributes
    post selection_endpoint, headers: headers, params: selected_retirement_body([asset, second]), as: :json
    expect(response).to have_http_status(:created)
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([asset.id.to_s, second.id.to_s])
    expect(response.parsed_body).to include('files_preserved' => true, 'references_preserved' => true, 'provider_applied' => false)
    expect(JrcContactCenter::AudioCatalogRetirement.where(account: account).pluck(:audio_asset_id)).to contain_exactly(asset.id, second.id)
    expect(untouched.reload.attributes).to eq(before)
    expect(untouched.catalog_retirement).to be_nil
    expect(original.reload.blob.download).to eq(bytes)
  end

  it 'rolls back the complete selection and its audits if a later selected revision is stale' do
    second = JrcContactCenter::AudioAsset.create!(account: account, unit: unit, name: 'SYNTHETIC stale selected audio')
    values = selected_retirement_body([asset, second])
    values.fetch(:items).last['expected_revision'] = 'f' * 64
    before = Audited.audit_class.count
    post selection_endpoint, headers: headers, params: values, as: :json
    expect(response).to have_http_status(:conflict)
    expect(JrcContactCenter::AudioCatalogRetirement.where(account: account)).to be_empty
    expect(Audited.audit_class.count).to eq(before)
    expect(receipt.reload.blob.download).to eq(bytes)
  end

  it 'denies an entire selection containing another unit without retiring the authorized first identity' do
    hidden = JrcContactCenter::AudioAsset.create!(account: account, unit: units.last, name: 'SYNTHETIC hidden selection')
    values = selected_retirement_body([asset])
    expected = JrcContactCenter::AudioAssetRevision.token(hidden, version: nil)
    values.fetch(:items) << { 'audio_asset_id' => hidden.id.to_s, 'expected_revision' => expected }
    post selection_endpoint, headers: headers, params: values, as: :json
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(hidden.name)
    expect(JrcContactCenter::AudioCatalogRetirement.where(account: account)).to be_empty
  end

  it 'rejects empty duplicate oversized and malformed selections before writing any catalogue decision' do
    values = selected_retirement_body([asset])
    entry = values.fetch(:items).first
    oversized = Array.new(JrcContactCenter::AudioMoveInput::MAX_ENTRIES + 1, entry)
    [[], [entry, entry], oversized, [entry.merge('include_retired' => true)]].each do |items|
      post selection_endpoint, headers: headers, params: values.merge(items: items), as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end
    expect(JrcContactCenter::AudioCatalogRetirement.where(account: account)).to be_empty
  end

  it 'replays an uncertain completed selection without creating another receipt or discarding original files' do
    second = JrcContactCenter::AudioAsset.create!(account: account, unit: unit, name: 'SYNTHETIC idempotent selected audio')
    values = selected_retirement_body([asset, second])
    post selection_endpoint, headers: headers, params: values, as: :json
    expect(response).to have_http_status(:created)
    audits = Audited.audit_class.count
    post selection_endpoint, headers: headers, params: values, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('replayed')).to be(true)
    expect(JrcContactCenter::AudioCatalogRetirement.where(account: account).count).to eq(2)
    expect(Audited.audit_class.count).to eq(audits)
    expect(receipt.reload.blob.download).to eq(bytes)
  end

  it 'searches retired catalogue names without eager join ambiguity' do
    original = receipt
    folder = JrcContactCenter::AudioFolder.create!(account: account, unit: unit, name: 'SYNTHETIC searchable folder')
    asset.update!(folder: folder)
    post endpoint, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:created)

    errors = []
    observer = ->(*args) { errors << args.last[:exception].join(': ') if args.last[:exception] }
    ActiveSupport::Notifications.subscribed(observer, 'sql.active_record') do
      get base, headers: headers, params: { unit_id: unit.id, catalog_state: 'retired', q: 'catalogued', folder_id: folder.id }
    end
    expect(errors).to be_empty
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items').pluck('id')).to eq([asset.id.to_s])
    expect(response.parsed_body.fetch('items').sole.fetch('latest_version').fetch('id')).to eq(original.id.to_s)
    expect(response.body).not_to include(original.blob.key, 'signed_id', 'service_url')
  end

  it 'keeps retired searches empty for unmatched names and denies a withdrawn unit or permission' do
    original = receipt
    post endpoint, headers: headers, params: body, as: :json
    expect(response).to have_http_status(:created)
    get base, headers: headers, params: { unit_id: unit.id, catalog_state: 'retired', q: 'SYNTHETIC unmatched' }
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch('items')).to be_empty
    get base, headers: headers, params: { unit_id: units.last.id, catalog_state: 'retired', q: 'catalogued' }
    expect(response).to have_http_status(:not_found)
    member.custom_role.update!(permissions: ['jrc_contact_center_view'])
    get base, headers: headers, params: { unit_id: unit.id, catalog_state: 'retired', q: 'catalogued' }
    expect(response).to have_http_status(:unauthorized)
    expect(response.body).not_to include(asset.name)
    expect(original.reload.blob.download).to eq(bytes)
  end
end
