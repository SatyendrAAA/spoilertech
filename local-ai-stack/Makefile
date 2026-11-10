# Local AI stack — one target per layer of the stack.
# `make help` lists everything.

SHELL := /bin/bash
SCRIPTS := scripts
STACK_ROOT ?= $(HOME)/ai-stack

.PHONY: help preflight core models apps router vane odysseus chat invoke music shorts agent verify all

help:
	@echo "Local AI stack — \$0/month replacement set"
	@echo ""
	@echo "  make preflight   read-only hardware + tooling report"
	@echo "  make core        Homebrew, colima/docker, Ollama, shell helpers"
	@echo "  make models      pull chat/coder models sized to your RAM"
	@echo "  make apps        Upscayl, Dyad, InvokeAI, VoiceStudio (native apps)"
	@echo "  make router      FreeLLMAPI on :3001 (free-tier routing spine)"
	@echo "  make vane        Vane search engine on :3000 (Docker)"
	@echo "  make odysseus    Odysseus workspace, native + Metal on :7860"
	@echo "  make chat        alias for odysseus"
	@echo "  make invoke      launch the InvokeAI launcher"
	@echo "  make music       ACE-Step on :7865"
	@echo "  make shorts      OpenShorts, build + start on :5175"
	@echo "  make agent       OpenManus prepare (add RUN=1 to start)"
	@echo "  make verify      health check every endpoint"
	@echo "  make all         core + models + apps + router"
	@echo ""
	@echo "Env: STACK_ROOT=$(STACK_ROOT)  |  config: .env (copy .env.example)"

preflight:
	@$(SCRIPTS)/00-preflight.sh

core:
	@$(SCRIPTS)/10-core.sh $(CORE_FLAGS)

models:
	@$(SCRIPTS)/20-models.sh

apps:
	@$(SCRIPTS)/30-apps.sh

router:
	@$(SCRIPTS)/40-freellmapi.sh

vane:
	@$(SCRIPTS)/45-vane.sh $(VANE_FLAGS)

odysseus:
	@$(SCRIPTS)/50-odysseus.sh $(ODYSSEUS_FLAGS)

chat: odysseus

invoke:
	@open -a "Invoke Community Edition" 2>/dev/null || open https://github.com/invoke-ai/launcher/releases/latest

music:
	@$(SCRIPTS)/65-acestep.sh

shorts:
	@$(SCRIPTS)/70-openshorts.sh --start

agent:
	@$(SCRIPTS)/75-openmanus.sh $(if $(RUN),--run,)

verify:
	@$(SCRIPTS)/90-verify.sh

all: core models apps router verify
