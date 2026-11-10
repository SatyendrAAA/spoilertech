#!/usr/bin/env bash
# ACE-Step — open music generation with vocals (Apache-2.0 code).
# Apple Silicon: MPS works, but you MUST pass --bf16 false or it errors out.
#
# Usage: scripts/65-acestep.sh [--prepare-only]

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

PREPARE_ONLY=0
[ "${1:-}" = "--prepare-only" ] && PREPARE_ONLY=1

DEST="$STACK_ROOT/ACE-Step"
RAM=$(ram_gb)

clone_or_update "https://github.com/ace-step/ACE-Step.git" "$DEST"
cd "$DEST"

PY=""
for candidate in python3.11 python3.10 python3.12; do
  if have "$candidate"; then PY=$candidate; break; fi
done
[ -n "$PY" ] || die "No python3.10-3.12 found. brew install python@3.11"

if [ ! -d .venv ]; then
  log "Creating venv with $PY"
  "$PY" -m venv .venv
fi
VENV_PY="$DEST/.venv/bin/python"

log "Installing ACE-Step (first run pulls torch — a few GB)"
"$VENV_PY" -m pip install -U pip setuptools wheel >/dev/null
"$VENV_PY" -m pip install -e . || die "pip install failed — see the repo's troubleshooting section"

log "Checkpoint space"
FREE=$(disk_free_gb)
hint "Free disk: ${FREE} GB. Weights land in ~/.cache/ace-step/checkpoints (~10 GB)."
[ "$FREE" -lt 15 ] && warn "Under 15 GB free — downloads may fail."

ARGS=(--port 7865 --bf16 false)
if [ "$RAM" -lt 24 ]; then
  warn "16-22 GB machine: enabling --cpu_offload true to avoid OOM"
  ARGS+=(--cpu_offload true)
fi

cat <<EOF

ACE-Step prepared at $DEST
  UI: http://127.0.0.1:7865

Sound-quality notes (vs Suno):
  - Push prompt detail into genre / instrumentation / BPM / vocal type.
  - Two short passes beat one long one; section-redo is cheaper than a re-roll.
  - 50-language lyrics are supported, but non-English vocal clarity varies by take.

Start it any time with:
  $DEST/.venv/bin/acestep ${ARGS[*]}
EOF

if [ "$PREPARE_ONLY" -eq 1 ]; then exit 0; fi
echo
log "Starting ACE-Step (Ctrl-C to stop)"
exec "$DEST/.venv/bin/acestep" "${ARGS[@]}"
