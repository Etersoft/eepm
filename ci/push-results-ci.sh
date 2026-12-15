#!/usr/bin/env bash
set -euo pipefail

case "$1" in
  get-version|full-test) ;;
  *) echo "Unsupported results preset: $1" >&2; exit 1 ;;
esac
# Only scheduled presets generate this job in the devel child pipeline.
if [ "${CI_PROJECT_PATH:-}" != EPM/eepm ] || [ "${CI_COMMIT_BRANCH:-}" != devel ] ||
   [ "${CI_PIPELINE_SOURCE:-}" != parent_pipeline ]; then
  echo "Refusing to publish outside the EPM/eepm devel child pipeline" >&2
  exit 1
fi
: "${CI_PUSH_TOKEN:?Missing results repository token}"
repo=https://gitlab.eterfund.ru/EPM/epm-play-ci-results.git
branch=$(/usr/bin/epm --short --version | cut -d. -f1,2)
[[ "$branch" =~ ^[0-9]+\.[0-9]+$ ]]

# Supply credentials through Git, never in the remote URL or command line.
git_results() {
  # The credential helper expands these variables, not the calling shell.
  # shellcheck disable=SC2016
  git -c credential.helper= -c 'credential.helper=!f() {
    if [ "$1" = get ]; then
      printf "username=oauth2\npassword=%s\n" "$CI_PUSH_TOKEN"
    fi
  }; f' "$@"
}

series=$(git_results ls-remote --heads "$repo" |
  sed -En 's|^[[:xdigit:]]+[[:space:]]+refs/heads/([0-9]+\.[0-9]+)$|\1|p')
if grep -Fxq "$branch" <<< "$series"; then
  git_results clone --depth=1 --branch "$branch" "$repo" results
else
  git init -b "$branch" results
  git -C results remote add origin "$repo"
  # Carry only the IPFS history forward, never another series' test results.
  previous=$(printf '%s\n' "$series" "$branch" | sort -V |
    awk -v branch="$branch" '$0 == branch { print prev } { prev = $0 }')
  if [ -n "$previous" ]; then
    git_results -C results fetch --depth=1 --no-tags origin "refs/heads/$previous"
    git -C results restore --source=FETCH_HEAD --worktree -- ipfs/eget-ipfs-db.txt
  fi
fi

python3 ci/collect-results.py "$1" "$branch"
cd results
test -s ipfs/eget-ipfs-db.txt || { echo "No verified IPFS records" >&2; exit 1; }
git add -A
if git diff --cached --quiet; then
  echo "Nothing to commit"
  exit 0
fi
git -c user.name="Builder Robot" -c user.email="builder-robot@etersoft.ru" \
  commit -m "CI results ($1): pipeline $CI_PIPELINE_ID"
git_results push origin "HEAD:refs/heads/$branch"
