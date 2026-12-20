---
status: built
id: 36
type: story
title: Tool Execution from CLI
parent: epic-agent-cli-session
covers: ["REQ-04"]
okrs: ["OKR-2"]
invariants: ["INV-1"]
after: [35]
hitl: false
risk: medium
---

# S2: Tool Execution from CLI

## Description

The agent can read and write files in its sandbox in response to prompts. The supervisor's existing `read_file` and `write_file` handler calls are wired into the agent loop so the model can request file operations during a session.

## Acceptance Criteria

- [x] REQ-04: WHEN the agent needs to read or write a sandbox file, the system shall execute the operation within the sandbox boundary and return the result to the agent loop.
- [x] INV-1: All tool operations from the CLI shall execute within the agent's sandbox boundary.

## Implementation Notes

- Add a `handle_call(:execute_tool, ...)` clause to the supervisor that dispatches to existing `read_file`/`write_file` handlers.
- The model requests a tool via a structured format in its response (e.g., `[tool: read path/to/file]`). The session parses this, calls the supervisor, and feeds the result back to the model for the next turn.
- Sandbox boundary enforcement is handled by the existing `PathValidator.valid_within_sandbox?/2`.

## Boundaries

- Non-goal: Full Tool System (E05) integration with registry, retry, rate limiting (deferred to E05)
- Non-goal: Tool categories beyond read/write (deferred to E05)
- Touch point: Agent Infrastructure (E01) — existing read_file/write_file handlers
- Touch point: Sandbox System (E02) — boundary enforcement