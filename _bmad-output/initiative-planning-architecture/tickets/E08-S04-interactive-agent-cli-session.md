---
status: draft
id: 33
type: story
title: Interactive Agent CLI Session
parent: epic-cli-configuration
covers: ["E08-REQ-06"]
okrs: ["OKR-4"]
invariants: ["INV-4"]
after: [30]
hitl: false
risk: low
---

# E08-S04: Interactive Agent CLI Session

## Description

This story implements an interactive CLI session where users can converse with the agent via a REPL (read-eval-print loop). The session streams tokens in real-time, maintains conversation history across turns, and accepts commands like `/mode` to switch execution mode mid-session.

## Acceptance Criteria

- [ ] REPL starts with `haptic` or `mix haptic.session` command
- [ ] User types prompts, agent streams responses token-by-token
- [ ] Conversation history maintained across turns within a session
- [ ] Session state persists between commands (mode, history, sandbox context)
- [ ] `/mode <babysit|delegate|autonomous>` command switches execution mode mid-session
- [ ] `/exit` or Ctrl+C exits cleanly
- [ ] Session starts in <2s (OKR-4: passable)

## Technical Notes

- Wrap existing `Haptic.Inference.Ollama.stream_generate/2` in an `IO.gets` loop
- Maintain conversation history as a list of `%{role: :user | :assistant, content: string}` passed as context with each prompt
- Mode switching via `Haptic.Agent.Supervisor.update_mode/2`
- Streaming output via `IO.write` for token-by-token display

## Boundaries

- Non-goal: Tab completion or readline support (deferred to v2)
- Non-goal: Multi-session management (deferred to v2)
- Touch point: Inference Gateway (E03) — streaming and fallback
- Touch point: Agent Supervisor (E01) — mode switching