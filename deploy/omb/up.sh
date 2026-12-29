#!/usr/bin/env bash
set -euo pipefail

set -a
source "$HOME/.agents/keys/load-keys.sh" >/dev/null 2>&1
set +a

runtime_env=$(mktemp "${TMPDIR:-/tmp}/openmausbot-env.XXXXXX")
cleanup() {
  rm -f "$runtime_env"
}
trap cleanup EXIT

{
  printf 'OMB_RUNTIME_ENV_FILE=%s\n' "$runtime_env"
  while IFS= read -r -d '' entry; do
    key=${entry%%=*}
    value=${entry#*=}
    if [[ "$key" == "BWS_ACCESS_TOKEN" || "$key" == "OMB_BWS_LOAD_KEYS_SECRET_ID" ]]; then
      continue
    fi
    case "$key" in
      *_API_*|*_KEY|*_KEY_*|*_PASSWORD|*_SECRET|*_TOKEN) ;;
      *) continue ;;
    esac
    if [[ "$value" == *$'\n'* || "$value" == *$'\r'* ]]; then
      printf 'vault credential %s contains a newline\n' "$key" >&2
      exit 1
    fi
    printf '%s=%s\n' "$key" "$value"
  done < <(env -0)
} >"$runtime_env"

cd "$(dirname "$0")/../.."
compose=(docker compose --env-file "$runtime_env" -f deploy/omb/compose.yaml)
if [[ "${OMB_BUILD:-0}" == 1 ]]; then
  "${compose[@]}" up -d --build
else
  "${compose[@]}" pull omb
  "${compose[@]}" up -d
fi
