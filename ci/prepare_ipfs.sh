#!/usr/bin/env bash
set -euo pipefail

APP="$1"

# vars
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

PROJECT_DIR="${CI_PROJECT_DIR:-$REPO_ROOT}"
RESULTS_ROOT="$PROJECT_DIR/ipfs"

ERR_DIR="$RESULTS_ROOT/errors"
LOG_DIR="$RESULTS_ROOT/logs"

mkdir -p "$LOG_DIR" "$ERR_DIR"

LOG_FILE="$LOG_DIR/$APP-download.log"
ERR_FILE="$ERR_DIR/$APP-download.log"

# ipfs flags
export EGET_IPFS_FORCE_LOAD=1
export EGET_IPFS_VERIFY=1
export EPM_IPFS_DB_UPDATE_SKIPPING=1
export EGET_GITHUB_CACHE="$RESULTS_ROOT/github"
export EGET_IPFS="${EGET_IPFS:-local}"
export EGET_IPFS_API="${EGET_IPFS_API:-/ip4/91.232.225.49/tcp/5001}"

# --download-only copies the payload into EPMCURDIR. Keep only the shared
# IPFS database, GitHub cache and logs between applications.
work=$(mktemp -d "$PROJECT_DIR/.epm-download.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd "$work"
export EPMCURDIR="$work" TMPDIR="$work" BIGTMPDIR="$work"

if /usr/bin/epm play --latest --auto --download-only --ipfs "$APP" >"$LOG_FILE" 2>&1; then
  rm -f -- "$ERR_FILE"
else
  rc=$?
  mv -f -- "$LOG_FILE" "$ERR_FILE"
  exit "$rc"
fi
