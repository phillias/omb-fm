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

# shellcheck disable=SC1091
if ! source "$HOME/.agents/keys/load-keys.sh" >/dev/null 2>&1; then
  exit 1
fi

runtime_env=$(mktemp "${TMPDIR:-/tmp}/openmausbot-env.XXXXXX")
mounts_override=$(mktemp "${TMPDIR:-/tmp}/openmausbot-mounts.XXXXXX.yaml")
cleanup() {
  rm -f "$runtime_env"
  rm -f "$mounts_override"
}
trap cleanup EXIT

if [[ ! -v OMB_MISE_INSTALLS_DIR ]]; then OMB_MISE_INSTALLS_DIR="$HOME/.local/share/mise/installs"; fi
if [[ ! -v OMB_MISE_SHIMS_DIR ]]; then OMB_MISE_SHIMS_DIR="$HOME/.local/share/mise/shims"; fi
if [[ ! -v OMB_OPENCODE_DATA_DIR ]]; then OMB_OPENCODE_DATA_DIR="$HOME/.local/share/opencode"; fi
if [[ ! -v OMB_OPENCODE_CONFIG_DIR ]]; then OMB_OPENCODE_CONFIG_DIR="$HOME/.config/opencode"; fi
if [[ ! -v OMB_LOCAL_BIN_DIR ]]; then OMB_LOCAL_BIN_DIR="$HOME/.local/bin"; fi
export OMB_MISE_INSTALLS_DIR OMB_MISE_SHIMS_DIR OMB_OPENCODE_DATA_DIR OMB_OPENCODE_CONFIG_DIR OMB_LOCAL_BIN_DIR

yaml_quote() {
  printf "'%s'" "${1//\'/\'\'}"
}

add_mount() {
  local source=$1 target=$2 read_only=$3
  [[ -n "$source" ]] || return 0
  {
    printf '      - type: bind\n'
    printf '        source: '; yaml_quote "$source"; printf '\n'
    printf '        target: '; yaml_quote "$target"; printf '\n'
    if [[ "$read_only" == 1 ]]; then printf '        read_only: true\n'; fi
  } >>"$mounts_override"
}

printf 'services:\n  omb:\n    volumes:\n' >"$mounts_override"
add_mount "$OMB_MISE_INSTALLS_DIR" "${OMB_MISE_INSTALLS_MOUNT:-${OMB_AGENT_MOUNT_ROOT:-${HOME:-/host-agent}}/.local/share/mise/installs}" 1
add_mount "$OMB_MISE_SHIMS_DIR" "${OMB_MISE_SHIMS_MOUNT:-${OMB_AGENT_MOUNT_ROOT:-${HOME:-/host-agent}}/.local/share/mise/shims}" 1
add_mount "$OMB_OPENCODE_DATA_DIR" "${OMB_OPENCODE_DATA_MOUNT:-/data/.local/share/opencode}" 0
add_mount "$OMB_OPENCODE_CONFIG_DIR" "${OMB_OPENCODE_CONFIG_MOUNT:-/data/.config/opencode}" 1
add_mount "$OMB_LOCAL_BIN_DIR" "${OMB_LOCAL_BIN_MOUNT:-${OMB_AGENT_MOUNT_ROOT:-${HOME:-/host-agent}}/.local/bin}" 1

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
} >"$runtime_env"

while IFS= read -r -d '' entry; do
  key=${entry%%=*}
  if is_credential_name "$key"; then
    unset "$key"
  fi
done < <(env -0)

cd "$(dirname "$0")/../.."
export OMB_RUNTIME_ENV_FILE="$runtime_env"
compose=(docker compose -f deploy/omb/compose.yaml)
compose+=( -f "$mounts_override" )
if [[ "${OMB_BUILD:-0}" == 1 ]]; then
  "${compose[@]}" up -d --build
else
  "${compose[@]}" pull omb
  "${compose[@]}" up -d
fi
