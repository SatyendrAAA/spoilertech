#!/usr/bin/env bash
# Shared helpers for every local-ai-stack script.
# Source this, do not execute it.

set -euo pipefail

STACK_ROOT="${STACK_ROOT:-$HOME/ai-stack}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ENV_FILE:-$REPO_ROOT/.env}"

if [ -t 1 ]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
  C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_RED=$'\033[31m'; C_BLUE=$'\033[34m'
else
  C_RESET=''; C_BOLD=''; C_DIM=''; C_GREEN=''; C_YELLOW=''; C_RED=''; C_BLUE=''
fi

log()  { printf '%s==>%s %s\n' "$C_BLUE" "$C_RESET" "$*"; }
ok()   { printf '%s  ok%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn() { printf '%s  !!%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
die()  { printf '%s  xx%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }
hint() { printf '%s     %s%s\n' "$C_DIM" "$*" "$C_RESET"; }

have() { command -v "$1" >/dev/null 2>&1; }

is_macos()    { [ "$(uname -s)" = "Darwin" ]; }
is_arm_mac()  { is_macos && [ "$(uname -m)" = "arm64" ]; }

ram_gb() {
  if is_macos; then
    echo $(( $(sysctl -n hw.memsize) / 1073741824 ))
  else
    awk '/MemTotal/ {printf "%d", $2/1048576}' /proc/meminfo
  fi
}

disk_free_gb() {
  df -Pk / | awk 'NR==2 {printf "%d", $4/1048576}'
}

port_busy() {
  lsof -nP -iTCP:"$1" -sTCP:LISTEN >/dev/null 2>&1
}

load_env() {
  if [ -f "$ENV_FILE" ]; then
    set -a
    # shellcheck disable=SC1090
    . "$ENV_FILE"
    set +a
  else
    warn "No .env found at $ENV_FILE — copy .env.example and fill it in."
  fi
}

require_env() {
  local name=$1
  [ -n "${!name:-}" ] || die "$name is empty. Set it in $ENV_FILE"
}

confirm() {
  local reply
  printf '%s?%s %s [y/N] ' "$C_YELLOW" "$C_RESET" "${1:-Continue?}"
  read -r reply || reply=''
  [[ "${reply:-}" =~ ^[Yy]$ ]]
}

ensure_dir() { mkdir -p "$1"; }

brew_prefix() { brew --prefix 2>/dev/null || echo /opt/homebrew; }

# Clone once, or fast-forward an existing checkout.
clone_or_update() {
  local url=$1 dest=$2
  ensure_dir "$(dirname "$dest")"
  if [ -d "$dest/.git" ]; then
    log "Updating $(basename "$dest")"
    git -C "$dest" pull --ff-only || warn "Could not fast-forward $dest — leaving it as is."
  else
    log "Cloning $url"
    git clone --depth 1 "$url" "$dest"
  fi
}

wait_for_http() {
  local url=$1 tries=${2:-40} i=0
  while [ "$i" -lt "$tries" ]; do
    if curl -fsS -o /dev/null --max-time 3 "$url"; then return 0; fi
    i=$((i+1)); sleep 3
  done
  return 1
}
