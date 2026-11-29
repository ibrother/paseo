#!/usr/bin/env bash
set -euo pipefail

: "${HOME:=/home/paseo}"
: "${XDG_CONFIG_HOME:=${HOME}/.config}"
: "${XDG_DATA_HOME:=${HOME}/.local/share}"
: "${XDG_STATE_HOME:=${HOME}/.local/state}"
: "${XDG_CACHE_HOME:=${HOME}/.cache}"
: "${NPM_CONFIG_PREFIX:=${HOME}/.local/npm-global}"

export HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME NPM_CONFIG_PREFIX

LOCAL_BIN="${HOME}/.local/bin"
STATE_DIR="${XDG_STATE_HOME}/paseo-bootstrap"
LOG_FILE="${XDG_STATE_HOME}/bootstrap-home-tools.log"
LOCK_FILE="${STATE_DIR}/bootstrap.lock"
MISE_CONFIG_FILE="${XDG_CONFIG_HOME}/mise/config.toml"

mkdir -p "${LOCAL_BIN}" "${NPM_CONFIG_PREFIX}/bin" "${STATE_DIR}" "${XDG_CONFIG_HOME}/mise"

# Fast-path exit when every bootstrap target has already completed.
if [[ -f "${STATE_DIR}/mise.done" &&
      -f "${STATE_DIR}/agy.done" &&
      -f "${STATE_DIR}/codex.done" &&
      -f "${STATE_DIR}/claude.done" &&
      -f "${STATE_DIR}/pi.done" ]]; then
  exit 0
fi

# Prevent overlapping bootstrap runs across rapid restarts.
exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
  exit 0
fi

# Redirect all installer output to the persistent log file.
exec >>"${LOG_FILE}" 2>&1

log() {
  printf '[%s] [paseo-bootstrap] %s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$*"
}

log "Starting background bootstrap into ${HOME}"
failed=0
ran_npm=0

install_mise() {
  if [[ -f "${STATE_DIR}/mise.done" ]]; then
    return 0
  fi

  if [[ ! -x "${LOCAL_BIN}/mise" ]]; then
    log "Installing mise into ${LOCAL_BIN}/mise"
    curl -fsSL --retry 3 --retry-delay 2 https://mise.run \
      | MISE_INSTALL_PATH="${LOCAL_BIN}/mise" sh || return 1
  fi

  if [[ ! -f "${MISE_CONFIG_FILE}" ]]; then
    log "Creating initial persistent mise config at ${MISE_CONFIG_FILE}"
    cat <<'EOF' >"${MISE_CONFIG_FILE}" || return 1
[tools]
ast-grep = "latest"
duckdb = "latest"
fd = "latest"
gh = "latest"
"github:boyter/scc" = "latest"
gitleaks = "latest"
jq = "latest"
ripgrep = "latest"
rtk = "latest"
ruff = "latest"
sd = "latest"
shellcheck = "latest"
uv = "latest"
yq = "latest"
EOF
  fi

  log "Installing mise tools into ${XDG_DATA_HOME}/mise"
  MISE_YES=1 "${LOCAL_BIN}/mise" install || return 1
  "${LOCAL_BIN}/mise" reshim || return 1
  touch "${STATE_DIR}/mise.done" || return 1
  log "mise bootstrap completed"
}

install_agy() {
  if [[ -f "${STATE_DIR}/agy.done" ]]; then
    return 0
  fi

  if [[ ! -x "${LOCAL_BIN}/agy" ]]; then
    log "Installing Antigravity CLI (agy) into ${LOCAL_BIN}"
    curl -fsSL --retry 3 --retry-delay 2 https://antigravity.google/cli/install.sh \
      | bash -s -- --dir "${LOCAL_BIN}" || return 1
  fi

  touch "${STATE_DIR}/agy.done" || return 1
  log "Antigravity CLI bootstrap completed"
}

install_npm_agent() {
  local name="$1"
  local bin_name="$2"
  local pkg="$3"
  shift 3

  if [[ -f "${STATE_DIR}/${name}.done" ]]; then
    return 0
  fi

  if [[ ! -x "${NPM_CONFIG_PREFIX}/bin/${bin_name}" ]]; then
    log "Installing ${pkg} into ${NPM_CONFIG_PREFIX}"
    npm install -g "$@" "${pkg}" || return 1
    ran_npm=1
  fi

  touch "${STATE_DIR}/${name}.done" || return 1
  log "${pkg} bootstrap completed"
}

if ! install_mise; then
  log "ERROR: mise bootstrap failed (will retry on next container start)"
  failed=1
fi

if ! install_agy; then
  log "ERROR: agy bootstrap failed (will retry on next container start)"
  failed=1
fi

if ! install_npm_agent "codex" "codex" "@openai/codex"; then
  log "ERROR: @openai/codex bootstrap failed (will retry on next container start)"
  failed=1
fi

if ! install_npm_agent "claude" "claude" "@anthropic-ai/claude-code"; then
  log "ERROR: @anthropic-ai/claude-code bootstrap failed (will retry on next container start)"
  failed=1
fi

if ! install_npm_agent "pi" "pi" "@earendil-works/pi-coding-agent" --ignore-scripts; then
  log "ERROR: @earendil-works/pi-coding-agent bootstrap failed (will retry on next container start)"
  failed=1
fi

if [[ "${ran_npm}" -eq 1 ]]; then
  npm cache clean --force || true
fi

if [[ "${failed}" -eq 0 ]]; then
  log "Background bootstrap finished successfully"
else
  log "Background bootstrap finished with partial failures"
fi
