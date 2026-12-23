#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
# GitHub PR tests run the checkout. GitLab passes its installed package explicitly.
APP="$1"
epm_bin="${2:-$REPO_ROOT/bin/epm}"
ID="$("$epm_bin" print info -d)"
VERSION_ID="$("$epm_bin" print info -v)"
CI_SYSTEM_ID="$ID-$VERSION_ID"

PROJECT_DIR="${CI_PROJECT_DIR:-$REPO_ROOT}"
RESULTS_ROOT="$PROJECT_DIR/epm-results/$CI_SYSTEM_ID"

PLAY_DIR="$RESULTS_ROOT/epm-play-versions"
ERR_DIR="$RESULTS_ROOT/epm-errors"
LOG_DIR="$RESULTS_ROOT/epm-logs"
REQ_DIR="$RESULTS_ROOT/epm-requires"
FILES_DIR="$RESULTS_ROOT/epm-files"

mkdir -p "$PLAY_DIR" "$ERR_DIR" "$LOG_DIR" "$REQ_DIR" "$FILES_DIR"
if [ -n "${3:-}" ]; then
  # Image tags such as fedora:latest cannot be inferred from epm print info.
  printf '%s\n' "$3" > "$RESULTS_ROOT/image"
fi

LOG_FILE="$LOG_DIR/$APP.log"

has_failure_markers() {
  # dpkg-shlibdeps reports missing private bundled libraries in successful repacks.
  grep -Ev '^(dpkg-shlibdeps: error: cannot find library |dpkg-shlibdeps: error: cannot continue due to the errors listed above$|dh_shlibdeps: error: )' "$LOG_FILE" | \
    grep -Eq '(^|[[:space:]])ERROR: |^FATAL: |There was some error during (install|run)|^X .+: FAIL$|^make: \*\*\* .* Error [0-9]+|^dh_[^:]+: error: |^dpkg-[^:]+: error: |^WARNING: Can'\''t find converted (deb|rpm)'
}

get_package_name() {
  local app="$1"

  if [[ "$app" == *=* ]]; then
    "$epm_bin" play --package-name "${app%%=*}" "${app#*=}"
  else
    "$epm_bin" play --package-name "$app"
  fi
}

PLAY_OPTS=(--latest)
unset EGET_IPFS_HITS
if [ -n "${CI_USE_IPFS:-}" ]; then
  PLAY_OPTS+=(--ipfs)
fi
if [ -n "${CI_DOWNLOAD:-}" ]; then
  # The same URL -> CID table is used for all tests. Never update it here.
  test -s "$PROJECT_DIR/ipfs/eget-ipfs-db.txt"
  test -f "$PROJECT_DIR/ipfs/failed"
  if grep -Fxq -- "$APP" "$PROJECT_DIR/ipfs/failed"; then
    echo "ERROR: p11 download failed for $APP; see ipfs/errors/$APP-download.log" | tee "$ERR_DIR/$APP.log"
    exit 1
  fi
  cp "$PROJECT_DIR/ipfs/eget-ipfs-db.txt" /var/lib/eepm/
  unset EGET_IPFS_FORCE_LOAD
  export EPM_IPFS_DB_UPDATE_SKIPPING=1
  export EGET_GITHUB_CACHE="$PROJECT_DIR/ipfs/github"
  # Debian and Fedora recipes may select different upstream packages.
  if [ "$ID" = ALTLinux ]; then
    export EGET_IPFS_ONLY=1
    mkdir -p "$RESULTS_ROOT/ipfs-hits"
    export EGET_IPFS_HITS="$RESULTS_ROOT/$APP.hits"
    : > "$EGET_IPFS_HITS"
  fi
fi

echo "Installing $APP"

set +e
"$epm_bin" play "${PLAY_OPTS[@]}" --auto "$APP" 2>&1 | tee "$LOG_FILE"
rc=${PIPESTATUS[0]}
set -e

if [ "$rc" -eq 0 ] && has_failure_markers; then
  echo "Detected failure marker in $LOG_FILE"
  rc=1
fi

collect_metadata() {
  local package version release
  local -a packages installed=()
  read -ra packages <<< "$1"
  for package in "${packages[@]}"; do
    [[ "$package" =~ ^[[:alnum:]_][[:alnum:]_.+-]*$ ]] || continue
    version=$("$epm_bin" --quiet print version for package "$package") || continue
    [[ -n "$version" && "$version" != *[[:space:]]* ]] || continue
    installed+=("$package")
    # Match tests/update_versions.sh: only repacked RPMs carry the vendor release.
    release=$("$epm_bin" --quiet print release for package "$package") || release=""
    [[ "$release" == epm1.repacked.* ]] || release=""
    printf '%s%s\n' "$version" "${release:+ ${release#epm1.repacked.}}" > "$PLAY_DIR/$package"
  done
  if [ "${#installed[@]}" -eq 0 ]; then
    echo "WARNING: No installed package version found for $APP"
    return
  fi

  # The public indexes use the play name, including the edition, not the RPM name.
  "$epm_bin" --quiet req "${installed[@]}" > "$REQ_DIR/$APP" || rm -f "$REQ_DIR/$APP"
  "$epm_bin" --quiet ql "${installed[@]}" > "$FILES_DIR/$APP" || rm -f "$FILES_DIR/$APP"
}

# result
if [ "$rc" -eq 0 ]; then
  echo "V $APP: PASS"

  # Result metadata is best-effort and must not turn a successful test into a failure.
  if package_name="$(get_package_name "$APP")" && [[ -n "$package_name" ]]; then
    collect_metadata "$package_name"
  else
    echo "WARNING: Can't determine package name for $APP; skipping result metadata"
  fi
  if [ -n "${EGET_IPFS_HITS:-}" ]; then
    mv -- "$EGET_IPFS_HITS" "$RESULTS_ROOT/ipfs-hits/$APP"
  fi
else
  echo "X $APP: FAIL"
  mv -vf "$LOG_FILE" "$ERR_DIR/$APP.log"
fi

echo "Exit code: $rc"
exit "$rc"
