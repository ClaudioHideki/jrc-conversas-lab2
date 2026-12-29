#!/usr/bin/env bash
# Integration gate for a loaded application image, on a disposable GitHub runner.
set -euo pipefail
umask 077
test "${GITHUB_ACTIONS:-}" = true
test "${RUNNER_ENVIRONMENT:-}" = github-hosted
test "${GITHUB_REPOSITORY_ID:-}" = 1402004925
test "${RUNNER_OS:-}" = Linux
test "${RUNNER_ARCH:-}" = X64
test -z "${DOCKER_HOST:-}"
test "$(docker context show)" = default
candidate=${1:?loaded candidate reference required}
revision=${2:?expected full revision required}
scenario=${3:?clean or upgrade required}
[[ "$revision" =~ ^[0-9a-f]{40}$ ]]
case "$scenario" in clean|upgrade) ;; *) exit 64 ;; esac

# Last known good app. Change this pin only after acceptance in the target environment.
previous=ghcr.io/claudiohideki/jrc-conversas-lab2@sha256:13273018e3a3b5da4991689292f2f4b149081d82aeb5119cdcfc96f5475ea289
previous_sha=6e122657c22c99e2f543ef5073d2b2aa96916bf0
pg_image=pgvector/pgvector:pg16@sha256:7b822b0aac60967beb1ea5e576b8602c94c300a157d187f385ae3e0da199b90a
redis_image=redis:7.4.0-alpine@sha256:c35af3bbcef51a62c8bae5a9a563c6f1b60d7ebaea4cb5a3ccbcc157580ae098
verify() {
  local ref=$1 sha=$2
  test "$(docker inspect --type image --format '{{.Os}}/{{.Architecture}}' "$ref")" = linux/amd64
  test "$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$ref")" = "$sha"
  test "$(docker run --rm --pull never --network none --entrypoint cat "$ref" /app/.git_sha)" = "$sha"
  docker run --rm --pull never --network none --entrypoint sh "$ref" -ec '
    test -x docker/entrypoints/rails.sh
    test -r db/schema.rb
    test -r db/migrate/20261228151000_add_brd_report_keys_to_telephony_call_records.rb
    ruby -v
    bundle --version
    bundle check
    sha256sum Gemfile Gemfile.lock docker/entrypoints/rails.sh lib/tasks/db_enhancements.rake db/schema.rb'
  echo "IMAGE_VERIFIED $sha $(docker image inspect --format '{{.Id}}' "$ref")"
}
verify "$candidate" "$revision"
if [[ "$scenario" = upgrade ]]; then
  docker pull -q --platform linux/amd64 "$previous"
  verify "$previous" "$previous_sha"
fi
net="init-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT-$scenario"
pg="$net-pg"
rd="$net-redis"
db=synthetic_init_test
docker network create --internal "$net"
test "$(docker network inspect --format '{{.Internal}}' "$net")" = true
docker run -d --name "$pg" --network "$net" -e POSTGRES_USER=postgres -e POSTGRES_DB="$db" \
  -e POSTGRES_PASSWORD=disposable-only "$pg_image"
docker run -d --name "$rd" --network "$net" "$redis_image"
for attempt in {1..45}; do
  if docker exec "$pg" pg_isready -h 127.0.0.1 -U postgres -d "$db" >/dev/null; then break; fi
  sleep 1
