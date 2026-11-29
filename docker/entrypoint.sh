#!/usr/bin/env bash
set -euo pipefail

IMAGE_HOME="/home/paseo"

: "${HOME:=$IMAGE_HOME}"
: "${XDG_CONFIG_HOME:=${HOME}/.config}"
: "${XDG_DATA_HOME:=${HOME}/.local/share}"
: "${XDG_STATE_HOME:=${HOME}/.local/state}"
: "${XDG_CACHE_HOME:=${HOME}/.cache}"
: "${NPM_CONFIG_PREFIX:=${HOME}/.local/npm-global}"
: "${PASEO_BOOTSTRAP_HOME_TOOLS:=true}"

export HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME NPM_CONFIG_PREFIX

ensure_dir() {
  local dir="$1"
  mkdir -p "$dir"
  if [[ "$(id -u)" == "0" ]]; then
    local owner
    owner="$(stat -c "%u" "$dir")"
    if [[ "$owner" == "0" ]]; then
      chown paseo:paseo "$dir"
    fi
  fi
}

ensure_dir "$HOME"
ensure_dir "${HOME}/.local"
ensure_dir "${HOME}/.local/bin"
ensure_dir "$NPM_CONFIG_PREFIX"
ensure_dir "${NPM_CONFIG_PREFIX}/bin"
ensure_dir "$XDG_CONFIG_HOME"
ensure_dir "${XDG_CONFIG_HOME}/mise"
ensure_dir "$XDG_DATA_HOME"
ensure_dir "$XDG_STATE_HOME"
ensure_dir "$XDG_CACHE_HOME"

# Only launch async bootstrap when starting the Paseo daemon (no command override).
# Double-fork via subshell so the background bootstrap is reparented to tini (PID 1)
# and reaped on exit instead of becoming a zombie under Paseo Supervisor after exec.
if [[ "$#" -eq 0 && "${PASEO_BOOTSTRAP_HOME_TOOLS}" != "false" ]]; then
  if [[ "$(id -u)" == "0" ]]; then
    (gosu paseo /usr/local/bin/paseo-bootstrap-home-tools </dev/null >/dev/null 2>&1 &)
  else
    (/usr/local/bin/paseo-bootstrap-home-tools </dev/null >/dev/null 2>&1 &)
  fi
fi

exec /usr/local/bin/paseo-docker-entrypoint "$@"
