#!/usr/bin/env bash
# Core toolchain: Homebrew packages, container runtime, Ollama, shell env.
# Idempotent — re-running only installs what is missing.
#
# Usage:  scripts/10-core.sh [--expose-ollama]

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

EXPOSE_OLLAMA=0
for arg in "$@"; do
  case "$arg" in
    --expose-ollama) EXPOSE_OLLAMA=1 ;;
    *) die "Unknown flag: $arg" ;;
  esac
done

is_arm_mac || warn "Not an Apple Silicon Mac — paths and MPS notes may not apply."

# ---------- 1. Xcode CLT ----------
log "Xcode command line tools"
if xcode-select -p >/dev/null 2>&1; then
  ok "already installed"
else
  warn "Missing. Run: xcode-select --install   (then re-run this script)"
  exit 1
fi

# ---------- 2. Homebrew ----------
log "Homebrew"
if have brew; then
  ok "$(brew --version | head -1)"
else
  hint "Installing Homebrew (needs your macOS password once)."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  if [ -x /opt/homebrew/bin/brew ]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
    printf '\neval "$(/opt/homebrew/bin/brew shellenv)"\n' >> "$HOME/.zprofile"
  fi
fi

# ---------- 3. CLI packages ----------
log "CLI packages"
PACKAGES=(
  git curl wget jq watch
  ffmpeg tmux
  python@3.11 python@3.12
  uv node
  ollama
  colima docker docker-compose
)
brew list --formula >/dev/null 2>&1 || true
for pkg in "${PACKAGES[@]}"; do
  if brew list --formula "$pkg" >/dev/null 2>&1; then
    ok "$pkg present"
  else
    log "Installing $pkg"
    brew install "$pkg" || warn "brew install $pkg failed — continuing"
  fi
done

# ---------- 4. docker compose plugin ----------
log "docker compose plugin wiring"
PLUGIN_DIR="$(brew_prefix)/lib/docker/cli-plugins"
ensure_dir "$HOME/.docker"
[ -f "$HOME/.docker/config.json" ] || echo '{}' > "$HOME/.docker/config.json"
if have jq; then
  tmp=$(mktemp)
  jq --arg d "$PLUGIN_DIR" \
     '. + {cliPluginsExtraDirs: (((.["cliPluginsExtraDirs"] // []) + [$d]) | unique)}' \
     "$HOME/.docker/config.json" > "$tmp" && mv "$tmp" "$HOME/.docker/config.json"
  ok "cliPluginsExtraDirs includes $PLUGIN_DIR"
else
  warn "jq missing; add $PLUGIN_DIR to cliPluginsExtraDirs manually"
fi

# ---------- 5. container VM ----------
log "Container VM (colima)"
RAM=$(ram_gb)
if [ "$RAM" -ge 32 ]; then VM_MEM=12; VM_CPU=6
elif [ "$RAM" -ge 24 ]; then VM_MEM=10; VM_CPU=5
else VM_MEM=6; VM_CPU=4
fi
if colima status >/dev/null 2>&1; then
  ok "colima already running"
else
  hint "Starting colima with ${VM_CPU} CPU / ${VM_MEM} GB RAM / 80 GB disk."
  hint "Rule of thumb: a quarter of your RAM goes to the VM, half to local models, the rest to macOS."
  colima start --cpu "$VM_CPU" --memory "$VM_MEM" --disk 80 --vm-type vz || {
    warn "vz VM type failed, retrying with qemu"
    colima start --cpu "$VM_CPU" --memory "$VM_MEM" --disk 80
  }
fi
if docker info >/dev/null 2>&1; then ok "docker daemon reachable"; else warn "docker daemon not reachable yet"; fi
if docker compose version >/dev/null 2>&1; then ok "$(docker compose version --short 2>/dev/null || echo 'compose available')"; else warn "docker compose not found — check cliPluginsExtraDirs"; fi

# ---------- 6. Ollama ----------
log "Ollama"
launchctl setenv OLLAMA_CONTEXT_LENGTH 16384 2>/dev/null || true   # OpenShorts/Vane need >4096
launchctl setenv OLLAMA_FLASH_ATTENTION 1 2>/dev/null || true
launchctl setenv OLLAMA_KV_CACHE_TYPE q8_0 2>/dev/null || true
if [ "$EXPOSE_OLLAMA" -eq 1 ]; then
  warn "Binding Ollama to 0.0.0.0 so Docker containers can reach it. LAN-visible."
  hint "Keep the macOS firewall on; never port-forward 11434."
  launchctl setenv OLLAMA_HOST 0.0.0.0:11434 2>/dev/null || true
else
  launchctl setenv OLLAMA_HOST 127.0.0.1:11434 2>/dev/null || true
  hint "Ollama stays on loopback. If Vane/OpenShorts must reach it from a container, re-run with --expose-ollama"
fi
brew services start ollama >/dev/null 2>&1 || warn "Could not start ollama via brew services"
if wait_for_http "http://127.0.0.1:11434/api/tags" 20; then
  ok "Ollama serving on :11434"
else
  warn "Ollama not responding yet. Check: brew services list | grep ollama"
fi

# ---------- 7. shell conveniences ----------
log "Shell helpers"
MARKER="# >>> local-ai-stack >>>"
ZSHRC="$HOME/.zshrc"
touch "$ZSHRC"
if ! grep -q "$MARKER" "$ZSHRC" 2>/dev/null; then
  cat >> "$ZSHRC" <<'EOF'

# >>> local-ai-stack >>>
export STACK_ROOT="$HOME/ai-stack"
# FreeLLMAPI as a drop-in OpenAI/Anthropic endpoint (see docs/ROUTING.md)
alias llm-env='set -a; . "$STACK_ROOT/.env"; set +a'
# Claude Code against your own router — run `llm-env` first
export ANTHROPIC_BASE_URL="${ANTHROPIC_BASE_URL:-http://localhost:3001}"
# <<< local-ai-stack <<<
EOF
  ok "added helpers to ~/.zshrc"
else
  ok "helpers already present"
fi

echo
ok "Core toolchain ready."
hint "Next: make models   (pulls a chat model sized to your RAM)"
