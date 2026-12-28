#!/usr/bin/env bash
set -euo pipefail
umask 077

test "$(uname -s)" = Linux
test "${GITHUB_ACTIONS:?}" = true
test "${RUNNER_ENVIRONMENT:?}" = github-hosted
test "${GITHUB_REPOSITORY:?}" = ClaudioHideki/jrc-conversas-lab2
test "${GITHUB_REF:?}" = refs/heads/codex/control-desk-visual-image-ci-20261217
test "${GITHUB_RUN_ATTEMPT:?}" = 1
test "${EXPECTED_INFRA_SHA:?}" = "${GITHUB_SHA:?}"
test "${SOURCE_SHA:?}" = 8a7ef0447249b83e42f4047aeb838e361e3b70d8
test "$(git rev-parse HEAD)" = "$SOURCE_SHA"
test "${IMAGE:?}" = claudiohideki/jrc-conversas-lab2

candidate="ghcr.io/$IMAGE:sha-$SOURCE_SHA" # Local loaded image; never authenticated or pushed to a registry.
image_output="$RUNNER_TEMP/jrc-cc-image-$GITHUB_RUN_ID-1"
image_id="$(cat "$image_output/image-id.txt")"
test "$(docker image inspect --format '{{.Id}}' "$candidate")" = "$image_id"

# Existing ABI, Scout, decimal, PDF and XLSX probe; mounted because tests are excluded from the image.
docker run --rm --network none --read-only --tmpfs /tmp:rw,noexec,nosuid,nodev,size=64m \
  -e JRC_CANDIDATE_IMAGE_SMOKE=1 \
  --mount "type=bind,source=$PWD/test/jrc_runtime/image_smoke.rb,target=/candidate-image-smoke.rb,readonly" \
  --entrypoint bundle "$candidate" exec ruby /candidate-image-smoke.rb > "$image_output/runtime-libraries.json"

docker run --rm -i --network none --read-only --tmpfs /tmp:rw,noexec,nosuid,nodev,size=64m \
  --entrypoint bundle "$candidate" exec ruby - > "$image_output/runtime-fonts.json" <<'RUBY'
require 'json'
require 'open3'
require 'prawn'
require 'tempfile'
fonts = [['DejaVuSans', 'DejaVuSans.ttf'], ['DejaVuSans:style=Bold', 'DejaVuSans-Bold.ttf']].map do |family, expected|
  output, _error, status = Open3.capture3('fc-match', '--format', '%{file}', family)
  path = output.strip
  raise 'Actual DejaVu font unavailable' unless status.success? && File.file?(path) && File.basename(path) == expected
  path
end
Tempfile.create(['jrc-image-fonts-', '.pdf']) do |file|
  Prawn::Document.generate(file.path) do |document|
    document.font_families.update('Candidate' => { normal: fonts[0], bold: fonts[1] })
    document.font('Candidate')
    document.text 'JRC — relatório sintético: ação, São Paulo'
    document.text 'APROVAÇÃO — R$ 1.234,56', style: :bold
  end
  text, _error, status = Open3.capture3('pdftotext', file.path, '-')
  raise 'Unicode PDF text not preserved' unless status.success? && text.include?('ação, São Paulo') && text.include?('APROVAÇÃO')
  embedded, _error, status = Open3.capture3('pdffonts', file.path)
  raise 'Regular and bold DejaVu are not embedded' unless status.success? && embedded.include?('DejaVuSans') && embedded.include?('DejaVuSans-Bold')
end
puts JSON.generate(actual_regular_and_bold_DejaVu: true, actual_PDF_Unicode_extraction: true)
RUBY

# Verify the actual runtime sources, not only a label or a successful old build.
python3 - "$image_output/candidate-source-files.json" <<'PY'
import hashlib, json, pathlib, subprocess, sys
paths = subprocess.check_output(['git', 'ls-files', '-z', 'app', 'config', 'db', 'enterprise', 'lib', 'public', 'script',
                                 'Gemfile', 'Gemfile.lock', 'package.json', 'pnpm-lock.yaml', '.ruby-version', '.nvmrc']).decode().split('\0')
excluded_parts = {'spec', 'specs', 'test', 'tests', 'node_modules', '__pycache__'}
excluded_suffixes = ('.md', '.log', '.zip', '.dump', '.backup', '.pem', '.key', '.p12', '.pfx', '.swp', '.pyc', '.spec.js', '.spec.vue', '~')
files = {}
for name in paths:
    if not name:
        continue
    path = pathlib.Path(name)
    if excluded_parts.intersection(path.parts) or name.endswith(excluded_suffixes):
        continue
    if path.name.startswith('.env') or path.name in {'id_rsa', 'id_ed25519'} or name.endswith('.sql') and 'dump' in path.name:
        continue
    if name.startswith(('public/vite', 'public/packs', 'public/system', 'script/precimech_hotfix/', 'script/cc_image_preparation/')):
        continue
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(256 * 1024), b''):
            digest.update(chunk)
    files[name] = digest.hexdigest()
