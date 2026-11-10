# Local AI stack — replace ~$200/month of AI SaaS with $0

An opinionated build for **one machine**: an Apple Silicon Mac with 16–36 GB of
unified memory, used for **personal work**. Ten open-source projects, sequenced so
you never have to debug two things at once.

Verified against each upstream repository on **2026-11-10**. Where the brief and
the repo disagree (licences, ports, install paths), this document follows the repo
and says so.

```bash
cd local-ai-stack
cp .env.example .env
make preflight     # read-only: what this Mac can actually run
make core          # brew, colima/docker, Ollama, shell helpers
make models        # chat + coder models sized to your RAM
make apps          # Upscayl, Dyad, InvokeAI, VoiceStudio
make router        # FreeLLMAPI, the $0 spine
make vane          # self-hosted research engine
```

---

## The verdict in 60 seconds

**The architecture decision that saves the money is not the apps — it's the
router.** One OpenAI/Anthropic-compatible endpoint (FreeLLMAPI) in front of a
dozen free tiers, with automatic failover, and a local Ollama model as the last
resort. Every app then points at `http://127.0.0.1:3001/v1` instead of at a
billing page.

| | Install immediately | Install when you need it | Treat as an experiment |
|---|---|---|---|
| | FreeLLMAPI, Odysseus, Vane, Upscayl, VoiceStudio | InvokeAI, ACE-Step | Dyad, OpenManus, OpenShorts |

- **Do not** run all ten at once on this class of machine. Vane (Docker) + a 14B
  local model + InvokeAI will swap and feel broken even though nothing is broken.
- **Do** expect a quality gap: an 8B local model is not GPT-class. The router is
  what closes that gap, not the hardware.

---

## 1. Your hardware, decoded

You told me: Apple Silicon, 16–36 GB unified memory, personal use. That single
fact drives every recommendation below.

### The constraint nobody mentions first

**Docker on macOS cannot reach the Metal GPU.** A model served inside a container
runs on CPU and feels 10× slower. So:

- **Odysseus → run natively** (`./start-macos.sh`), not via Docker. Its own docs
  say the same thing. Native uses llama.cpp/Ollama on Metal.
- **InvokeAI, ACE-Step, VoiceStudio, Upscayl → native apps.** They use MPS/Metal
  directly.
- **Vane, FreeLLMAPI, OpenShorts → Docker is correct.** They orchestrate APIs;
  they don't need the GPU. (OpenShorts is CPU-bound on Mac either way.)

### Unified memory is a shared budget

There is no separate VRAM. Everything competes for the same pool:

| Your RAM | Realistic chat model | Images | Music | Verdict |
|---|---|---|---|---|
| **16 GB** | 8B (`qwen3:8b`) | SDXL, SD1.5 | ACE-Step with `--cpu_offload true` | Workable, one heavy app at a time |
| **24 GB** | 14B (`qwen3:14b`) | SDXL, FLUX schnell quantised | ACE-Step fine | Sweet spot |
| **32–36 GB** | 14B comfortable, 30B-A3B possible | FLUX dev (fp8) | ACE-Step + parallel work | Headroom for Odysseus + Vane together |

Practical budget: **~6 GB for macOS, one model loaded, one heavy app.** Raise
Coder models (`qwen2.5-coder:7b/14b`) are the exception worth keeping resident if
you use Dyad daily.

Give the Docker VM a quarter of your RAM and no more — `scripts/10-core.sh`
sizes colima automatically (6 GB on a 16 GB Mac, 10–12 GB above 24 GB). A VM
configured for 12 GB on a 16 GB machine is a self-inflicted outage.

### Disk

Model weights are the hidden cost: ~5–9 GB per chat model, 10–40 GB of image
checkpoints, ~10 GB for ACE-Step, plus Docker images. Budget **80–100 GB free**;
pre-flight refuses to be optimistic about it.

---

## 2. The subset that fits this machine

### Tier 1 — install today (high value, low friction)

| # | Tool | Replaces | Why it earns a slot | Cost saved |
|---|---|---|---|---|
| 3 | **FreeLLMAPI** `:3001` | Claude Code, paid APIs | The spine. 30+ free tiers behind one key, failover on 429, Anthropic wire format so Claude Code works unchanged. | $20–100/mo |
| 2 | **Odysseus** `:7860` | ChatGPT Plus | Native install gets Metal. Chat, deep research with sources, local memory, agents, notes/calendar. Cookbook picks models for *your* RAM. | $20/mo |
| 4 | **Vane** (ex-Perplexica) `:3000` | Perplexity Pro | MIT, bundles its own SearXNG, numbered clickable citations, PDF analysis. Cheap to run because the LLM is your router/local model. | $20/mo |
| 10 | **Upscayl** | Topaz Gigapixel | Native, Metal-accelerated, folder batch 4×/16×, keeps EXIF. Ten minutes to install, no config. | $10–21/mo |
| 1 | **VoiceStudio** `:3900` | ElevenLabs | macOS Apple Silicon build is stable on MPS. Clone from short clips, voice design, dubbing, audiobooks, local API + MCP. | $22/mo |

