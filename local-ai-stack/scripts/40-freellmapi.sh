#!/usr/bin/env bash
# FreeLLMAPI — one OpenAI-compatible endpoint in front of many free tiers.
# This is the spine of the $0 stack: Vane, OpenShorts, OpenManus and Claude Code
# all point at http://localhost:3001/v1 instead of a paid provider.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

have docker || die "Docker missing — run scripts/10-core.sh first"
docker info >/dev/null 2>&1 || die "Docker daemon not running (colima start)"

log "FreeLLMAPI"
if docker ps -a --format '{{.Names}}' | grep -qx freellmapi; then
  ok "container exists"
  if docker ps --format '{{.Names}}' | grep -qx freellmapi; then
    ok "already running on :3001"
  else
    docker start freellmapi >/dev/null && ok "restarted"
  fi
else
  hint "Official installer: writes ~/freellmapi, generates an encryption key, pulls the image."
  if confirm "Run the official installer from freellmapi.co?"; then
    curl -fsSL https://freellmapi.co/install.sh | bash || die "installer failed"
  else
    hint "Manual path: docker pull + env file per https://github.com/tashfeenahmed/freellmapi"
    exit 0
  fi
fi

log "Waiting for http://localhost:3001"
if wait_for_http "http://localhost:3001" 40; then
  ok "router is up"
else
  warn "Not responding yet. Check: docker logs --tail 60 freellmapi"
fi

cat <<'EOF'

Next, in the dashboard at http://localhost:3001
  1. Keys page      -> paste free-tier keys (Google AI Studio, Groq, Cerebras,
                       Mistral, GitHub Models, Cloudflare, OpenRouter free routes).
  2. Fallback Chain -> order matters: put the fast, high-quota providers first.
                       Use a separate chain for coding if you mostly write code.
  3. Keys header    -> copy the unified key (freellmapi-...).

Then put it in the stack .env:

  FREELLMAPI_BASE_URL=http://localhost:3001/v1
  FREELLMAPI_KEY=freellmapi-xxxxxxxx
  FREELLMAPI_MODEL=<pick a model id from the dashboard>

Rules that keep it free and working:
  - Personal experimentation only; free tiers are not for client deliverables.
  - FreeLLMAPI is a local secrets store — never expose :3001 beyond loopback.
  - Keep a local Ollama model configured as last resort so you never hard-fail.
EOF

# ---------- point Claude Code at it ----------
log "Claude Code / agents"
if have node; then
  hint "Recommended: npx freellmapi launch      (keeps credentials out of config files)"
fi
hint "Manual: export ANTHROPIC_BASE_URL=http://localhost:3001  and  ANTHROPIC_AUTH_TOKEN=\$FREELLMAPI_KEY"
hint "The router speaks Anthropic's /v1/messages, so Claude Code works without an Anthropic plan."
hint "Cursor/Continue/Zed: OpenAI-compatible base URL http://localhost:3001/v1 + unified key."

ok "Router ready."
