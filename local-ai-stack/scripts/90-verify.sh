#!/usr/bin/env bash
# Smoke test: is every piece of the stack actually alive right now?

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
load_env

printf '\n%sStack health%s\n\n' "$C_BOLD" "$C_RESET"

row() {
  local name=$1 port=$2 path=$3
  if port_busy "$port"; then
    if [ -n "$path" ] && curl -fsS -o /dev/null --max-time 4 "http://127.0.0.1:${port}${path}" 2>/dev/null; then
      printf '%s  up %s %-22s http://localhost:%s\n' "$C_GREEN" "$C_RESET" "$name" "$port"
    else
      printf '%s  ?? %s %-22s port open, HTTP check failed\n' "$C_YELLOW" "$C_RESET" "$name"
    fi
  else
    printf '%s  -- %s %-22s not running\n' "$C_DIM" "$C_RESET" "$name"
  fi
}

row "FreeLLMAPI router" 3001 "/v1/models"
row "Vane"              3000 ""
row "Odysseus (native)" 7860 ""
row "ACE-Step"          7865 ""
row "InvokeAI"          9090 ""
row "OpenShorts UI"     5175 ""
row "OpenShorts API"    8000 "/docs"
row "VoiceStudio API"   3900 ""
row "Ollama"            11434 "/api/tags"

echo
if have docker; then
  log "Containers"
  docker ps --format '  {{.Names}}\t{{.Status}}\t{{.Ports}}' 2>/dev/null || warn "docker not reachable"
fi

if have ollama; then
  echo
  log "Local models"
  ollama list 2>/dev/null || warn "ollama not reachable"
fi

echo
log "Router sanity check"
if [ -n "${FREELLMAPI_KEY:-}" ]; then
  curl -fsS --max-time 8 -H "Authorization: Bearer $FREELLMAPI_KEY" \
    http://127.0.0.1:3001/v1/models >/dev/null 2>&1 \
    && ok "unified key accepted by /v1/models" \
    || warn "router rejected the key — re-copy it from the dashboard"
else
  hint "FREELLMAPI_KEY not set in .env — skipping"
fi

echo
hint "Expected disk footprint once models are pulled: 60-90 GB."
hint "Backups that matter: ~/ai-stack (configs), the vane-data volume, ~/freellmapi."