done
sql() { docker exec "$pg" psql -XAtq -v ON_ERROR_STOP=1 -U postgres -d "$db" -c "$1"; }
test "$(sql 'select current_database()')" = "$db"
test "$(sql "select count(*) from pg_tables where schemaname='public'")" = 0
test "$(docker exec "$rd" redis-cli ping)" = PONG
echo "EMPTY_DATABASE $scenario $(sql 'show server_version') REDIS_PONG"
env_args=(--pull never --network "$net" --cpus 2 --memory 4g
  -e NODE_ENV=production -e RAILS_ENV=production -e INSTALLATION_ENV=docker -e DB_POOL_SIZE=8
  -e POSTGRES_HOST="$pg" -e POSTGRES_PORT=5432 -e POSTGRES_USERNAME=postgres -e POSTGRES_PASSWORD=disposable-only
  -e POSTGRES_DATABASE="$db" -e REDIS_URL="redis://$rd:6379/15"
  -e SECRET_KEY_BASE="$(openssl rand -hex 64)" -e DEFAULT_LOCALE=pt_BR -e RAILS_LOG_TO_STDOUT=true
  -e ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY="$(openssl rand -hex 32)"
  -e ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY="$(openssl rand -hex 32)"
  -e ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT="$(openssl rand -hex 32)"
  -e ACTIVE_STORAGE_SERVICE=local -e FRONTEND_URL=https://lab.example.test -e APP_HOST=lab.example.test
  -e FORCE_SSL=true -e JRC_BROKER_ENABLED=true -e JRC_BROKER_CREDENTIAL_KEY="$(openssl rand -base64 32)"
  -e JRC_BROKER_ALLOWED_ORIGINS=https://broker.example.test)
diagnose() {
  # Only synthetic service messages. Never print env, shell traces, SQL data or connection strings.
  awk '/^(bin\/)?rails aborted!|^Caused by:|^Tasks:|^PG::|^[[:alnum:]_:]+(Error|Exception)|^\/app\/(lib|app|db|config)\/|^Loading Installation config|^Database ready|^Bundle complete|^The Gemfile|^rake aborted!|^Could not find/ {if (++n<=25)print substr($0,1,200)}' "$1" |
    sed -E 's#[a-z]+://[^ ]+#<url>#g; s/[a-zA-Z0-9_+-]{32,}/<redacted>/g'
}
run_init() {
  local phase=$1 image=$2 name="$net-$1" log="$RUNNER_TEMP/$net-$1.log" rc=0 state
  timeout 360 docker run --name "$name" "${env_args[@]}" --entrypoint docker/entrypoints/rails.sh \
    "$image" bundle exec rails db:chatwoot_prepare >"$log" 2>&1 || rc=$?
  diagnose "$log"
  state=$(docker inspect --format '{{.State.Status}} {{.State.ExitCode}} {{.State.OOMKilled}}' "$name")
  echo "INIT $scenario $phase $state command_exit=$rc"
  printf '%s / %s · %s · %s · command_exit=%d (status, code, OOMKilled)\n\n' \
    "$scenario" "$phase" "$(docker inspect --format '{{.Image}}' "$name")" "$state" "$rc" >> "$GITHUB_STEP_SUMMARY"
  if [[ $rc != 0 ]]; then return "$rc"; fi
  test "$state" = 'exited 0 false'
  test "$(docker inspect --format '{{.Image}}' "$name")" = "$(docker image inspect --format '{{.Id}}' "$image")"
  grep -qF 'Database ready to accept connections' "$log"
  grep -qF 'Loading Installation config' "$log"
  test "$(sql "select count(*) from schema_migrations where version='20261228151000'")" = 1
  test "$(sql "select count(*) from information_schema.columns where table_schema='public' and table_name='telephony_call_records' and column_name in ('report_did','report_queue') and data_type='character varying'")" = 2
  test "$(sql "select count(*) from pg_indexes where schemaname='public' and tablename='telephony_call_records' and indexname in ('idx_telephony_cdr_extension_history','idx_telephony_cdr_external_identity')")" = 2
  test "$(sql "select count(*) from installation_configs")" -gt 0
  test "$(sql "select count(*) from pg_index where not indisvalid or not indisready")" = 0
  test "$(sql "select to_regclass('public.ar_internal_metadata') is not null")" = t
  echo "INIT_OK $scenario $phase Exited (0) migrations=$(sql 'select count(*) from schema_migrations') configs=$(sql 'select count(*) from installation_configs')"
}
seed_sentinels() {
  sql "with a as (insert into accounts(name,created_at,updated_at) values ('Synthetic upgrade sentinel',now(),now()) returning id)
       insert into telephony_call_records(account_id,provider,external_tenant,external_unique_id,extension,report_did,report_queue,synced_at,created_at,updated_at)
       select id,'pabx_v1','41','synthetic-01','1100','5550100','7',now(),now(),now() from a"
}
fingerprint() {
  test "$(sql "select count(*) from accounts where name='Synthetic upgrade sentinel'")" = 1 || return 1
  test "$(sql "select count(*) from telephony_call_records where external_unique_id='synthetic-01' and report_did='5550100' and report_queue='7'")" = 1 || return 1
  sql "select row_to_json(a) from accounts a where name='Synthetic upgrade sentinel';
       select row_to_json(t) from telephony_call_records t where external_unique_id='synthetic-01'" | sha256sum
}
if [[ $scenario = upgrade ]]; then
  # Both installations run through the configured entrypoint, including schema load and seeds.
  run_init predecessor "$previous"
  seed_sentinels
  original=$(fingerprint)
  sql "select version from schema_migrations order by version" | LC_ALL=C sort > "$RUNNER_TEMP/$net-before"
fi
run_init first "$candidate"
if [[ $scenario = clean ]]; then
  seed_sentinels
  original=$(fingerprint)
fi
current=$(fingerprint)
test "$original" = "$current"
versions=$(sql 'select version from schema_migrations order by version' | sha256sum)
config_count=$(sql 'select count(*) from installation_configs')
run_init repeat "$candidate"
current=$(fingerprint)
test "$original" = "$current"
if [[ $scenario = upgrade ]]; then
  sql "select version from schema_migrations order by version" | LC_ALL=C sort > "$RUNNER_TEMP/$net-after"
  LC_ALL=C comm -23 "$RUNNER_TEMP/$net-before" "$RUNNER_TEMP/$net-after" > "$RUNNER_TEMP/$net-lost"
  test ! -s "$RUNNER_TEMP/$net-lost"
fi
test "$versions" = "$(sql 'select version from schema_migrations order by version' | sha256sum)"
test "$config_count" = "$(sql 'select count(*) from installation_configs')"
test "$(docker exec "$rd" redis-cli ping)" = PONG
docker run --rm "${env_args[@]}" --entrypoint bundle "$candidate" exec rails db:abort_if_pending_migrations
docker stop "$pg" "$rd" >/dev/null
echo "INIT_GATE_OK $scenario account_and_cdr_preserved migrations_stable redis_ok"
