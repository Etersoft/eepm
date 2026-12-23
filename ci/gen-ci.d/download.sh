download_jobs()
{
  cat <<'EOF'
download_all_p11:
  stage: download_test
  image: alt:p11
  resource_group: epm-ipfs-download
  timeout: 2 days
  dependencies: [build_eepm_alt]
  before_script:
    - bash ci/setup.sh alt download
  script:
EOF
  printf '    - bash ci/download-all.sh'
  local app
  for app in $apps; do
    printf ' %s' "$app"
  done
  echo
  cat <<'EOF'
  artifacts:
    when: always
    expire_in: 7 days
    paths:
      - ipfs

# Do not send all download logs to every test container.
ipfs_index:
  stage: ipfs_index
  image: alt:p11
  dependencies: [download_all_p11]
  script:
    - test -s ipfs/eget-ipfs-db.txt
  artifacts:
    expire_in: 7 days
    paths:
      - ipfs/eget-ipfs-db.txt
      - ipfs/failed
      - ipfs/github

EOF
}
