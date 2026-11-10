#!/usr/bin/env bash
# Vane (the renamed Perplexica) — self-hosted answer engine with cited sources.
# MIT. Docker image bundles SearXNG, so search itself never phones a paid API.
#
# Usage: scripts/45-vane.sh [--recreate]

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
load_env

RECREATE=0
[ "${1:-}" = "--recreate" ] && RECREATE=1

have docker || die "Docker missing — run scripts/10-core.sh first"
docker info >/dev/null 2>&1 || die "Docker daemon not running (colima start)"

if port_busy 3000 && ! docker ps --format '{{.Names}}' | grep -qx vane; then
  die "Port 3000 is taken by something else. Stop it, or edit the -p flag below."
fi

if docker ps -a --format '{{.Names}}' | grep -qx vane; then
  if [ "$RECREATE" -eq 1 ]; then
    log "Recreating Vane container"
    docker rm -f vane >/dev/null
  else
    ok "Vane container exists"
    docker start vane >/dev/null 2>&1 || true
  fi
fi

if ! docker ps --format '{{.Names}}' | grep -qx vane; then
  log "Starting Vane on :3000"
  docker run -d -p 3000:3000 \
    -v vane-data:/home/vane/data \
    --name vane \
    --restart unless-stopped \
    itzcrazykns1337/vane:latest
fi

if wait_for_http "http://localhost:3000" 60; then
  ok "Vane up at http://localhost:3000"
else
  warn "Not responding yet — first boot pulls the SearXNG bundle. Check: docker logs vane"
fi

cat <<EOF

Configure providers once, in Vane's setup screen:

  A) Fully local (no keys, GPU or big RAM)
     Provider : Ollama
     Base URL : http://host.docker.internal:11434/v1
     Model    : ${OLLAMA_CHAT_MODEL:-qwen3:8b}
     Requires : Ollama bound to 0.0.0.0 (scripts/10-core.sh --expose-ollama)

  B) Free tiers via your router (recommended — faster, still \$0)
     Provider : OpenAI-compatible
     Base URL : http://host.docker.internal:3001/v1
     API key  : \${FREELLMAPI_KEY}   (unified freellmapi key)
     Model    : a concrete model id from the FreeLLMAPI dashboard
                (if "auto" is rejected, pick an explicit id)

  C) Free Gemini key only
     Provider : Google Gemini, paste an AI Studio key.

Notes
  - host.docker.internal is how a container reaches the Mac. Keep the router and
    Ollama on loopback and let Docker bridge in; do not publish :3001 publicly.
  - Docker on macOS has no Metal access, so a *local* Ollama is intentionally
    outside the VM. Model load happens on the host GPU, which is what you want.
  - This container and Odysseus both bundle SearXNG — run one or the other if RAM is tight.
EOF
