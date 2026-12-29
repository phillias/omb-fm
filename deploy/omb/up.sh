#!/usr/bin/env bash
set -euo pipefail

declare -A environment_before
while IFS= read -r -d '' entry; do
  environment_before["${entry%%=*}"]="${entry#*=}"
done < <(env -0)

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
    if [[ ${environment_before["$key"]+present} == present && ${environment_before["$key"]} == "$value" ]]; then
      continue
    fi
    if [[ "$value" == *$'\n'* || "$value" == *$'\r'* ]]; then
      printf 'vault credential %s contains a newline\n' "$key" >&2
      exit 1
    fi
    printf '%s=%s\n' "$key" "$value"
  done < <(env -0)
} >"$runtime_env"

cd "$(dirname "$0")/../.."
docker compose --env-file "$runtime_env" -f deploy/omb/compose.yaml up -d --build