### Tier 2 — install when the need appears

| # | Tool | Replaces | The honest caveat |
|---|---|---|---|
| 5 | **InvokeAI** `:9090` | Midjourney | Excellent canvas/inpainting; Apache-2.0 code but FLUX-dev weights are non-commercial. Start with SDXL. **Short video clips are painful under 24 GB** — enable only on a 32 GB+ machine. |
| 6 | **ACE-Step** `:7865` | Suno | On macOS you **must** pass `--bf16 false`. 4 GB VRAM floor means it runs on Apple Silicon, but vocal takes need more prompt tuning than Suno v6. Only worth it if you actually make music. |

### Tier 3 — experiments, not replacements

| # | Tool | Replaces | What to expect |
|---|---|---|---|
| 7 | **OpenShorts** `:5175` | Opus Clip | The pipeline is genuinely good (scene detection, face-tracked 9:16, word-level captions) but on CPU it's **5–8 min per 8-min video**. Batch it overnight; don't put it in a live loop. Its GPU speed-up is NVIDIA-only. |
| 8 | **Dyad** | Lovable | Runs locally, does security scans, deploys to Vercel/Cloudflare free tiers. **But it has no generic OpenAI-compatible endpoint** — providers are Ollama, LM Studio, subscription, or cloud keys. So it cannot point at FreeLLMAPI; it uses Ollama. Quality ceiling = your coder model. |
| 9 | **OpenManus** | Manus | Real multi-step browsing + file writing, no credit resets. Also the fastest way to drain a daily free-tier quota. Use a scoped output folder and watch the router dashboard. |

### What I'd deliberately skip

- **Odysseus in Docker** on this machine. You lose the GPU for zero benefit.
- **Invoke video generation at 16 GB.** Wan/FLUX video on unified memory swaps
  to SSD and takes longer than editing the clip manually.
- **Upscayl's cloud face-repair add-on** ($25/mo). It reintroduces exactly the
  subscription you're deleting. Local models handle most faces at 4×.
- **FreeLLMAPI's paid add-on** ($19/yr). Optional early access to limited-time
  models; not needed for the $0 goal.
- **Buying a VoiceStudio business licence** ($99/mo class) — you told me personal
  use, so the default OmniVoice model's non-commercial terms are satisfied. Revisit
  only if you monetise output.

---

## 3. Architecture

```
   ┌─ native (Metal/MPS) ──────────────────────────────────────────┐
   │  Odysseus :7860   InvokeAI :9090   ACE-Step :7865             │
   │  VoiceStudio :3900   Dyad   Upscayl                           │
   │        │ all chat traffic → http://127.0.0.1:3001/v1          │
   └────────┼──────────────────────────────────────────────────────┘
            ▼
   ┌─ FreeLLMAPI :3001 ────────────────────────────────────────────┐
   │  free tiers → failover → local Ollama :11434 as last resort   │
   └────────▲──────────────────────────────────────────────────────┘
            │ http://host.docker.internal:3001/v1
   ┌─ Docker (colima VM, no Metal) ───────────────────────────────┐
   │  Vane :3000   OpenShorts :5175/:8000                          │
   └───────────────────────────────────────────────────────────────┘
```

| Port | Service | Kind |
|---|---|---|
| 3000 | Vane | Docker |
| 3001 | FreeLLMAPI | Docker — **never expose** |
| 3900 | VoiceStudio local API | native |
| 5175 / 8000 | OpenShorts UI / API | Docker |
| 7860 | Odysseus | native |
| 7865 | ACE-Step | native |
| 9090 | InvokeAI | native |
| 11434 | Ollama | native |

Container → host is `host.docker.internal`; native → host is `127.0.0.1`.
Details and a per-app compatibility matrix: **[docs/ROUTING.md](docs/ROUTING.md)**.

---

## 4. Install, step by step

Prerequisites: Xcode command line tools (`xcode-select --install`) and ~2 hours
of patience for first-time model downloads. Everything below is idempotent.

### 4.1 Pre-flight (read-only)

