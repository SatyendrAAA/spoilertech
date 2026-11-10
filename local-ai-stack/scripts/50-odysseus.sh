#!/usr/bin/env bash
# Odysseus (PewDiePie's self-hosted AI workspace) — the ChatGPT replacement.
#
# On Apple Silicon the native path is mandatory for good local inference:
# Docker cannot reach the Metal GPU, so Cookbook models in a container run on CPU.
#
# Usage: scripts/50-odysseus.sh [--prepare-only] [--lan]

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
load_env

PREPARE_ONLY=0
LAN=0
for arg in "$@"; do
  case "$arg" in
    --prepare-only) PREPARE_ONLY=1 ;;
    --lan) LAN=1 ;;
    *) die "Unknown flag: $arg" ;;
  esac
done

is_arm_mac || warn "Non-Apple-Silicon: use docker compose instead (see README)."

DEST="$STACK_ROOT/odysseus"
clone_or_update "https://github.com/odysseus-dev/odysseus.git" "$DEST"

cd "$DEST"

if [ ! -f .env ]; then
  cp .env.example .env
  ok "created .env from .env.example"
else
  ok ".env already present"
fi

# AirPlay squats on 7000 on many Macs; the mac launcher uses 7860 by default.
if [ "$LAN" -eq 1 ]; then
  warn "LAN mode: Odysseus will listen on all interfaces. Keep AUTH_ENABLED=true."
  export ODYSSEUS_HOST=0.0.0.0
else
  hint "Loopback only. For phone access over Tailscale, re-run with --lan."
fi

have tmux || warn "tmux missing — Cookbook uses it for background model downloads/serves"

cat <<EOF

Odysseus is prepared at $DEST
  UI (native)   : http://127.0.0.1:7860
  Admin password: printed on first start (check the terminal / docker compose logs)

Wire it to the $0 stack after launch, in Settings:
  * Local model  : http://127.0.0.1:11434/v1   model ${OLLAMA_CHAT_MODEL:-qwen3:8b}
  * Free router  : http://127.0.0.1:3001/v1    key \${FREELLMAPI_KEY}
  * Cookbook     : hardware-aware model picks — trust it, it reads this Mac's RAM.
EOF

if [ "$PREPARE_ONLY" -eq 1 ]; then
  echo
  ok "Prepared only. Start with: cd $DEST && ./start-macos.sh"
  exit 0
fi

echo
log "Starting Odysseus natively (Ctrl-C to stop)"
[ -x ./start-macos.sh ] || { chmod +x ./start-macos.sh 2>/dev/null || die "start-macos.sh missing"; }
exec ./start-macos.sh
