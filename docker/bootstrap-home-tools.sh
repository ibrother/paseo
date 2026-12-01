#!/usr/bin/env bash
set -euo pipefail

: "${HOME:=/home/paseo}"
: "${XDG_CONFIG_HOME:=${HOME}/.config}"
: "${XDG_DATA_HOME:=${HOME}/.local/share}"
: "${XDG_STATE_HOME:=${HOME}/.local/state}"
: "${XDG_CACHE_HOME:=${HOME}/.cache}"

export HOME XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME XDG_CACHE_HOME

LOCAL_BIN="${HOME}/.local/bin"
case ":${PATH}:" in
  *":${LOCAL_BIN}:"*) ;;
  *) export PATH="${LOCAL_BIN}:${PATH}" ;;
esac
STATE_DIR="${XDG_STATE_HOME}/paseo-bootstrap"
LOG_FILE="${XDG_STATE_HOME}/bootstrap-home-tools.log"
LOCK_FILE="${STATE_DIR}/bootstrap.lock"
MISE_CONFIG_FILE="${XDG_CONFIG_HOME}/mise/config.toml"

mkdir -p "${LOCAL_BIN}" "${STATE_DIR}" "${XDG_CONFIG_HOME}/mise"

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

install_codex() {
  if [[ -f "${STATE_DIR}/codex.done" ]]; then
    return 0
  fi

  if [[ ! -x "${LOCAL_BIN}/codex" ]]; then
    log "Installing Codex CLI into ${LOCAL_BIN}"
    curl -fsSL --retry 3 --retry-delay 2 https://chatgpt.com/codex/install.sh \
      | CODEX_NON_INTERACTIVE=true CODEX_INSTALL_DIR="${LOCAL_BIN}" sh || return 1
  fi

  touch "${STATE_DIR}/codex.done" || return 1
  log "Codex CLI bootstrap completed"
}

install_claude() {
  if [[ -f "${STATE_DIR}/claude.done" ]]; then
    return 0
  fi

  if [[ ! -x "${LOCAL_BIN}/claude" ]]; then
    log "Installing Claude Code into ${LOCAL_BIN}"
    curl -fsSL --retry 3 --retry-delay 2 https://claude.ai/install.sh \
      | bash || return 1
  fi

  touch "${STATE_DIR}/claude.done" || return 1
  log "Claude Code bootstrap completed"
}

install_pi() {
  if [[ -f "${STATE_DIR}/pi.done" ]]; then
    return 0
  fi

  if [[ ! -x "${LOCAL_BIN}/pi" ]]; then
    log "Installing Pi into ${LOCAL_BIN}"
    curl -fsSL --retry 3 --retry-delay 2 https://pi.dev/install.sh \
      | sh || return 1
  fi

  touch "${STATE_DIR}/pi.done" || return 1
  log "Pi bootstrap completed"
}

if ! install_mise; then
  log "ERROR: mise bootstrap failed (will retry on next container start)"
  failed=1
fi

if ! install_agy; then
  log "ERROR: agy bootstrap failed (will retry on next container start)"
  failed=1
fi

if ! install_codex; then
  log "ERROR: codex bootstrap failed (will retry on next container start)"
  failed=1
fi

if ! install_claude; then
  log "ERROR: claude bootstrap failed (will retry on next container start)"
  failed=1
fi

if ! install_pi; then
  log "ERROR: pi bootstrap failed (will retry on next container start)"
  failed=1
fi

if [[ "${failed}" -eq 0 ]]; then
  log "Background bootstrap finished successfully"
else
  log "Background bootstrap finished with partial failures"
fi
