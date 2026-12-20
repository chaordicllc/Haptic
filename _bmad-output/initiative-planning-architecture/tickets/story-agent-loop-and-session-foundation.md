---
status: built
id: 35
type: story
title: Agent Loop and Session Foundation
parent: epic-agent-cli-session
covers: ["REQ-01", "REQ-02", "REQ-03", "REQ-07"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-2"]
after: []
hitl: false
risk: medium
---

# S1: Agent Loop and Session Foundation

## Description

The CLI session currently sends prompts directly to Ollama, bypassing the agent supervisor. This story routes prompts through the supervisor state machine so the agent manages mode, sandbox, and state transitions during a session.

## Acceptance Criteria

- [x] REQ-01: WHEN `mix haptic.session` runs, the system shall start the supervisor and present a prompt within 2 seconds.
- [x] REQ-02: WHEN the user submits a prompt, the supervisor shall process it and return a response through its state machine.
- [x] REQ-03: WHEN the supervisor generates a response, the system shall stream tokens to the terminal as they arrive.
- [x] REQ-07: The session shall support `/mode`, `/help`, and `/exit` commands.

## Implementation Notes

- The current `Haptic.CLI.Session` struct holds `ollama_pid`, `supervisor_pid`, `model`, `history`. Start the supervisor, store its pid, and route prompts through `handle_call` handlers rather than calling `Ollama.generate` directly.
- The supervisor needs a `handle_call(:process_prompt, ...)` clause that sends the prompt to Ollama and returns the response.
- `/mode` already works via `Haptic.Agent.Supervisor.update_mode/2`.
- `/help` lists available commands.
- `/exit` exits the loop.

## Boundaries

- Non-goal: Tool execution (deferred to S2)
- Non-goal: Context management beyond raw pass-through (deferred to S3)