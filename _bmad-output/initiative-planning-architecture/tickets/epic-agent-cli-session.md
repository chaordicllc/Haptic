---
tracker_id: ""
type: epic
title: Agent CLI Session
parent: initiative-planning-architecture
covers: []
okrs: []
invariants: []
sources:
  - "_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md"
  - "_bmad-output/initiative-planning-architecture/arch-spine-system-architecture.md"
companions: []
after: ["epic-cli-configuration", "epic-inference-gateway"]
refined: true
risk: medium
---

# Agent CLI Session

## Description

When this epic ships, engineers run `mix haptic.session` and enter an interactive session where a real agent processes prompts through the supervisor state machine, executes sandboxed tools, displays its reasoning, and maintains coherent multi-turn conversations.

## Outcome

Veteran engineers can start a CLI session and delegate real work to the agent — the agent reasons about tasks, reads and writes files in its sandbox, shows its decision process via `/state`, and maintains context across turns. The current thin IO.gets loop is replaced by a structured agent interaction.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OKR-1 | Session start to first prompt | IO.gets raw | <2s | 1s | 500ms | `test/cli/session_start_test.exs` | S1 |
| OKR-2 | Tool execution from CLI | Not available | Sandbox read/write | Full file ops | Tool decision visible in state | `test/cli/tool_execution_test.exs` | S2 |
| OKR-3 | Context retention | None | 4096 chars | 8192 chars | Dynamic per model | `test/cli/context_test.exs` | S3 |

## Invariants

- **INV-1 — Sandbox Enforcement:** All tool operations from the CLI session shall execute within the agent's sandbox boundary.
- **INV-2 — State Transparency:** The session shall display the agent's current mode, sandbox path, and decision tree on `/state`.
- **INV-3 — Context Bound:** Conversation context shall not exceed 4096 characters without trimming the oldest turns.

## Requirements

- **REQ-01 (OKR-1) — Session Start:** WHEN a user runs `mix haptic.session`, the system shall present a prompt within 2 seconds.
- **REQ-02 — Agent Loop:** WHEN a user submits a prompt, the supervisor shall process it through its state machine before returning a response.
- **REQ-03 — Token Streaming:** WHEN the agent generates a response, the system shall stream tokens to the terminal as they arrive.
- **REQ-04 (OKR-2) — Tool Execution:** WHEN the agent needs to read or write a sandbox file, the system shall execute the tool within the sandbox boundary and return the result to the agent loop.
- **REQ-05 (INV-2) — State Display:** WHEN a user enters `/state`, the system shall display the agent's mode, status, sandbox path, and decision tree.
- **REQ-06 (INV-3) — Context Trimming:** WHEN conversation history exceeds 4096 characters, the system shall remove the oldest user/assistant pair before sending the next prompt.
- **REQ-07 — Session Commands:** The session shall support `/mode`, `/state`, `/clear`, `/help`, and `/exit`.
- **REQ-08 — Decision Recording:** WHEN the supervisor completes a processing step, it shall record the step in the decision tree.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
| --- | --- | --- | --- | --- |
| **S1** | Agent Loop and Session Foundation | REQ-01, REQ-02, REQ-03, REQ-07 | INV-1, INV-2 | OKR-1 |
| **S2** | Tool Execution from CLI | REQ-04 | INV-1 | OKR-2 |
| **S3** | Context Management and State Display | REQ-05, REQ-06, REQ-08 | INV-2, INV-3 | OKR-3 |

## Done when

- [ ] Session starts, accepts prompts, routes through supervisor, streams tokens (S1)
- [ ] Agent reads and writes sandbox files in response to prompts (S2)
- [ ] `/state` displays mode, sandbox path, and decision tree (S3)
- [ ] Context is trimmed at 4096 characters, `/clear` resets history (S3)
- [ ] All session commands work: `/mode`, `/state`, `/clear`, `/help`, `/exit` (S1)
- [ ] Session starts in <2s (OKR-1 pass)

## Boundaries

- Non-goal: Multi-agent sessions or parallel CLI sessions (v2)
- Non-goal: Tab completion, readline support, or rich terminal UI (v2)
- Non-goal: Web UI for sessions (deferred to v2-dashboard)
- Non-goal: Plugin system for CLI commands (v2)
- Non-goal: Persistent session history across restarts (v2)
- Touch point: CLI Configuration (E08) — mode and sandbox rules read at session start
- Touch point: Inference Gateway (E03) — token streaming and fallback chain
- Touch point: Sandbox System (E02) — sandbox enforcement for tool operations
- Touch point: Agent Infrastructure (E01) — supervisor state machine and modes
- Touch point: Memory Subsystem (E04) — decision tree recording and display

## References

- PRD — `_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md`, sections "Execution Modes", "CLI Entry Points", "Tool System", "Memory Subsystem"
- Architecture Spine — `_bmad-output/initiative-planning-architecture/arch-spine-system-architecture.md`, section "Agent Loop"

## Notes

- Assumption: Tool execution in S2 can use the existing `read_file`/`write_file` supervisor calls without a full Tool System (E05) integration.
- Decision: Three stories ordered by value: S1 makes the session useful (agent loop), S2 adds tool execution, S3 polishes with context management and state display.
- Decision: Epic separated from E08 CLI Configuration to keep configuration concerns (E08) distinct from runtime session concerns.