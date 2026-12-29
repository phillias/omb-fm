#!/usr/bin/env bash
set -euo pipefail

is_credential_name() {
  case "$1" in
    *_API_*|*_KEY|*_KEY_*|*_PASSWORD|*_SECRET|*_TOKEN) return 0 ;;
    *) return 1 ;;
  esac
}

while IFS= read -r -d '' entry; do
  key=${entry%%=*}
  if [[ "$key" != "BWS_ACCESS_TOKEN" && "$key" != "OMB_BWS_LOAD_KEYS_SECRET_ID" ]] && is_credential_name "$key"; then
    unset "$key"
  fi
done < <(env -0)

loader_output=$(mktemp "${TMPDIR:-/tmp}/openmausbot-keys.XXXXXX")
runtime_env=$(mktemp "${TMPDIR:-/tmp}/openmausbot-env.XXXXXX")
cleanup() {
  rm -f "$loader_output" "$runtime_env"
}
trap cleanup EXIT

# shellcheck disable=SC1091
if ! (source "$HOME/.agents/keys/load-keys.sh") >"$loader_output"; then
  exit 1
fi

write_credential() {
  local key=$1 value=$2
  if [[ "$key" == "BWS_ACCESS_TOKEN" || "$key" == "OMB_BWS_LOAD_KEYS_SECRET_ID" ]]; then
    return 0
  fi
  if ! is_credential_name "$key"; then
    return 0
  fi
  if [[ "$value" == *$'\n'* || "$value" == *$'\r'* ]]; then
    printf 'vault credential %s contains a newline\n' "$key" >&2
    return 1
  fi
  printf '%s=%s\n' "$key" "$value"
}

{
  while IFS= read -r -d '' entry; do
    key=${entry%%=*}
    value=${entry#*=}
    write_credential "$key" "$value"
  done < <(env -0)
  while IFS= read -r assignment; do
    if [[ "$assignment" =~ ^([_[:alpha:]][_[:alnum:]]*)=(.*)$ ]]; then
      write_credential "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
    fi
  done <"$loader_output"
} >"$runtime_env"

cd "$(dirname "$0")/../.."
export OMB_RUNTIME_ENV_FILE="$runtime_env"
compose=(docker compose -f deploy/omb/compose.yaml)
if [[ "${OMB_BUILD:-0}" == 1 ]]; then
  "${compose[@]}" up -d --build
else
  "${compose[@]}" pull omb
  "${compose[@]}" up -d
fi
