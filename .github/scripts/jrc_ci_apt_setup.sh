#!/usr/bin/env bash
# Only owned disposable Actions runners; never a workstation or client host.
set -euo pipefail
test "${GITHUB_ACTIONS:-}" = true
test "${RUNNER_ENVIRONMENT:-}" = github-hosted
test "${GITHUB_REPOSITORY:-}" = ClaudioHideki/jrc-conversas-lab2
test "${RUNNER_OS:-}" = Linux
grep -q '^ID=ubuntu$' /etc/os-release
grep -q '^VERSION_CODENAME=noble$' /etc/os-release

python3 -B script/jrc_ci_ubuntu_sources_test.py

# Connectivity is a preliminary probe. APT must still validate signed metadata.
suites=(noble noble-updates noble-backports noble-security)
mirror=''
for candidate in https://archive.ubuntu.com/ubuntu https://azure.archive.ubuntu.com/ubuntu https://mirrors.edge.kernel.org/ubuntu; do
  reachable=true
  for suite in "${suites[@]}"; do
    url="$candidate/dists/$suite/InRelease"
    status=''
    if status=$(curl --ipv4 --proto '=https' --proto-redir '=https' --location \
      --fail --silent --show-error --connect-timeout 5 --max-time 10 \
      --output /dev/null --write-out '%{http_code}' -- "$url") && [ "$status" = 200 ]; then
      printf 'CI Ubuntu connectivity OK: %s HTTP=%s\n' "$url" "$status"
    else
      printf 'CI Ubuntu connectivity failed: %s HTTP=%s\n' "$url" "${status:-000}" >&2
      reachable=false
      break
    fi
  done
  if [ "$reachable" = true ]; then
    mirror="$candidate"
    printf 'CI Ubuntu mirror selected: %s (APT signature verification follows)\n' "$mirror"
    # The same authenticated settings apply to every bounded recovery attempt.
    printf '%s\n' 'Acquire::ForceIPv4 "true";' 'Acquire::Retries "2";' \
      'Acquire::http::Timeout "20";' 'Acquire::https::Timeout "20";' 'APT::Update::Error-Mode "any";' \
      'Acquire::AllowInsecureRepositories "false";' 'Acquire::AllowDowngradeToInsecureRepositories "false";' \
      'APT::Get::AllowUnauthenticated "false";' |
      sudo tee /etc/apt/apt.conf.d/99-jrc-disposable-ci-network >/dev/null
    # Two installs per reviewed mirror at most. A 404 can occur between a
    # successful signed index update and a mirror finishing its package sync.
    for attempt in 1 2; do
      sudo --preserve-env=GITHUB_ACTIONS,RUNNER_ENVIRONMENT,GITHUB_REPOSITORY,RUNNER_OS \
        python3 -B .github/scripts/jrc_ci_ubuntu_sources.py "$mirror"
      sudo apt-get update
      printf 'CI Ubuntu APT metadata update passed with signature checks enabled: %s attempt=%s\n' "$mirror" "$attempt"
      install_log="$(mktemp /tmp/call-center-apt-install.XXXXXX.txt)"
      if sudo apt-get install -y --no-install-recommends "$@" 2>&1 | tee "$install_log"; then
        printf 'CI Ubuntu packages installed with verified indexes: %s attempt=%s\n' "$mirror" "$attempt"
        exit 0
      else
        install_status=("${PIPESTATUS[@]}")
      fi
      # Failed logging, dependency resolution, signatures, hashes and all
      # unrecognized errors stop immediately rather than selecting a mirror.
      if [ "${install_status[1]}" != 0 ]; then exit "${install_status[1]}"; fi
      if [ "${install_status[0]}" != 100 ] || ! python3 -B .github/scripts/jrc_ci_ubuntu_sources.py \
        --transient-package-miss "$mirror" "$install_log"; then
        exit "${install_status[0]}"
      fi
      printf 'CI Ubuntu package 404: refreshing signed metadata before bounded recovery, mirror=%s attempt=%s/2\n' "$mirror" "$attempt" >&2
    done
  fi
done
echo 'No approved HTTPS Ubuntu mirror completed verified package installation within the bounded attempts; preparation stopped.' >&2
exit 100
