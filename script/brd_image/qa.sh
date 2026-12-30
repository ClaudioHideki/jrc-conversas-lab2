#!/usr/bin/env bash
set -euo pipefail
umask 077
test "$GITHUB_REF" = refs/heads/codex/brd-hml-85f0f47d7
test "$GITHUB_RUN_ATTEMPT" = 1
test "$RUNNER_ENVIRONMENT" = github-hosted
test "$GITHUB_REPOSITORY" = ClaudioHideki/jrc-conversas-lab2
test "$(git rev-parse HEAD)" = "$SOURCE_SHA"
test -z "$(git status --porcelain)"
infra="$GITHUB_WORKSPACE/infra/script/brd_image"
candidate="$IMAGE"
image_output="$RUNNER_TEMP"
mkdir "$RUNNER_TEMP/evidence" "$RUNNER_TEMP/fixtures"
! docker image inspect "$candidate" >/dev/null 2>&1 || exit 1
docker image load -i "$RUNNER_TEMP/image.tar.gz"
python3 - <<'PY'
import json,os,subprocess,pathlib
r=pathlib.Path(os.environ['RUNNER_TEMP'])
m=json.loads((r/'manifest.json').read_bytes())
i=json.loads(subprocess.check_output(['docker','image','inspect',m['tag']]))[0]
assert i['Id']==m['image_id'] and i['Os']=='linux' and i['Architecture']=='amd64'
print('DOCKER_INSPECT',{'bytes_build':m['image_bytes'],'bytes_restored':i['Size'],'layers':len(i['RootFS']['Layers']),'same_diff_ids':i['RootFS']['Layers']==m['diff_ids']},flush=True)
assert i['RootFS']['Layers']==m['diff_ids'] and len(m['diff_ids'])==m['layers']==13
# Digest each archived tar uncompressed, independently of Docker's storage accounting.
import tarfile, hashlib, gzip, shutil
target=r/'image.tar.gz'
with tarfile.open(target,'r:gz') as archive:
    entries=json.load(archive.extractfile('manifest.json'))
    assert len(entries)==1 and entries[0]['RepoTags']==[m['tag']]
    config=archive.extractfile(entries[0]['Config']).read()
    assert 'sha256:'+hashlib.sha256(config).hexdigest()==i['Id']
    assert json.loads(config)['rootfs']['diff_ids']==m['diff_ids']
files=entries[0]['Layers']
assert len(files)==m['layers']
verified={}
with tarfile.open(target,'r|gz') as archive:
    for entry in archive:
        if entry.name not in files: continue
        assert entry.isfile() and entry.name not in verified
        part=r/'one-layer'
        with part.open('wb') as out:
            shutil.copyfileobj(archive.extractfile(entry),out)
        with part.open('rb') as inp:
            magic=inp.read(4)
            inp.seek(0)
            if magic[:2]==b'\x1f\x8b':
                with gzip.GzipFile(fileobj=inp) as u:
                    checksum=hashlib.file_digest(u,'sha256')
            elif magic==bytes.fromhex('28b52ffd'):
                proc=subprocess.Popen(['zstd','-dc',str(part)],stdout=subprocess.PIPE)
                checksum=hashlib.sha256()
                while chunk:=proc.stdout.read(1048576):
                    checksum.update(chunk)
                assert proc.wait()==0
            else:
                checksum=hashlib.file_digest(inp,'sha256')
        verified[entry.name]='sha256:'+checksum.hexdigest()
        part.unlink()