```bash
./scripts/00-preflight.sh
```

Prints chip, RAM, free disk, missing tooling, port conflicts, your hardware tier,
and the licence reminders that matter for personal use. Nothing is modified.

### 4.2 Core toolchain

```bash
./scripts/10-core.sh
# add --expose-ollama only if you want Vane to use a *local* model
```

Installs Homebrew packages (ffmpeg, tmux, python 3.11/3.12, uv, node, jq,
ollama, colima, docker, docker-compose), wires the compose plugin, starts a
right-sized colima VM, starts Ollama with a 16k context (OpenShorts needs more
than the 4k default), and appends shell helpers.

Then pull models matched to your RAM:

```bash
./scripts/20-models.sh
```

### 4.3 The router (do this before the apps)

```bash
./scripts/40-freellmapi.sh
```

Runs the project's official installer, waits for `:3001`, then prints the wiring
steps. In the dashboard at <http://localhost:3001>:

1. **Keys** → paste free-tier keys (Google AI Studio, Groq, Cerebras, Mistral,
   GitHub Models, Cloudflare, OpenRouter).
2. **Fallback Chain** → fast/high-quota first, big-context next, local Ollama last.
3. **Keys header** → copy the unified `freellmapi-…` key into `.env`.

```bash
# .env
FREELLMAPI_BASE_URL=http://localhost:3001/v1
FREELLMAPI_KEY=freellmapi-xxxxxxxx
FREELLMAPI_MODEL=<a model id from the dashboard>
```

### 4.4 Odysseus, natively

```bash
./scripts/50-odysseus.sh            # clones, prepares .env, starts on :7860
./scripts/50-odysseus.sh --lan      # expose to Tailscale, auth stays on
```

Manual equivalent:

```bash
git clone https://github.com/odysseus-dev/odysseus.git ~/ai-stack/odysseus
cd ~/ai-stack/odysseus && ./start-macos.sh   # 127.0.0.1:7860 (AirPlay owns 7000)
```

In Settings: local model `http://127.0.0.1:11434/v1`, and/or the router at
`http://127.0.0.1:3001/v1`. Keep `AUTH_ENABLED=true` and `LOCALHOST_BYPASS=false`
if it ever leaves loopback.

Docker alternative (CPU-only inference, port 7011):

```bash
cp .env.example .env && docker compose up -d --build
```

### 4.5 Vane

```bash
./scripts/45-vane.sh
```

Manual equivalent:

```bash
docker run -d -p 3000:3000 -v vane-data:/home/vane/data \
  --name vane --restart unless-stopped itzcrazykns1337/vane:latest
```

Then in the setup screen choose one:

- **OpenAI-compatible** → `http://host.docker.internal:3001/v1` + your unified key
  → concrete model id. Recommended: fast, no local RAM cost.
- **Ollama** → `http://host.docker.internal:11434/v1` + `qwen3:8b`, after
  `./scripts/10-core.sh --expose-ollama`.
- **Google Gemini** → paste a free AI Studio key.

If Vane says *"you haven't configured any chat model providers"*: base URL must be
reachable from inside the container, the API key field must be **non-empty even
for local models**, and the model name must match exactly what is loaded.

### 4.6 Native apps

```bash
./scripts/30-apps.sh
```

- **Upscayl** — `brew install --cask upscayl`. Batch a folder, pick 4×, done.
- **Dyad** — `brew install --cask dyad`. Settings → Ollama → `qwen2.5-coder:14b`.
- **InvokeAI** — the script resolves the latest **arm64** DMG from
  `invoke-ai/launcher`; first launch creates a venv in `~/invokeai`.
- **VoiceStudio** — official installer (`voicestudio.sh`), MPS stable.

### 4.7 Music

```bash
./scripts/65-acestep.sh              # prepares + starts on :7865
./scripts/65-acestep.sh --prepare-only
```

Manual, if you prefer to see every step:

```bash
git clone https://github.com/ace-step/ACE-Step.git ~/ai-stack/ACE-Step
cd ~/ai-stack/ACE-Step
python3.11 -m venv .venv && source .venv/bin/activate
pip install -e .
acestep --port 7865 --bf16 false     # --bf16 false is mandatory on macOS
```

Under 24 GB the script adds `--cpu_offload true`. Weights cache to
`~/.cache/ace-step/checkpoints`.

### 4.8 Clips

```bash
./scripts/70-openshorts.sh --start
```

Manual equivalent:

