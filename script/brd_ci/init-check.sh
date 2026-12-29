#!/usr/bin/env bash
set -euo pipefail
umask 077
test "$GITHUB_REPOSITORY_ID" = 1402004925
test "$GITHUB_REF_NAME" = 'codex/brd-hml-cd92dce78-init'
test "$RUNNER_ENVIRONMENT" = github-hosted
test "$GITHUB_EVENT_NAME" = push
test "$(git rev-parse HEAD^1)" = "cd92dce7858d4466adc2df87573155e1a025ca5a"
test "$(git rev-parse HEAD^1^{tree})" = "80fd74980975159db97b38b62d68576b7d307c1d"
git diff --exit-code HEAD^1 HEAD -- . ':!script/brd_ci/init-check.sh' ':!.github/workflows/brd-init-check.yml'
prev='ghcr.io/claudiohideki/jrc-conversas-lab2@sha256:651344fca5ea3a87a53ade388b115b4e135ccf5a32362e93d17fb05892f15f93'
next='ghcr.io/claudiohideki/jrc-conversas-lab2@sha256:1b4f837730c5fe11d8f54623e9b0c8492a35a87e52f47abb7a3310c0f2138b9f'
database='pgvector/pgvector:pg16@sha256:7b822b0aac60967beb1ea5e576b8602c94c300a157d187f385ae3e0da199b90a'
cache='redis:7.4.0-alpine@sha256:c35af3bbcef51a62c8bae5a9a563c6f1b60d7ebaea4cb5a3ccbcc157580ae098'
for image in "$database" "$cache" "$prev" "$next"; do
  docker pull --platform linux/amd64 -q "$image"
done
verify_image() {
  test "$(docker image inspect --format '{{.Id}}' "$1")" = "$2"
  test "$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$1")" = "$3"
  test "$(docker run --rm --network none --entrypoint cat "$1" /app/.git_sha)" = "$3"
  docker run --rm --network none --entrypoint sh "$1" -ec 'cd /app && test -x docker/entrypoints/rails.sh && sha256sum docker/entrypoints/rails.sh docker/entrypoints/helpers/pg_database_url.rb Gemfile.lock db/schema.rb lib/tasks/db_enhancements.rake lib/config_loader.rb && find db/migrate -type f | sort | xargs sha256sum | sha256sum' > "$RUNNER_TEMP/$3.sums"
  echo "VERIFIED $2 $3"
}
verify_image "$prev" sha256:1c32fbab3bcc86f03234444b03f7f3bceb868edd78ba20e09af2294e739ccb5d dc010004e7002ad832b735c7bd9b1b1955595ae2
verify_image "$next" sha256:8886717e8519cd12a7903cba7747216c2211ba534e0e8a68300882fb96e17a31 cd92dce7858d4466adc2df87573155e1a025ca5a
diff -u "$RUNNER_TEMP/dc010004e7002ad832b735c7bd9b1b1955595ae2.sums" "$RUNNER_TEMP/cd92dce7858d4466adc2df87573155e1a025ca5a.sums"
echo INIT_FILES_IDENTICAL
net="lab-init-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT"
pg="$net-pg"
rd="$net-redis"
db='isolated_brd_init_test'
docker network create --internal "$net"
test "$(docker network inspect -f '{{.Internal}}' "$net")" = true
docker run --rm -d --network "$net" --name "$pg" --tmpfs /var/lib/postgresql/data:rw,size=1200m \
  -e POSTGRES_DB="$db" -e POSTGRES_PASSWORD=ephemeral-only "$database"
docker run --rm -d --network "$net" --name "$rd" "$cache" redis-server --save "" --appendonly no
for n in {1..45}; do
  if docker exec "$pg" pg_isready -h 127.0.0.1 -U postgres -d "$db" >/dev/null; then break; fi
  sleep 1
