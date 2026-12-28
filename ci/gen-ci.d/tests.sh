tests()
{
  local app system safe_app safe_system family
  cat "$GEN_DIR/anchors.yml"
  echo
  for system in $systems; do
    family=$(package_family "$system")
    safe_system="${system//[^a-zA-Z0-9_]/_}"
    for app in $apps; do
      safe_app="${app//[^a-zA-Z0-9_]/_}"
      cat <<EOF
${safe_app}_${safe_system}_test:
  extends: .test_template
  image: $system
  dependencies:
    - build_eepm_$family
EOF
      if [ "$USE_DOWNLOAD" = 1 ]; then
        echo '    - ipfs_index'
      fi
      if [ "${CI_PIPELINE_SOURCE:-}" = web ]; then
        echo '  allow_failure: false'
      fi
      echo '  before_script:'
      echo "    - bash ci/setup.sh $family test"
      echo '  script:'
      if [ "${CI_PIPELINE_SOURCE:-}" = web ]; then
        echo '    - unset CI_USE_IPFS CI_DOWNLOAD CI_IPFS_UPDATE'
      fi
      echo "    - bash ci/run_one_ci.sh $app /usr/bin/epm $system"
      echo
    done
  done
}
