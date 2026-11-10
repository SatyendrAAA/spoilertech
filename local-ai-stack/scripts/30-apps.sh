#!/usr/bin/env bash
# Desktop apps: Upscayl, Dyad, InvokeAI (Launcher), VoiceStudio.
# Everything here is a native app — none of it needs Docker.

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"

have brew || die "Homebrew missing — run scripts/10-core.sh first"
is_arm_mac || warn "Non-Apple-Silicon: adapt the download names below."

# ---------- cask apps ----------
for cask in upscayl dyad; do
  log "Cask: $cask"
  if brew list --cask "$cask" >/dev/null 2>&1; then
    ok "$cask already installed"
  else
    brew install --cask "$cask" || warn "cask $cask failed — download manually from the project releases page"
  fi
done

# ---------- InvokeAI launcher ----------
log "InvokeAI — Community Edition launcher"
if [ -d "/Applications/Invoke Community Edition.app" ]; then
  ok "Invoke launcher already in /Applications"
else
  API="https://api.github.com/repos/invoke-ai/launcher/releases/latest"
  DMG_URL=$(curl -fsSL "$API" | grep -o 'https://[^"]*arm64\.dmg' | head -1 || true)
  if [ -n "${DMG_URL:-}" ]; then
    TMP_DMG="$HOME/Downloads/invoke-launcher-arm64.dmg"
    hint "Downloading $(basename "$DMG_URL")"
    curl -fL --progress-bar "$DMG_URL" -o "$TMP_DMG" || die "download failed"
    MOUNT=$(hdiutil attach "$TMP_DMG" -nobrowse -quiet | tail -1 | awk '{print $NF}')
    if [ -d "$MOUNT" ]; then
      APP=$(find "$MOUNT" -maxdepth 1 -name "*.app" -print -quit)
      [ -n "$APP" ] && cp -R "$APP" /Applications/ && ok "copied $(basename "$APP") to /Applications"
      hdiutil detach "$MOUNT" -quiet || true
    fi
  else
    warn "Could not resolve the latest arm64 DMG. Open: https://github.com/invoke-ai/launcher/releases/latest"
  fi
fi
hint "First launch: let the launcher create its venv in ~/invokeai, then pick the Metal/MPS device."

# ---------- VoiceStudio ----------
log "VoiceStudio (voice clone / design / dub)"
if [ -d "/Applications/VoiceStudio.app" ]; then
  ok "VoiceStudio already installed"
elif confirm "Install VoiceStudio via its official install script (voicestudio.sh, AGPL-3.0)?"; then
  curl -fsSL https://voicestudio.sh/install | sh || warn "Installer failed — grab the macOS .dmg from https://github.com/debpalash/VoiceStudio/releases"
else
  hint "Skipped. Manual: https://github.com/debpalash/VoiceStudio/releases"
fi

if [ -d "/Applications/VoiceStudio.app" ]; then
  hint "If macOS says 'VoiceStudio is damaged', that's Gatekeeper, not corruption:"
  hint "  xattr -dr com.apple.quarantine /Applications/VoiceStudio.app"
  hint "Keep the default OmniVoice engine for personal work; switch engines in Model Manager for commercial terms."
fi

echo
ok "Desktop apps done."
hint "Next: make router   (free-tier LLM routing), then make shorts / agent / chat"
