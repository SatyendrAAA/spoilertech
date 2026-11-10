# Routing every app at one `$0` endpoint

The money-saving trick is not "install ten apps". It is **one endpoint, many free
tiers, with failover** — then every app in the stack points at that endpoint
instead of at a credit card.

```
                         ┌──────────────────────────────┐
   Vane        ─────────▶│                              │──▶ Google AI Studio (free)
   OpenShorts  ─────────▶│   FreeLLMAPI  :3001/v1       │──▶ Groq / Cerebras (free)
   OpenManus   ─────────▶│   OpenAI + Anthropic wire    │──▶ Mistral / GitHub Models
   Claude Code ─────────▶│   auto-failover on 429/5xx   │──▶ OpenRouter free routes
   Odysseus    ─────────▶│                              │──▶ Cloudflare Workers AI
                         └──────────────┬───────────────┘
                                        │ all keys exhausted
                                        ▼
                         ┌──────────────────────────────┐
                         │  Ollama :11434 (local last    │
                         │  resort, always available)   │
                         └──────────────────────────────┘
```

## Client compatibility — what actually works

Checked against each project's current source/docs. Do not assume every app
accepts a custom base URL; several do not.

| App | Custom endpoint? | How to wire it | Notes |
|---|---|---|---|
| **Vane** | Yes | Provider setup → OpenAI-compatible → `http://host.docker.internal:3001/v1` | Container → host. Needs a concrete model id. |
| **OpenShorts** | Yes | `.env`: `LLM_BASE_URL`, `LLM_MODEL`, `LLM_API_KEY` | Documented self-host override; Gemini becomes optional (frame stages only). |
| **OpenManus** | Yes | `config/config.toml` → `[llm]` with `api_type = "openai"` | Scripted for you by `scripts/75-openmanus.sh`. |
| **Claude Code** | Yes | `npx freellmapi launch`, or `ANTHROPIC_BASE_URL` + `ANTHROPIC_AUTH_TOKEN` | Router speaks Anthropic `/v1/messages`; no Anthropic plan required. |
| **Odysseus** | Yes | Settings → OpenAI-compatible → `http://127.0.0.1:3001/v1` | Also accepts Ollama, vLLM, llama.cpp, OpenRouter. |
| **Dyad** | **No** | Settings → **Ollama** (local) or a cloud provider key | Current source exposes `ollama`, `lmstudio`, subscription and API-key providers — there is no generic "OpenAI-compatible base URL" field. Use Ollama for `$0`. |
| **Vane (local mode)** | Yes | Ollama → `http://host.docker.internal:11434/v1` | Requires Ollama on `0.0.0.0` (`10-core.sh --expose-ollama`). |
| **InvokeAI / ACE-Step / Upscayl / VoiceStudio** | n/a | — | Local weights, no chat model involved. |

## The two hostnames that trip everyone up

- **Inside a container**, `localhost` is the container. Your Mac is
  `host.docker.internal` (Docker Desktop and colima both provide it).
- **In a native app or CLI**, `localhost` is your Mac. Use `127.0.0.1`.

So the *same* router has two addresses:

```
native apps  →  http://127.0.0.1:3001/v1
containers   →  http://host.docker.internal:3001/v1
```

## Fallback chain design that survives a workday

Ordering is everything. A chain that starts with a 20-requests-per-day provider
burns out before lunch.

1. **Fast + high quota** first — Groq, Cerebras.
2. **Big context** next — Google AI Studio (Gemini), for long docs and research.
3. **Code-specialised** routes after that — Mistral Codestral, Qwen coder routes.
4. **Local Ollama** last, so nothing ever hard-fails.
5. Make a **second profile** for coding (`auto:coding`) with coder models first;
   leave the default profile for chat and vision.

Two more settings worth turning on in the dashboard:

- **Sticky sessions** (30 min) — keeps a conversation on one model so the tone
  and context don't reset mid-answer.
- **Context handoff on model switch** — injects a compact summary when failover
  happens. Slightly more tokens, much better continuity.

## Token-budget hygiene

Free tiers die from parallelism, not from single long chats.

- **Never run OpenManus and OpenShorts at the same time** on a 16 GB machine —
  both are token-hungry *and* memory-hungry.
- Cap agent loops. An agent that retries a failing page 40 times can drain a
  daily quota in minutes.
- Watch the dashboard's per-key counters once a week; the router learns provider
  ceilings, but new keys reset those estimates.
- Keep transcripts local: OpenShorts sends only transcript text when you use
  `LLM_BASE_URL`; the video never leaves.

## Free keys worth having (all $0, no card)

| Provider | Good at | Rough free shape |
|---|---|---|
| Google AI Studio | long context, vision, PDFs | generous daily requests |
| Groq | speed, cheap code | high RPM, daily cap |
| Cerebras | very fast large models | daily token cap |
| Mistral | code (Codestral), embeddings | monthly token grant |
| GitHub Models | GPT-class experimentation | low daily quota |
| OpenRouter | long tail of free models | per-model caps |
| Cloudflare Workers AI | Kimi/GLM class models | daily neurons |

Put them **into FreeLLMAPI**, not into each app. One place to rotate a dead key.

## Security

- `:3001` holds every provider key in an encrypted SQLite file. Bind it to
  loopback; never publish it, never port-forward it.
- If a tool ever asks you to expose a model port for "remote access", use
  Tailscale instead of opening a firewall rule.
- Rotate a key immediately if it appears in a screenshot, log, or commit.
