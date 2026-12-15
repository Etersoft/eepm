#!/usr/bin/env bash
set -euo pipefail

export EGET_IPFS_API="${EGET_IPFS_API:-/ip4/91.232.225.49/tcp/5001}"
ipfs --api "$EGET_IPFS_API" --timeout 20s id >/dev/null
mkdir -p ipfs/{logs,errors,github}
: > ipfs/failed

# One writer per pipeline, with a pause between applications to limit API requests.
index=0
for app in "$@"; do
  if [ "$index" -gt 0 ]; then
    sleep 90
  fi
  index=$((index + 1))
  free_mb=$(df -Pm . | awk 'END {print $4}') || free_mb=unknown
  echo "[$index/$#] Starting $app (free: $free_mb MiB)"
  if bash ci/prepare_ipfs.sh "$app"; then
    echo "OK download $app"
  else
    rc=$?
    echo "$app" >> ipfs/failed
    echo "WARN download failed: $app (exit $rc), see ipfs/errors/$app-download.log"
  fi
done

test -s /var/lib/eepm/eget-ipfs-db.txt
cp /var/lib/eepm/eget-ipfs-db.txt ipfs/