```bash
git clone https://github.com/mutonby/openshorts.git ~/ai-stack/openshorts
cd ~/ai-stack/openshorts
cp .env.example .env
# route moment detection away from Gemini:
#   LLM_BASE_URL=http://host.docker.internal:3001/v1
#   LLM_MODEL=<model id>
#   LLM_API_KEY=<freellmapi key>
#   MAX_CONCURRENT_JOBS=1
#   WHISPER_MODEL=small   WHISPER_DEVICE=cpu   WHISPER_COMPUTE=int8
docker compose up --build -d
```

UI on `:5175`, API docs on `:8000/docs`. With `LLM_BASE_URL` set, the Gemini key
becomes optional and only transcript text leaves the machine — the video never does.
First build takes 10–20 minutes.

### 4.9 Agent

```bash
./scripts/75-openmanus.sh            # prepare
./scripts/75-openmanus.sh --run      # start the CLI
```

It clones with `uv`, installs requirements, and patches `config/config.toml`:

```toml
[llm]
api_type = "openai"
model = "<your router model id>"
base_url = "http://localhost:3001/v1"
api_key = "<freellmapi key>"
max_tokens = 8192
temperature = 0.0
```

Point it at a scoped folder (`~/ai-stack/agent-out`), not your home directory.

### 4.10 Verify

```bash
./scripts/90-verify.sh
```

Checks every port, HTTP-responds where it can, lists containers and models, and
validates the router key against `/v1/models`.

---

## 5. Workflows this stack actually supports well

**A. Long video → published shorts ($0)**
`OpenShorts` (paste YouTube link, overnight queue, 3–15 vertical clips with
captions) → `VoiceStudio` (dub a clip into another language) → `Upscayl` (export
a still as a thumbnail) → upload manually or schedule with the free Upload-Post tier.

**B. Research → document ($0)**
`Vane` (web + academic + forum sources, numbered citations, PDF upload) →
`Odysseus` deep research (multi-step, writes a report) → Odysseus documents editor.
Router handles the model; nothing hits a paid API.

**C. Build and ship a small app ($0)**
`Dyad` + `qwen2.5-coder:14b` locally (security scan built in) → Supabase/Neon free
DB → Vercel/Cloudflare free deploy. Keep the router for the moments Dyad's local
model is too weak: ask Odysseus/Claude Code (via FreeLLMAPI) for the hard diff.

**D. Batch media ($0)**
`ACE-Step` for a track → `VoiceStudio` for narration → `InvokeAI` for the cover →
`Upscayl` for the 4× export. Run these sequentially on 16 GB.

---

## 6. Licences and guardrails

Personal use is what you told me, and that removes most of the sharp edges. Still:

| Tool | Code licence | The caveat that matters |
|---|---|---|
| FreeLLMAPI | MIT | Project scope is **personal experimentation**. Free tiers are not for client deliverables or resale. |
| Odysseus | **AGPL-3.0** (brief said MIT — the repo is AGPL) | Fine to self-host privately. If you ever expose it as a public service, AGPL obligations attach. |
| Vane | MIT | Clean. |
| InvokeAI | Apache-2.0 | Code is permissive; **FLUX-dev weights are non-commercial**. Use SDXL / FLUX schnell if that changes. |
| ACE-Step | Apache-2.0 | Code is permissive; check the checkpoint's model card before monetising output. |
| OpenShorts | MIT (core) | `cloud/` is under a separate commercial licence and isn't needed to self-host. |
| Dyad | No SPDX id in repo | Read `LICENSE` before redistribution — it is not a plain OSI header. |
| OpenManus | MIT | Agent + browser automation: sandbox it, scope its folder. |
| Upscayl | AGPL-3.0 | Cloud face-repair is a paid add-on; local models are enough at 4×. |
| VoiceStudio | AGPL-3.0 | **Default OmniVoice model is non-commercial.** Personal use = fine. Clone voices only with permission. |

Also: free-tier terms are set by Google/Groq/etc., not by these repos. Using free
tiers for commercial work can violate their ToS even when the software is MIT.

---

## 7. What this actually saves

Typical list prices, monthly (verify current pricing before quoting anyone):

| Subscription | Typical | Replacement |
|---|---|---|
| ChatGPT Plus | $20 | Odysseus + router |
| Claude Pro / API spend | $20–100 | FreeLLMAPI + Claude Code |
| Perplexity Pro | $20 | Vane |
| ElevenLabs Creator | $22 | VoiceStudio |
| Midjourney Basic | $10 | InvokeAI |
| Suno Pro | $10 | ACE-Step |
| Opus Clip Starter | $15 | OpenShorts |
| Lovable Pro | $25 | Dyad |
| Manus | $39 | OpenManus |
| Topaz Gigapixel | $21 | Upscayl |
| **Total** | **~$150–250/mo** | **$0** + electricity + your time |

