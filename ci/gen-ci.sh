#!/bin/bash
set -ef

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
GEN_DIR="$SCRIPT_DIR/gen-ci.d"

. "$GEN_DIR/header.sh"
. "$GEN_DIR/download.sh"
. "$GEN_DIR/tests.sh"
. "$GEN_DIR/summary.sh"

# Manual runs never update IPFS or publish results.
RESULTS_LABEL="custom"
if [ "${CI_PIPELINE_SOURCE:-}" = web ]; then
  CI_APPS="${CI_APPS:-libicu77}"
  CI_SYSTEMS="${CI_SYSTEMS:-alt:p11}"
  unset FULL_TEST GET_VERSION CI_DOWNLOAD CI_USE_IPFS CI_IPFS_UPDATE
fi

# Presets
FULL_TEST="${FULL_TEST:-}"
GET_VERSION="${GET_VERSION:-}"
if [ -n "$FULL_TEST" ] && [ -n "$GET_VERSION" ]; then
  echo "ERROR: FULL_TEST and GET_VERSION cannot be set together" >&2
  exit 1
fi

USE_DOWNLOAD=0
USE_IPFS=0

if [ -n "$FULL_TEST" ]; then
  systems="alt:sisyphus debian:bookworm fedora:latest"
  USE_DOWNLOAD=1
  USE_IPFS=1
  CI_APPS=""
  RESULTS_LABEL="full-test"
elif [ -n "$GET_VERSION" ]; then
  systems="alt:p11 alt:sisyphus"
  USE_DOWNLOAD=1
  USE_IPFS=1
  CI_APPS=""
  RESULTS_LABEL="get-version"
fi

# Generate read-only previews for forks and development branches.
if [ "${CI_PIPELINE_SOURCE:-}" != schedule ] || [ "${CI_PROJECT_PATH:-}" != EPM/eepm ] ||
   [ "${CI_COMMIT_BRANCH:-}" != devel ]; then
  RESULTS_LABEL=custom
fi

# Get applications list
if [ -n "${CI_APPS:-}" ]; then
  apps="$CI_APPS"
elif [ -n "$GET_VERSION" ]; then
  # Match tests/update_versions.sh: also check non-default editions.
  apps=$(./bin/epmp --full-list-all --short)
else
  apps=$(./bin/epmp --short 2>/dev/null)
fi
[ -n "$apps" ] || { echo "No applications to test" >&2; exit 1; }

# Get systems list
if [ -n "${systems:-}" ]; then
  :
elif [ -n "${CI_SYSTEMS:-}" ]; then
  systems="$CI_SYSTEMS"
else
  systems="alt:sisyphus debian:bookworm"
fi

# Never update IPFS from parallel application tests.
if [ -n "${CI_DOWNLOAD:-}${CI_IPFS_UPDATE:-}" ]; then
  USE_DOWNLOAD=1
fi

# IPFS play flag (off by default)
if [ -n "${CI_USE_IPFS:-}" ] || [ "$USE_DOWNLOAD" -eq 1 ]; then
  USE_IPFS=1
fi

for app in $apps; do
  [[ "$app" =~ ^[[:alnum:]_][[:alnum:]_.+=-]*$ ]] || { echo "Invalid application: $app" >&2; exit 1; }
done
for system in $systems; do
  [[ "$system" =~ ^[[:alnum:]][[:alnum:]_.:-]*$ ]] || { echo "Invalid image: $system" >&2; exit 1; }
done

header
build_jobs

if [ "$USE_DOWNLOAD" -eq 1 ]; then
  download_jobs
fi

tests
summary