for required in ['app/javascript/dashboard/components-next/sidebar/Sidebar.vue',
                 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue',
                 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue',
                 'app/services/jrc_contact_center/recording_processing_state.rb',
                 'app/policies/jrc_contact_center/module_policy.rb', 'script/jrc_vite_build.mjs',
                 'Gemfile', 'Gemfile.lock', 'package.json', 'pnpm-lock.yaml', '.ruby-version', '.nvmrc']:
    assert required in files, required
with pathlib.Path(sys.argv[1]).open('x') as stream:
    json.dump(files, stream)
print('Runtime source files prepared for exact byte comparison:', len(files))
PY

docker run --rm -i --network none --read-only \
  -e CANDIDATE_SHA="$SOURCE_SHA" \
  --mount "type=bind,source=$image_output/candidate-source-files.json,target=/candidate-files.json,readonly" \
  --entrypoint bundle "$candidate" exec ruby - > "$image_output/runtime-source-assets.json" <<'RUBY'
require 'json'
require 'digest'
require 'pathname'
raise 'Wrong image source' unless File.read('/app/.git_sha').strip == ENV.fetch('CANDIDATE_SHA')
expected = JSON.parse(File.read('/candidate-files.json'))
expected.each do |path, hash|
  raise "Runtime source missing or changed: #{path}" unless File.file?(path) && Digest::SHA256.file(path).hexdigest == hash
end
manifest_path = %w[public/vite/manifest.json public/vite/.vite/manifest.json].find { |path| File.file?(path) }
raise 'Compiled manifest missing' unless manifest_path
manifest = JSON.parse(File.read(manifest_path))
%w[entrypoints/dashboard.js entrypoints/v3app.js entrypoints/requester_portal.js].each do |key|
  entry = manifest.fetch(key)
  path = File.expand_path(entry.fetch('file'), '/app/public/vite')
  raise 'Compiled entry missing or outside image' unless entry['isEntry'] && path.start_with?('/app/public/vite/') && File.file?(path)
end
raise 'Actual compiled CSS missing' if Dir.glob('/app/public/vite/**/*.css').empty?
puts JSON.generate(source_sha: ENV.fetch('CANDIDATE_SHA'), runtime_files_verified: expected.length,
                   native_migrations: expected.keys.count { |path| path.start_with?('db/migrate/') },
                   manifest_sha256: Digest::SHA256.file(manifest_path).hexdigest, compiled_entrypoints: 3)
RUBY

# The same production decoder/process and exact synthetic PCM, now inside this candidate.
docker run --rm -i --network none --read-only --tmpfs /tmp:rw,noexec,nosuid,nodev,size=64m \
  -e GITHUB_ACTIONS=true -e RUNNER_ENVIRONMENT=github-hosted -e GITHUB_SHA="$SOURCE_SHA" \
  --entrypoint ruby "$candidate" - > "$image_output/runtime-audio.json" <<'RUBY'
require './script/jrc_call_center_audio_runtime_probe'
ControlDeskAudioRuntimeProbe.validate_environment!
versions = ControlDeskAudioRuntimeProbe.tools
decoded = ControlDeskAudioRuntimeProbe.with_owned_wav { |file, pcm| ControlDeskAudioRuntimeProbe.probe(file, pcm) }
puts JSON.generate(source_sha: ENV.fetch('GITHUB_SHA'), tools: versions, decoded: decoded,
                   actual_image_media_dependency_test: true, external_PABX_homologation: false)
RUBY

# Keep the original complete Rails/Sidekiq/OCR/PDF smoke and its cleanup trap.
# Sourcing keeps only these labelled, private test services alive until this wrapper exits.
source script/smoke_backoffice_candidate.sh
test "$(docker network inspect --format '{{.Internal}}' "$network")" = true
test "$(docker inspect --format '{{.Image}}' "$rails")" = "$image_id"
test "$(docker inspect --format '{{.Image}}' "$sidekiq")" = "$image_id"

private_raw="$RUNNER_TEMP/cc-image-session-$GITHUB_RUN_ID.raw.private"
private_session="$RUNNER_TEMP/cc-image-session-$GITHUB_RUN_ID.private"
test ! -e "$private_raw"
test ! -e "$private_session"
docker run --rm "${runtime_env[@]}" -e GITHUB_RUN_ID -e GITHUB_RUN_ATTEMPT -e JRC_CC_IMAGE_UI=1 \
  --mount "type=bind,source=$PWD/script/cc_image_preparation/image_ui_seed.rb,target=/candidate-ui-seed.rb,readonly" \
  --entrypoint bundle "$candidate" exec rails runner /candidate-ui-seed.rb > "$private_raw"