The real cost is not money, it's **maintenance**: model downloads, occasional
breaking changes, and the discipline not to run five heavy apps at once. Budget a
couple of hours a month for updates.

---

## 8. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| "VoiceStudio is damaged and can't be opened" | Gatekeeper quarantine, not corruption | `xattr -dr com.apple.quarantine /Applications/VoiceStudio.app` |
| Odysseus is painfully slow | Running in Docker → CPU inference | Run `./start-macos.sh` natively |
| Odysseus won't start on 7000 | AirPlay owns that port | Native launcher uses 7860; or set `APP_PORT` |
| Vane: "no chat model providers configured" | Container can't reach host / empty key | `host.docker.internal`, non-empty key field, exact model id |
| Ollama unreachable from a container | Bound to 127.0.0.1 | `./scripts/10-core.sh --expose-ollama` (keep the firewall on) |
| InvokeAI MPS out-of-memory | Model too big for free unified memory | Smaller checkpoint, close Vane/Docker, lower resolution first |
| ACE-Step errors immediately | `bf16` unsupported on MPS | `--bf16 false` (script does this) |
| OpenShorts "slow" | CPU-only pipeline on Mac | Normal: 5–8 min per 8-min video. Queue overnight; `MAX_CONCURRENT_JOBS=1` |
| Dyad shows no models | Ollama not running / nothing pulled | `brew services start ollama`, `ollama pull qwen2.5-coder:14b` |
| Router returns 429 on everything | Every free tier exhausted | Reorder chain, add a provider, or fall back to local Ollama |
| Everything swaps, fans scream | Two heavy apps at once | One of: Vane, InvokeAI, ACE-Step, OpenShorts. Not two. |

---

## 9. Maintenance

```bash
brew upgrade                                   # monthly; watch for ollama/python bumps
docker pull itzcrazykns1337/vane:latest        # Vane updates often
cd ~/ai-stack/odysseus && git pull && ./start-macos.sh
ollama list && ollama rm <unused-model>        # reclaim 5-9 GB per model
docker system prune -af --volumes              # after OpenShorts rebuilds pile up
```

Back up: `~/ai-stack` (configs), the `vane-data` volume, `~/freellmapi` (encrypted
keys). Everything else is reproducible.

**Security checklist:** loopback only for 3001/7000-7860/11434; auth on for
Odysseus; Tailscale instead of port-forwarding; rotate any key that appears in a
screenshot or commit.

---

## 10. Upstream sources

| Project | Repository | Licence |
|---|---|---|
| VoiceStudio | `debpalash/VoiceStudio` | AGPL-3.0 |
| Odysseus | `odysseus-dev/odysseus` | AGPL-3.0 |
| FreeLLMAPI | `tashfeenahmed/freellmapi` | MIT |
| Vane (ex-Perplexica) | `ItzCrazyKns/Vane` | MIT |
| Invoke | `invoke-ai/InvokeAI` + `invoke-ai/launcher` | Apache-2.0 |
| ACE-Step | `ace-step/ACE-Step` | Apache-2.0 |
| OpenShorts | `mutonby/openshorts` | MIT (core) |
| Dyad | `dyad-sh/dyad` | see `LICENSE` |
| OpenManus | `FoundationAgents/OpenManus` | MIT |
| Upscayl | `upscayl/upscayl` | AGPL-3.0 |

### Files in this folder

```
local-ai-stack/
├── README.md              this guide
├── Makefile               make preflight | core | models | apps | router | vane | ...
├── .env.example           keys + model ids (copy to .env)
├── docs/ROUTING.md        one-endpoint wiring, compatibility matrix, chain design
└── scripts/
    ├── lib.sh             shared helpers
    ├── 00-preflight.sh    hardware + tooling report (read-only)
    ├── 10-core.sh         brew, colima/docker, Ollama, shell helpers
    ├── 20-models.sh       RAM-sized model pulls
    ├── 30-apps.sh         Upscayl, Dyad, InvokeAI, VoiceStudio
    ├── 40-freellmapi.sh   router install + wiring instructions
    ├── 45-vane.sh         Vane container + provider config
    ├── 50-odysseus.sh     native Odysseus (Metal)
    ├── 65-acestep.sh      ACE-Step (macOS-safe flags)
    ├── 70-openshorts.sh   OpenShorts build + .env overrides
    ├── 75-openmanus.sh    OpenManus + config.toml patch
    └── 90-verify.sh       health check every endpoint
```
