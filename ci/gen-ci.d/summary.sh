summary()
{
  cat <<'EOF'
summary_ci:
  stage: summary
  image: alt:p11
  when: always
  artifacts:
    expire_in: 1 day
    reports:
      junit: summary.xml
    paths:
EOF
  if [ "$RESULTS_LABEL" = custom ]; then
    echo "      - results"
    case " $systems " in
      *" alt:p11 "*|*" alt:sisyphus "*) echo "      - releases" ;;
    esac
  else
    echo "      - releases"
  fi
  cat <<'EOF'
  before_script:
    - bash ci/setup.sh alt summary
EOF
  # Include the planned applications so a job without artifacts is visible too.
  printf '    - python3 ci/summary.py "%s"' "${systems//$'\n'/ }"
  if [ "$USE_DOWNLOAD" = 1 ]; then
    printf ' --download'
  fi
  local app
  for app in $apps; do
    printf ' %s' "$app"
  done
  echo
  if [ "$RESULTS_LABEL" = custom ]; then
    echo '  script:'
    echo '    - python3 ci/collect-results.py custom'
  else
    cat <<EOF
  resource_group: epm-ci-results
  environment:
    name: epm-ci-results
    action: prepare
  script:
    - bash ci/push-results-ci.sh $RESULTS_LABEL
EOF
  fi
}