assert [verified[f] for f in files]==m['diff_ids']
print('LAYER_CONTENT_OK',len(files),flush=True)
(r/'layers.json').write_text(json.dumps(dict(uncompressed_diff_ids=m['diff_ids'],build_inspect_bytes=m['image_bytes'],restored_inspect_bytes=i['Size'])))
assert i['Config']['Labels']['org.opencontainers.image.revision']==m['source_sha']
assert i['Config']['Labels']['org.opencontainers.image.source']=='https://github.com/'+m['repository']
assert i['Config']['Labels']['io.jrc.control-desk.native-run']=='52837901738'
print('INDEPENDENT_LOAD_OK',i['Id'],len(m['diff_ids']))
PY
image_id="$(docker image inspect --format '{{.Id}}' "$candidate")"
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
for required in ['app/services/jrc_contact_center/brd_operator_sessions.rb',
                 'app/services/jrc_contact_center/brd_operator_session.rb',
                 'config/routes/jrc_contact_center_brd.rb',
                 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/OperatorSession.vue',
                 'app/javascript/dashboard/components-next/sidebar/Sidebar.vue',
                 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/ContactCenterLayout.vue',
                 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/views/ControlDeskPage.vue',
                 'app/services/jrc_contact_center/recording_processing_state.rb',
                 'app/services/jrc_contact_center/brd_operator_grant.rb', 'app/services/jrc_contact_center/brd_operator_access.rb',
                 'app/services/jrc_contact_center/brd_suite.rb', 'app/services/jrc_contact_center/administration.rb',
                 'app/services/jrc_contact_center/pabx_queue_import.rb', 'app/services/pabx/brd_directory.rb',
                 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxQueueBatch.vue',
                 'app/javascript/dashboard/routes/dashboard/jrcContactCenter/components/PabxRoutingDirectory.vue',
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

cat "$RUNNER_TEMP/runtime-source-assets.json"
prefix="jrc-bo-candidate-${GITHUB_RUN_ID:?}-${GITHUB_RUN_ATTEMPT:?}"
network="$prefix-network"
web="$prefix-web"
storage="$prefix-storage"
scanner_storage="$prefix-scanner"
postgres="$prefix-pg"
redis="$prefix-redis"
rails="$prefix-rails"
sidekiq="$prefix-sidekiq"
label="jrc.backoffice.candidate=$SOURCE_SHA"

# Resources are scoped to the disposable GitHub runner. Keep the failure code intact.


docker network create --internal --label "$label" "$network"
docker volume create --label "$label" "$storage"
docker volume create --label "$label" "$scanner_storage"
docker run -d --name "$postgres" --label "$label" --network "$network" \
  -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=disposable-candidate-only \
  -e POSTGRES_DB=backoffice_candidate_smoke_test \
  pgvector/pgvector:pg16@sha256:7b822b0aac60967beb1ea5e576b8602c94c300a157d187f385ae3e0da199b90a

docker run -d --name "$redis" --label "$label" --network "$network" \
  redis:7.4.0-alpine@sha256:c35af3bbcef51a62c8bae5a9a563c6f1b60d7ebaea4cb5a3ccbcc157580ae098
postgres_ready=false
for attempt in {1..30}; do
  if docker exec "$postgres" pg_isready -h 127.0.0.1 -U postgres >/dev/null; then postgres_ready=true; break; fi
  sleep 1
done
test "$postgres_ready" = true
# The native worker also runs auxiliary capsules and cron; a one-connection pool starves documentary jobs.
runtime_env=(--network "$network" --label "$label" --mount "type=volume,source=$storage,target=/app/storage"
  --mount "type=volume,source=$scanner_storage,target=/run/jrc-candidate-av"
  -e JRC_BROKER_ENABLED=true -e JRC_BROKER_CREDENTIAL_KEY="$(openssl rand -base64 32)" -e JRC_BROKER_ALLOWED_ORIGINS=https://broker.example.test
  -e NODE_ENV=production -e DEFAULT_LOCALE=pt_BR -e RAILS_SERVE_STATIC_FILES=true -e FORCE_SSL=false
  -e ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY="$(openssl rand -hex 32)"
  -e ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY="$(openssl rand -hex 32)"
  -e ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT="$(openssl rand -hex 32)"
  -e RAILS_ENV=production -e POSTGRES_HOST="$postgres" -e POSTGRES_PORT=5432
  -e POSTGRES_USERNAME=postgres -e POSTGRES_PASSWORD=disposable-candidate-only
  -e POSTGRES_DATABASE=backoffice_candidate_smoke_test -e REDIS_URL="redis://$redis:6379/15"
  -e SECRET_KEY_BASE="$(openssl rand -hex 64)" -e CANDIDATE_SHA="$SOURCE_SHA"
  -e LOG_LEVEL=error -e RAILS_LOG_TO_STDOUT=true -e ACTIVE_STORAGE_SERVICE=local
  -e SIDEKIQ_CONCURRENCY=1 -e DB_POOL_SIZE=10
  -e GITHUB_ACTIONS=true -e RUNNER_ENVIRONMENT=github-hosted
  -e JRC_BO_CLAMAV_SOCKET=/run/jrc-candidate-av/clamd.sock
  -e APP_TIME_ZONE=America/Sao_Paulo -e TZ=UTC
  -e URA_HML_TIMEZONE_REDIS_URL="redis://$redis:6379/15")
test "$(docker network inspect --format '{{.Internal}}' "$network")" = true
# Check the named, isolated database is empty before any schema operation.
test "$postgres" = "jrc-bo-candidate-$GITHUB_RUN_ID-1-pg"
test "$(docker inspect --format '{{.HostConfig.NetworkMode}}' "$postgres")" = "$network"
test "$(docker exec "$postgres" psql -At -U postgres -d backoffice_candidate_smoke_test -c "select count(*) from pg_tables where schemaname='public'")" = 0
# For browser and worker tests, upgrade an established installation from the previous image.
# Lifecycle from an actually empty DB (including onboarding) runs separately in both gates.
previous=ghcr.io/claudiohideki/jrc-conversas-lab2@sha256:13273018e3a3b5da4991689292f2f4b149081d82aeb5119cdcfc96f5475ea289
docker pull -q --platform linux/amd64 "$previous"
test "$(docker run --rm --pull never --network none --entrypoint cat "$previous" /app/.git_sha)" = 6e122657c22c99e2f543ef5073d2b2aa96916bf0
docker run --rm "${runtime_env[@]}" -e SCHEMA=/app/db/schema.rb --entrypoint bundle "$previous" exec rails db:schema:load
browser_sql() { docker exec "$postgres" psql -XAtq -v ON_ERROR_STOP=1 -U postgres -d backoffice_candidate_smoke_test -c "$1"; }
stable_config() {
  browser_sql 'select name, serialized_value from installation_configs order by name' | sha256sum
}
for turn in predecessor upgrade repeat; do
  ref=$candidate
  if [[ $turn = predecessor ]]; then ref=$previous; fi
  logfile="$RUNNER_TEMP/qa-init-$turn.log"
  timeout 360 docker run --name "$prefix-$turn" --cpus 2 --memory 4g --pull never "${runtime_env[@]}" \
    -e INSTALLATION_ENV=docker -e DB_POOL_SIZE=8 -e FRONTEND_URL=https://lab.example.test -e APP_HOST=lab.example.test \
    -e FORCE_SSL=true --entrypoint docker/entrypoints/rails.sh "$ref" bundle exec rails db:chatwoot_prepare > "$logfile" 2>&1 || {
      awk '/^Caused by:|^[[:alnum:]_:]+Error|^PG::|^Tasks:/ && ++n<=12 {print $1}' "$logfile"
      exit 1
    }
  test "$(docker inspect --format '{{.State.Status}} {{.State.ExitCode}} {{.State.OOMKilled}}' "$prefix-$turn")" = 'exited 0 false'
  test "$(docker inspect --format '{{.Image}}' "$prefix-$turn")" = "$(docker image inspect --format '{{.Id}}' "$ref")"
  grep -qF 'Loading Installation config' "$logfile"
  test "$(browser_sql 'select count(*) from installation_configs')" -gt 0
  if [[ $turn = predecessor ]]; then prev_configuration=$(stable_config); fi
  after=$(stable_config)
  test "$prev_configuration" = "$after"
  echo "BROWSER_DATABASE_INIT $turn Exited (0) settings_preserved"
done
docker run --rm "${runtime_env[@]}" -e GITHUB_RUN_ID -v "$infra/schema.rb:/qa/schema.rb:ro" --entrypoint bundle "$candidate" exec rails runner /qa/schema.rb
# Exercise Dokploy's actual init command on an independent copy of the test schema.
initdb=isolated_brd_init_test
docker exec "$postgres" createdb -U postgres --template=backoffice_candidate_smoke_test "$initdb"
init_sql() { docker exec "$postgres" psql -XAtq -v ON_ERROR_STOP=1 -U postgres -d "$initdb" -c "$1"; }
test "$(init_sql "select count(*) from schema_migrations where version='20261228151000'")" = 1
test "$(init_sql "select to_regclass('public.ar_internal_metadata') is not null")" = t
init_sql "insert into accounts(name,created_at,updated_at) values('Synthetic init sentinel',now(),now())"
fingerprint_init() {
  init_sql "select row_to_json(a) from accounts a where name='Synthetic init sentinel';select version from schema_migrations order by version" | sha256sum
}
before_init="$(fingerprint_init)"
for phase in initial repeat; do
  log="$RUNNER_TEMP/init-$phase.log"
  timeout 240 docker run --rm --pull never --cpus 2 --memory 4g "${runtime_env[@]}" \
    -e POSTGRES_DATABASE="$initdb" -e REDIS_URL="redis://$redis:6379/14" -e INSTALLATION_ENV=docker -e DB_POOL_SIZE=8 \
    -e FRONTEND_URL=https://lab.example.test -e APP_HOST=lab.example.test -e FORCE_SSL=true \
    --entrypoint docker/entrypoints/rails.sh "$candidate" bundle exec rails db:chatwoot_prepare > "$log" 2>&1 || {
      awk '/^Caused by:|^[[:alnum:]_:]+Error|^PG::|^Tasks:/ && ++n<=12 {print $1}' "$log"
      exit 1
    }
  grep -q 'Database ready to accept connections' "$log"
  grep -q 'Loading Installation config' "$log"
  test "$(fingerprint_init)" = "$before_init"
  test "$(init_sql 'select count(*) from installation_configs')" -gt 0
  echo "DOKPLOY_INIT_OK $phase 0 migrations=$(init_sql 'select count(*) from schema_migrations') sentinel=preserved"
done
docker run -d --name "$rails"  "${runtime_env[@]}" -e INSTALLATION_ENV=docker -e DB_POOL_SIZE=8 --entrypoint docker/entrypoints/rails.sh \
  "$candidate" bundle exec rails s -p 3000 -b 0.0.0.0
docker run -d --name "$sidekiq" "${runtime_env[@]}" \
  --mount "type=bind,source=$PWD/test/jrc_consolidation/candidate_fixture_scanner.rb,target=/candidate-fixture-scanner.rb,readonly" --entrypoint bundle \
  "$candidate" exec sidekiq -C config/sidekiq.yml -r ./script/ura_hml_timezone.rb -q low -q ura_hml_timezone_probe
docker exec -d "$sidekiq" ruby /candidate-fixture-scanner.rb
scanner_ready=false
for attempt in {1..15}; do
  if docker exec "$sidekiq" ruby -e 'exit(File.socket?("/run/jrc-candidate-av/clamd.sock") ? 0 : 1)'; then scanner_ready=true; break; fi
  sleep 1
done
test "$scanner_ready" = true
echo 'Synthetic exact-byte scanner boundary only; no external antivirus homologation is claimed.'
test "$(docker inspect --format '{{.Image}}' "$rails")" = "$(docker inspect --format '{{.Image}}' "$sidekiq")"
ready=false
for attempt in {1..45}; do
  test "$(docker inspect --format '{{.State.Running}}' "$rails")" = true
  test "$(docker inspect --format '{{.State.Running}}' "$sidekiq")" = true
  if docker exec "$rails" bundle exec ruby -rnet/http -e '
    http = Net::HTTP.new("127.0.0.1", 3000, nil)
    http.open_timeout = 1
    http.read_timeout = 2
    exit(http.get("/health").code == "200" ? 0 : 1)
  ' >/dev/null 2>&1; then ready=true; break; fi
  sleep 1
done
test "$ready" = true
docker exec "$rails" bundle exec rails runner script/ura_hml_timezone_check.rb
docker run --rm "${runtime_env[@]}" \
  --mount "type=bind,source=$PWD/script/smoke_backoffice_candidate.rb,target=/candidate-smoke.rb,readonly" \
  --mount "type=bind,source=$PWD/test/fixtures/jrc_backoffice/cnpj_synthetic.png,target=/candidate-fixture.png,readonly" \
  --entrypoint bundle "$candidate" exec rails runner /candidate-smoke.rb
printf 'Exact candidate Rails and Sidekiq image ID: %s\n' "$(docker inspect --format '{{.Image}}' "$rails")"
test "$(docker network inspect --format '{{.Internal}}' "$network")" = true
test "$(docker inspect --format '{{.Image}}' "$sidekiq")" = "$image_id"
test "$(docker inspect --format '{{.Image}}' "$rails")" = "$image_id"
# Prepare simulated users only after native Rails and worker checks, on this run's internal network.
export LAB_PASSWORD="Aa1!$(openssl rand -hex 20)"
echo "::add-mask::$LAB_PASSWORD"
docker run --rm "${runtime_env[@]}" -e GITHUB_RUN_ID -e LAB_PASSWORD -e RUNNER_TEMP=/fixtures \
  -v "$RUNNER_TEMP/fixtures:/fixtures" -v "$infra/seed.rb:/qa/seed.rb:ro" --entrypoint bundle "$candidate" exec rails runner /qa/seed.rb
export JRC_BRD_READ_ACCOUNT_ID="$(cat "$RUNNER_TEMP/fixtures/account")"
export JRC_BRD_PUBLISH_SCOPE="$(cat "$RUNNER_TEMP/fixtures/fixture-scope")"
test "$JRC_BRD_READ_ACCOUNT_ID" = 1
export JRC_BRD_OPERATOR_URL="https://fixture.example.test" JRC_BRD_OPERATOR_EMAIL="service@example.test" JRC_BRD_OPERATOR_ID=92
export JRC_BRD_OPERATOR_PASSWORD="$(openssl rand -hex 32)"
echo "::add-mask::$JRC_BRD_OPERATOR_PASSWORD"
# Second unmodified container of same image with a mounted rackup file for simulated bRd transport.
docker run -d --name "$web" "${runtime_env[@]}" -e GITHUB_RUN_ID -e JRC_BRD_READ_ACCOUNT_ID -e JRC_BRD_PUBLISH_SCOPE -e JRC_BRD_OPERATOR_URL -e JRC_BRD_OPERATOR_EMAIL -e JRC_BRD_OPERATOR_ID -e JRC_BRD_OPERATOR_PASSWORD \
  -v "$infra/lab.ru:/qa/lab.ru:ro" --entrypoint bundle "$candidate" exec puma -C /dev/null -b tcp://0.0.0.0:3000 /qa/lab.ru
test "$(docker inspect --format '{{.Image}}' "$web")" = "$image_id"
ip="$(docker inspect --format "{{(index .NetworkSettings.Networks \"$network\").IPAddress}}" "$web")"
[[ "$ip" =~ ^[0-9.]+$ ]]
export LAB_URL="http://$ip:3000"
for i in {1..60}; do
  if curl --noproxy '*' --fail --silent --max-time 3 "$LAB_URL/health" >/dev/null; then break; fi
  if [ "$(docker inspect --format '{{.State.Running}}' "$web")" != true ]; then break; fi
  sleep 2
done
curl --noproxy '*' --fail --silent --max-time 6 "$LAB_URL/health" >/dev/null || { docker logs --tail 20 "$web" 2>&1 | grep -E 'Error|/qa/lab.ru' | cut -c1-120; exit 1; }
cp "$infra/check.mjs" tests/playwright/image-check.mjs
node tests/playwright/image-check.mjs || { docker logs --tail 160 "$web" 2>&1 | grep -E 'Error|Exception|/qa/lab.ru' | cut -c1-135 | tail -18; exit 1; }
for c in "$rails" "$sidekiq" "$web"; do
  test "$(docker inspect --format '{{.State.Running}}' "$c")" = true
done
lab_account=$(cat "$RUNNER_TEMP/fixtures/account")
[[ "$lab_account" =~ ^[1-9][0-9]*$ ]]
test "$(docker exec "$postgres" psql -At -U postgres -d backoffice_candidate_smoke_test -c "SELECT count(*),count(distinct external_ref),count(*) filter(where status='inactive'),count(*) filter(where code='LAB-LOCAL' and external_ref='brd:queue:8' and status='active'),count(*) filter(where code='SAC' and external_ref='brd:queue:7') FROM jrc_contact_center_queues WHERE account_id=$lab_account AND external_ref like 'brd:queue:%'")" = '10|10|8|1|1'
echo BATCH_DATABASE_OK
web="$prefix-personal"
export JRC_BRD_PUBLISH_SCOPE="$(cat "$RUNNER_TEMP/fixtures/individual-scope")"
export LAB_OPERATOR_PASSWORD="$(openssl rand -hex 32)"
echo "::add-mask::$LAB_OPERATOR_PASSWORD"
docker run -d --name "$web" "${runtime_env[@]}" -e GITHUB_RUN_ID -e JRC_BRD_READ_ACCOUNT_ID -e JRC_BRD_PUBLISH_SCOPE -e LAB_OPERATOR_PASSWORD \
  -v "$infra/lab.ru:/qa/lab.ru:ro" --entrypoint bundle "$candidate" exec puma -C /dev/null -b tcp://0.0.0.0:3000 /qa/lab.ru
test "$(docker inspect --format '{{.Image}}' "$web")" = "$image_id"
ip="$(docker inspect --format "{{(index .NetworkSettings.Networks \"$network\").IPAddress}}" "$web")"
[[ "$ip" =~ ^[0-9.]+$ ]]
export LAB_URL="http://$ip:3000"
for i in {1..60}; do
  if curl --noproxy '*' --fail --silent --max-time 3 "$LAB_URL/health" >/dev/null; then break; fi
  if [ "$(docker inspect --format '{{.State.Running}}' "$web")" != true ]; then break; fi
  sleep 2
done
curl --noproxy '*' --fail --silent --max-time 6 "$LAB_URL/health" >/dev/null || { docker logs --tail 20 "$web" 2>&1 | grep -E 'Error|/qa/lab.ru' | cut -c1-120; exit 1; }
# Four existing JRC logins preceded these five users on the same internal IP.
# Respect the configured five-minute login window without changing any limits.
echo 'Waiting for a full login window before the independent 5-user scenario'
sleep 305
JRC_PERSONAL_QA=1 node tests/playwright/image-check.mjs
for c in "$rails" "$sidekiq" "$web"; do
  test "$(docker inspect --format '{{.State.Running}}' "$c")" = true
done
echo IMAGE_RUNTIME_AND_BROWSER_OK