catalog_raw="$RUNNER_TEMP/cc-catalog-$GITHUB_RUN_ID.raw.private"
test ! -e "$catalog_raw"
docker run --rm -i "${runtime_env[@]}" -e GITHUB_RUN_ID -e GITHUB_RUN_ATTEMPT -e JRC_CC_IMAGE_UI=1 \
  --entrypoint bundle "$candidate" exec rails runner - > "$catalog_raw" <<'RUBY'
require 'json'
require 'securerandom'
prefix = "jrc-bo-candidate-#{ENV.fetch('GITHUB_RUN_ID')}-#{ENV.fetch('GITHUB_RUN_ATTEMPT')}"
raise unless ENV['JRC_CC_IMAGE_UI'] == '1' && ENV['GITHUB_ACTIONS'] == 'true' && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted'
raise unless Rails.env.production? && ActiveRecord::Base.connection_db_config.database == 'backoffice_candidate_smoke_test'
raise unless ENV['POSTGRES_HOST'] == "#{prefix}-pg" && ENV['REDIS_URL'] == "redis://#{prefix}-redis:6379/15"
raise unless ENV.fetch('CANDIDATE_SHA') == '8a7ef0447249b83e42f4047aeb838e361e3b70d8' && File.read('/app/.git_sha').strip == ENV.fetch('CANDIDATE_SHA')
raise if ENV['SUPABASE_URL'].present? || ENV['SUPABASE_SERVICE_ROLE_KEY'].present?
require Rails.root.join('script/jrc_call_center_synthetic_password')
catalog = ApplicationRecord.transaction do
  account = Account.find_by!(id: 1, name: 'Isolated candidate smoke')
  raise if account.telephony_integration.present?
  account.enable_features!('jrc_contact_center')
  %w[administrator agent new_administrator].index_with do |kind|
    password = JrcContactCenter::SyntheticPassword.generate
    user = User.new(name: "SYNTHETIC catalog #{kind}", email: "cc-card-#{SecureRandom.hex(8)}@example.test",
                    password: password, confirmed_at: Time.current, ui_settings: { 'locale' => 'pt_BR' })
    user.skip_confirmation_notification!
    user.save!
    member = AccountUser.create!(account: account, user: user, role: (kind == 'agent' ? 'agent' : 'administrator'))
    permissions = kind == 'agent' ? %w[jrc_contact_center_configure] : []
    JrcContactCenter::AccessGrant.create!(account: account, account_user: member, eligible: true, allowed: permissions) unless kind == 'new_administrator'
    JrcCrm::UserBusinessUnit.create!(account: account, user: user, scope: 'GROUP', active: true, structure_managed: true)
    policy = JrcContactCenter::ModulePolicy.new({ account: account, user: user, account_user: member }, :contact_center)
    expected = kind == 'agent' ? %w[view operate configure] : %w[view operate supervise configure reports]
    if kind == 'new_administrator'
      expected = []
      raise if JrcContactCenter::AccessGrant.exists?(account: account, account_user: member)
      raise unless member.reload.permissions.include?('jrc_control_desk_navigation')
      raise if policy.access?
    end
    raise unless policy.desk_navigation? == (kind != 'agent') && policy.desk_index?
    raise unless policy.effective_permissions.sort == expected.map { |key| "jrc_contact_center_#{key}" }.sort
    context = { account: account, user: user, account_user: member }
    access = JrcContactCenter::AccessScope.new(user_context: context)
    desk = JrcContactCenter::Administration.new(context: context, access: access)
    allowed = JrcContactCenter::Administration::CARDS.keys.select do |key|
      begin
        desk.authorize_section!(key)
        true
      rescue Pundit::NotAuthorizedError
        false
      end
    end
    raise unless allowed == (kind == 'new_administrator' ? [] : %w[queues ivr hours audio pauses closures distribution general])
    if kind == 'administrator'
      raise if ENV['JRC_BRD_READ_ACCOUNT_ID'].present? || account.telephony_integration.present?
      unit = JrcContactCenter::Unit.create!(account: account, code: 'BRDTEST', name: 'SYNTHETIC BRD Unit', kind: 'sac')
      raise unless JrcContactCenter::PabxPublication.table_exists?
      raise unless JrcContactCenter::PabxPublisher < JrcContactCenter::PabxCatalogSync
      raise unless JrcContactCenter::PabxPublication::RESOURCES.sort == %w[audio extensions hours ivr numbers queues]
      raise unless ENV['JRC_BRD_PUBLISH_SCOPE'].blank?
      raise unless JrcContactCenter::PabxEntry.table_exists?
      raise unless JrcContactCenter::PabxEntry::RESOURCES == %w[extensions numbers ivr audio hours]
      raise unless JrcContactCenter::PabxCatalogSync < JrcContactCenter::PabxCatalog
      raise unless Pabx::BrdDetails.instance_methods(false).include?(:project)
      queue = JrcContactCenter::Queue.create!(account: account, unit: unit, name: 'SYNTHETIC BRD Voice', code: 'BRD1', external_ref: 'brd:queue:61')
      graph = { 'schema_version' => 1, 'start' => 'sales', 'nodes' => [{ 'id' => 'sales', 'type' => 'queue', 'queue_id' => queue.id.to_s }] }
      input = JrcContactCenter::IvrDraftInput.new(name: 'SYNTHETIC BRD Review', status: 'draft', definition: graph,
                                                  request_id: SecureRandom.uuid, expected_revision: 0)
      JrcContactCenter::IvrDraftWrite.new(context: context).call(input: input, unit_id: unit.id)
      raise unless JrcContactCenter::AgentProfile.table_exists?
      raise if desk.desk_payload[:cards].any? { |card| card[:key] == 'agents' }
      validated_directory = false
      ApplicationRecord.transaction(requires_new: true) do
        manager = User.new(name: 'SYNTHETIC directory manager', email: "cc-directory-#{SecureRandom.hex(8)}@example.test",
                           password: JrcContactCenter::SyntheticPassword.generate, confirmed_at: Time.current)
        manager.skip_confirmation_notification!
        manager.save!
        link = AccountUser.create!(account: account, user: manager, role: :administrator)
        JrcContactCenter::AccessGrant.create!(account: account, account_user: link, eligible: true, allowed: %w[jrc_contact_center_administer])
        JrcCrm::UserBusinessUnit.create!(account: account, user: manager, scope: 'GROUP', active: true, structure_managed: true)
        ctx = { account: account, user: manager, account_user: link.reload }
        scope = JrcContactCenter::AccessScope.new(user_context: ctx)
        payload = JrcContactCenter::Administration.new(context: ctx, access: scope).desk_payload
        raise unless payload[:cards].map { |card| card[:key] }.sort == (JrcContactCenter::Administration::CARDS.keys + ['agents']).sort
        raise unless payload[:agent_unit_ids].include?(unit.id) && payload[:native_links][:access_editor]
        directory = JrcContactCenter::AgentDirectory.new(context: ctx)
        directory.select_unit!(unit.id)
        raise unless directory.list[:items].any? { |row| row[:member_id] == member.id }
        validated_directory = true
        raise ActiveRecord::Rollback
      end
      raise unless validated_directory
    end
    if kind == 'new_administrator'
      other = Account.new(id: 2)
      raise if JrcContactCenter::ModulePolicy.new(context.merge(account: other), :contact_center).desk_index?
      member.role = 'agent'
      raise if JrcContactCenter::ModulePolicy.new(context, :contact_center).desk_index?
      raise if member.permissions.include?('jrc_control_desk_navigation')
      member.reload
      raise unless member.administrator?
    end
    { user_id: user.id, email: user.email, password: password }
  end
