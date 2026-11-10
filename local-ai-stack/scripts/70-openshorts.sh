#!/usr/bin/env bash
# OpenShorts — self-hosted Opus Clip alternative (MIT core).
# Docker Compose, CPU-only by default; on Apple Silicon expect ~5-8 min per clip.
#
# Usage: scripts/70-openshorts.sh [--start]

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
load_env

START=0
[ "${1:-}" = "--start" ] && START=1

have docker || die "Docker missing — run scripts/10-core.sh first"
docker info >/dev/null 2>&1 || die "Docker daemon not running (colima start)"

DEST="$STACK_ROOT/openshorts"
clone_or_update "https://github.com/mutonby/openshorts.git" "$DEST"
cd "$DEST"

[ -f .env ] || { cp .env.example .env; ok "created .env"; }

RAM=$(ram_gb)
JOBS=1
[ "$RAM" -ge 32 ] && JOBS=2

# Model picks. On CPU, "small" whisper + int8 is the sane default.
LLM_MODEL_VAL="${FREELLMAPI_MODEL:-}"
LLM_BASE_VAL="${FREELLMAPI_BASE_URL:-}"
LLM_KEY_VAL="${FREELLMAPI_KEY:-}"

python3 - "$JOBS" "$LLM_BASE_VAL" "$LLM_MODEL_VAL" "$LLM_KEY_VAL" <<'PY'
import re, sys, pathlib
jobs, base, model, key = sys.argv[1:5]
p = pathlib.Path(".env")
lines = [l for l in p.read_text().splitlines() if not re.match(r'^\s*(LLM_|MAX_CONCURRENT_JOBS|WHISPER_|GEMINI_API_KEY)', l)]
lines += [
    "",
    "# --- local-ai-stack overrides ---",
    f"MAX_CONCURRENT_JOBS={jobs}",
    "WHISPER_MODEL=small",
    "WHISPER_DEVICE=cpu",
    "WHISPER_COMPUTE=int8",
]
if base and model:
    lines += [
        "# Moment detection routed to FreeLLMAPI instead of Gemini",
        f"LLM_BASE_URL={base.replace('localhost', 'host.docker.internal').replace('127.0.0.1', 'host.docker.internal')}",
        f"LLM_MODEL={model}",
        f"LLM_API_KEY={key or 'dummy'}",
        "LLM_TIMEOUT=600",
    ]
p.write_text("\n".join(lines) + "\n")
PY
ok "wrote .env (jobs=$JOBS, whisper=small, LLM override=$([ -n "$LLM_BASE_VAL" ] && echo on || echo off))"

cat <<EOF

OpenShorts prepared at $DEST
  UI  : http://localhost:5175
  API : http://localhost:8000/docs

Cost/quality trade-offs on this machine:
  - CPU pipeline: roughly 5-8 min per 8-minute source video. Queue overnight, not live.
  - Moment detection needs *some* LLM:
      * \$0 path: LLM_BASE_URL=http://host.docker.internal:3001/v1 (done above if .env had FREELLMAPI_*)
      * Simple path: paste a free Google AI Studio key in Settings (frame stages still use it)
  - Dubbing/UGC generation use ElevenLabs/fal.ai keys — leave them off and no audio/video
    leaves the machine; only transcript text goes to the model.
EOF

if [ "$START" -eq 1 ]; then
  echo
  log "Building and starting (first build is slow — 10-20 min)"
  docker compose up --build -d
  hint "Watch progress: docker compose logs -f backend"
else
  hint "Start with: cd $DEST && docker compose up --build -d   (or re-run with --start)"
fi
