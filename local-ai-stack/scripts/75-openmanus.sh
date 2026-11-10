#!/usr/bin/env bash
# OpenManus — autonomous agent that plans, browses and writes files (MIT).
# Pointed at FreeLLMAPI by default so the agent loop does not eat a paid key.
#
# Usage: scripts/75-openmanus.sh [--run]

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
load_env

RUN=0
[ "${1:-}" = "--run" ] && RUN=1

have uv || die "uv missing — run scripts/10-core.sh first (or: brew install uv)"

DEST="$STACK_ROOT/OpenManus"
clone_or_update "https://github.com/FoundationAgents/OpenManus.git" "$DEST"
cd "$DEST"

if [ ! -d .venv ]; then
  log "Creating python 3.12 venv"
  uv venv --python 3.12
fi
VENV_PY="$DEST/.venv/bin/python"
log "Installing requirements"
uv pip install --python "$VENV_PY" -r requirements.txt >/dev/null || die "dependency install failed"

ensure_dir config
[ -f config/config.toml ] || { cp config/config.example.toml config/config.toml; ok "created config/config.toml"; }

# Prefer the router; fall back to local Ollama; never leave placeholder keys.
if [ -n "${FREELLMAPI_BASE_URL:-}" ] && [ -n "${FREELLMAPI_KEY:-}" ]; then
  API_TYPE="openai"; MODEL="${FREELLMAPI_MODEL:?set FREELLMAPI_MODEL in .env}"
  BASE="$FREELLMAPI_BASE_URL"; KEY="$FREELLMAPI_KEY"
  ok "routing agent traffic through FreeLLMAPI ($BASE, $MODEL)"
else
  warn "FREELLMAPI_* not set — falling back to local Ollama"
  API_TYPE="ollama"; MODEL="${OLLAMA_CHAT_MODEL:-qwen3:8b}"
  BASE="http://127.0.0.1:11434/v1"; KEY="ollama"
fi

python3 - "$API_TYPE" "$MODEL" "$BASE" "$KEY" <<'PY'
import re, sys, pathlib
api_type, model, base, key = sys.argv[1:5]
p = pathlib.Path("config/config.toml")
s = p.read_text()
block = f'''[llm]
api_type = "{api_type}"
model = "{model}"
base_url = "{base}"
api_key = "{key}"
max_tokens = 8192
temperature = 0.0
'''
new, n = re.subn(r'(?ms)^\[llm\]\n(?:.*?)(?=^\[|\Z)', block + "\n", s, count=1)
if n == 0:
    new = block + "\n" + s
p.write_text(new)
print("patched [llm] in config/config.toml")
PY

cat <<EOF

OpenManus prepared at $DEST
  config: config/config.toml  ([llm] -> $BASE / $MODEL)

Agent notes:
  - Browser automation runs through browser-use as an MCP server; install Playwright
    browsers on first use if the agent asks for them.
  - Give it a scoped folder (e.g. ~/ai-stack/agent-out) rather than your home dir.
  - Multi-step browsing is token-hungry. Watch the FreeLLMAPI dashboard; when the
    chain is exhausted the agent stalls rather than silently billing you.
  - Parallel token burn across providers is the #1 way people break their free tiers.

Run it:
  cd $DEST && .venv/bin/python main.py
EOF

if [ "$RUN" -eq 1 ]; then
  echo
  log "Starting OpenManus"
  exec "$DEST/.venv/bin/python" main.py
fi