done
sql() { docker exec "$pg" psql -XAtq -v ON_ERROR_STOP=1 -U postgres -d "$db" -c "$1"; }
test "$(sql 'select current_database()')" = "$db"
test "$(sql "select count(*) from pg_tables where schemaname='public'")" = 0
test "$(docker exec "$rd" redis-cli ping)" = PONG
opts=(--rm --pull never --network "$net" --cpus 2 --memory 4g
  -e NODE_ENV=production -e RAILS_ENV=production -e INSTALLATION_ENV=docker -e DB_POOL_SIZE=8
  -e POSTGRES_HOST="$pg" -e POSTGRES_PORT=5432 -e POSTGRES_USERNAME=postgres -e POSTGRES_PASSWORD=ephemeral-only
  -e POSTGRES_DATABASE="$db" -e REDIS_URL="redis://$rd:6379/15"
  -e SECRET_KEY_BASE="$(openssl rand -hex 64)" -e DEFAULT_LOCALE=pt_BR -e RAILS_LOG_TO_STDOUT=true
  -e ACTIVE_RECORD_ENCRYPTION_PRIMARY_KEY="$(openssl rand -hex 32)"
  -e ACTIVE_RECORD_ENCRYPTION_DETERMINISTIC_KEY="$(openssl rand -hex 32)"
  -e ACTIVE_RECORD_ENCRYPTION_KEY_DERIVATION_SALT="$(openssl rand -hex 32)"
  -e ACTIVE_STORAGE_SERVICE=local -e FRONTEND_URL=https://lab.example.test -e APP_HOST=lab.example.test
  -e FORCE_SSL=true -e JRC_BROKER_ENABLED=true -e JRC_BROKER_CREDENTIAL_KEY="$(openssl rand -base64 32)"
  -e JRC_BROKER_ALLOWED_ORIGINS=https://broker.example.test)
echo "PHASE synthetic predecessor schema"
docker run "${opts[@]}" -e SCHEMA=/app/db/schema.rb --entrypoint bundle "$prev" exec rails db:schema:load > "$RUNNER_TEMP/schema.log" 2>&1 || {
  grep -E 'Error|aborted!|Caused by' "$RUNNER_TEMP/schema.log" | cut -c1-170 | head -15
  exit 1
}
test "$(sql "select count(*) from schema_migrations where version='20261228151000'")" = 1
test "$(sql "select to_regclass('public.ar_internal_metadata') is not null")" = t
sql "insert into accounts(name,created_at,updated_at) values('Synthetic init sentinel',now(),now())"
fingerprint() {
  sql "select row_to_json(a) from accounts a where name='Synthetic init sentinel';select version from schema_migrations order by version" | sha256sum
}
before="$(fingerprint)"
failed=0
probe() {
  local log="$RUNNER_TEMP/$1.log" rc=0
  echo "PHASE $1"
  timeout 240 docker run "${opts[@]}" --entrypoint docker/entrypoints/rails.sh "$2" bundle exec rails db:chatwoot_prepare > "$log" 2>&1 || rc=$?
  echo "INIT_EXIT $1 $rc"
  grep -E 'Database ready|dependencies are satisfied|Loading Installation config|Bundle complete|^rails aborted!|^bin/rails aborted!|^[A-Za-z:]+(Error|Exception)|^Caused by:|^Tasks:|^PG::' "$log" | cut -c1-165 | head -25 || true
  if [ "$rc" -ne 0 ]; then
    failed=1
    return
  fi
  grep -q 'Database ready to accept connections' "$log"
  grep -q 'Loading Installation config' "$log"
  test "$(fingerprint)" = "$before"
  echo "PRESERVED $1 $(sql 'select count(*) from schema_migrations') $(sql 'select count(*) from installation_configs')"
}
probe baseline "$prev"
probe upgrade "$next"
probe repeat "$next"
probe rollback "$prev"
test "$failed" = 0
echo SYNTHETIC_INIT_SEQUENCE_OK
