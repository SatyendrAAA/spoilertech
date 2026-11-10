#!/usr/bin/env bash
# Pull local models sized to this machine's memory.
# Bigger is not better on unified memory — one oversized model evicts everything else.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

have ollama || die "Ollama missing — run scripts/10-core.sh first"
wait_for_http "http://127.0.0.1:11434/api/tags" 10 || die "Ollama not responding on :11434"

RAM=$(ram_gb)
log "Unified memory: ${RAM} GB"

case "$RAM" in
  48|5*|6*|7*|8*|9*) CHAT=qwen3:30b-a3b; CODER=qwen2.5-coder:14b ;;
  3[0-9])            CHAT=qwen3:14b;     CODER=qwen2.5-coder:14b ;;
  2[2-9])            CHAT=qwen3:14b;     CODER=qwen2.5-coder:7b  ;;
  *)                 CHAT=qwen3:8b;      CODER=qwen2.5-coder:7b  ;;
esac

pull() {
  local model=$1 why=$2
  if ollama list 2>/dev/null | awk 'NR>1 {print $1}' | grep -qx "$model"; then
    ok "$model already pulled ($why)"
  else
    log "Pulling $model ($why)"
    ollama pull "$model" || warn "pull failed: $model"
  fi
}

pull "$CHAT"                    "general chat — Odysseus, Vane, OpenManus"
pull "$CODER"                   "code generation — Dyad"
pull "nomic-embed-text"         "embeddings / local memory"
pull "llama3.2-vision"          "image Q&A (optional, ~8 GB)"

echo
log "Loaded models"
ollama list

echo
hint "Keep only 1-2 models resident. Ollama unloads after 5 min idle by default."
hint "Checkpoint sizes: 8B ~5 GB, 14B ~9 GB, 30B-A3B ~18 GB. Leave 4-6 GB for macOS."
ok "Local models ready. Next: make apps"
