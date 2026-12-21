---
id: 8
type: bug
title: "System prompt not treated as system instruction by Ollama"
parent: epic-mvp-core-loop
covers: [MVP-REQ-01a]
after: [1]
refined: false
hitl: false
risk: high
---

# System prompt not treated as system instruction by Ollama

## Description

S1 injects the system prompt as raw text prepended to the user prompt via Ollama /api/generate. The model sees it as plain context, not as a system instruction — so it ignores the agent persona and tool protocol. Fix: switch to /api/chat with proper role-based messages (system, user, assistant).

## Requirements

Verify: Start Haptic in autonomous mode. The agent uses [tool: bash] and other tools without being prompted. The model responds as a coding agent, not a generic AI.

## References

- parent — _bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md
