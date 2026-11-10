#!/usr/bin/env bash
# Pre-flight: what this machine is, what it can realistically run,
# and what is still missing. Read-only — installs nothing.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

printf '\n%sLocal AI stack — pre-flight%s\n' "$C_BOLD" "$C_RESET"
printf '%s%s%s\n\n' "$C_DIM" "checked $(date '+%Y-%m-%d %H:%M %Z')" "$C_RESET"

# ---------- machine ----------
OS_NAME=$(uname -s)
OS_VER=$(uname -r)
CHIP=$(uname -m)
if is_macos; then
  OS_VER=$(sw_vers -productVersion)
  CHIP=$(sysctl -n machdep.cpu.brand_string 2>/dev/null || echo "$CHIP")
  MODEL=$(sysctl -n hw.model 2>/dev/null || echo unknown)
  printf '  %-12s %s (%s)\n' "OS:" "macOS $OS_VER" "$MODEL"
else
  printf '  %-12s %s %s\n' "OS:" "$OS_NAME" "$OS_VER"
fi
RAM=$(ram_gb)
FREE=$(disk_free_gb)
printf '  %-12s %s\n' "CPU:" "$CHIP"
if is_macos; then printf '  %-12s %s GB unified memory\n' "RAM:" "$RAM"
else printf '  %-12s %s GB\n' "RAM:" "$RAM"; fi
printf '  %-12s %s GB free on /\n' "Disk:" "$FREE"

if is_arm_mac; then
  ok "Apple Silicon detected — Metal/MPS acceleration available for local models."
elif is_macos; then
  warn "Intel Mac. Everything CPU-only; expect 5-10x slower generation. Use API routing instead of local weights."
else
  warn "This advisor targets macOS Apple Silicon. Linux works for the Docker tools; CUDA notes live in the README."
fi

# ---------- tiering ----------
echo
log "Hardware tier"
if   [ "$RAM" -ge 48 ]; then TIER="A"; MODEL="qwen3:30b-a3b"; IMG="flux dev / SDXL"
elif [ "$RAM" -ge 30 ]; then TIER="B"; MODEL="qwen3:14b";     IMG="flux schnell fp8 / SDXL"
elif [ "$RAM" -ge 22 ]; then TIER="B-"; MODEL="qwen3:14b";    IMG="SDXL (Flux only quantised)"
else                          TIER="C"; MODEL="qwen3:8b";     IMG="SDXL / SD1.5 only"
fi
printf '  tier %-3s chat model: %-16s image: %s\n' "$TIER" "$MODEL" "$IMG"
case "$TIER" in
  A) hint "Comfortable: Parakeet/Whisper turbo, local video gen, 2 concurrent clip jobs." ;;
  B) hint "Sweet spot: 14B chat, Flux quantised, clip jobs one at a time." ;;
  B-) hint "Workable: keep one heavy app running at a time; give Docker 8-10 GB max." ;;
  C) hint "Lean: 8B chat, SDXL images, ACE-Step needs --cpu_offload true, skip video gen." ;;
esac

if [ "$FREE" -lt 80 ]; then
  warn "Only ${FREE} GB free. Model weights alone want ~60-90 GB. Free up space before pulling checkpoints."
fi

# ---------- tooling ----------
echo
log "Tooling"
check() {
  local bin=$1 label=$2 hinttext=$3
  if have "$bin"; then ok "$label"; else printf '%s  --%s %-22s %s\n' "$C_YELLOW" "$C_RESET" "$label" "$hinttext"; fi
}
check brew        "Homebrew"          "install: /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\""
check git         "git"               "brew install git"
check docker      "docker CLI"        "scripts/10-core.sh"
check docker-compose "docker compose" "scripts/10-core.sh"
check colima      "colima (VM)"       "scripts/10-core.sh — or install Docker Desktop"
check ollama      "Ollama"            "scripts/10-core.sh"
check node        "Node 20+"          "scripts/10-core.sh"
check uv          "uv"                "scripts/10-core.sh"
check python3     "python3"           "brew install python@3.11"
check ffmpeg      "ffmpeg"            "scripts/10-core.sh"
check jq          "jq"                "brew install jq"
check tmux        "tmux"              "scripts/10-core.sh (Odysseus Cookbook)"

if have docker; then
  if docker info >/dev/null 2>&1; then ok "Docker daemon running"; else warn "Docker installed but daemon not running (colima start / open Docker)"; fi
fi
if have ollama; then
  if curl -fsS --max-time 2 http://127.0.0.1:11434/api/tags >/dev/null 2>&1; then ok "Ollama server responding on :11434"; else warn "Ollama installed but not serving (brew services start ollama)"; fi
fi

# ---------- ports ----------
echo
log "Port map"
check_port() {
  local port=$1 name=$2
  if port_busy "$port"; then printf '%s  !!%s %-22s %s\n' "$C_YELLOW" "$C_RESET" "$name" "port $port already in use"; else printf '%s  ..%s %-22s %s\n' "$C_DIM" "$C_RESET" "$name" "port $port free"; fi
}
check_port 3000 "Vane (search)"
check_port 3001 "FreeLLMAPI router"
check_port 3900 "VoiceStudio API"
check_port 5175 "OpenShorts UI"
check_port 7860 "Odysseus (native)"
check_port 7865 "ACE-Step"
check_port 8000 "OpenShorts API"
check_port 9090 "InvokeAI"
check_port 11434 "Ollama"

# ---------- licence reminder ----------
echo
log "Personal-use posture"
hint "VoiceStudio's default OmniVoice model is non-commercial. Personal use = fine."
hint "FLUX dev weights are non-commercial too; stick to SDXL or FLUX schnell if that ever changes."
hint "FreeLLMAPI and several free tiers are for experimentation; don't resell access or ship client work on them."
hint "Never expose :3001, :7000-7860 or :11434 to the public internet."

echo
ok "Pre-flight complete. Next: make core"