end
puts JSON.generate(catalog)
RUBY
python3 - "$private_raw" "$private_session" "$catalog_raw" <<'PY'
import json, pathlib, sys
raw = pathlib.Path(sys.argv[1])
assert raw.stat().st_size <= 1024 * 1024
session = json.loads(raw.read_text().splitlines()[-1])
assert session['explicit_synthetic_grants_only'] is True and session['external_provider_connected'] is False
catalog = pathlib.Path(sys.argv[3])
assert catalog.stat().st_size <= 1024 * 1024
session['catalog'] = json.loads(catalog.read_text().splitlines()[-1])
assert sorted(session['catalog']) == ['administrator','agent','new_administrator']
with pathlib.Path(sys.argv[2]).open('x') as stream:
    json.dump(session, stream)
print('Private synthetic image UI session prepared; no credentials exported.')
PY
ip="$(docker inspect --format "{{(index .NetworkSettings.Networks \"$network\").IPAddress}}" "$rails")"
JRC_CC_IMAGE_UI=1 JRC_CC_IMAGE_UI_BASE="http://$ip:3000" JRC_CC_IMAGE_ID="$image_id" \
  JRC_CC_IMAGE_UI_SESSION="$private_session" JRC_CC_IMAGE_UI_OUTPUT="$image_output/full-ui" \
  node "$JRC_CC_INFRASTRUCTURE_WORKSPACE/script/control_desk_visual/image_ui_probe.mjs"
git diff --exit-code
printf 'Exact isolated image passed library, source, assets, Rails, Sidekiq, OCR, PDF, audio and full-app UI probes: %s\n' "$image_id"
