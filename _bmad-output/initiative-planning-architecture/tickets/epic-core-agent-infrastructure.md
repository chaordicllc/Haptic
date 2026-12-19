---
tracker_id: ""
type: epic
title: Core Agent Infrastructure
parent: initiative-planning-architecture
covers: []
okrs: []
invariants: []
sources: ["_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md"]
companions: []
after: []
refined: true
risk: medium
status: done
---

# Core Agent Infrastructure

## Description

This epic establishes the foundational agent infrastructure for Haptic v1. It implements the Agent Supervisor as a GenServer finite state machine (FSM) that manages configurable execution modes (Babysit, Delegate, Autonomous), integrates with sandbox management for boundary enforcement, and exposes agent state for visual monitoring. The infrastructure enables human-in-control workflows where agents operate within defined sandboxes and escalate appropriately on boundary violations.

## Outcome

When this epic ships, veteran engineers can delegate development tasks to AI agents with full situational awareness through visual state exposure, configurable execution modes that match their involvement level, and automatic escalation on sandbox boundary violations. The target measure is 100% of agents successfully executing within sandbox boundaries while maintaining human oversight.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OKR-1 | Agent start time | Current: ? | <1s | 500ms | 300ms | `test/performance/agent_start_test.exs` | E01-S01, E01-S02 |
| OKR-2 | Sandbox rule evaluation | Per-operation check | <50ms | 25ms | 10ms | `test/performance/rule_evaluation_test.exs` | E01-S03, E01-S05 |
| OKR-3 | Memory visualization update | Current: ? | <1s | 500ms | 200ms | `test/performance/visualization_test.exs` | E01-S04 |

## Invariants

- **INV-1 — Human Control:** The agent shall always respect execution mode boundaries and escalate to human review on sandbox violations.
- **INV-2 — State Transparency:** The agent shall expose its current state, goals, and decision tree for real-time visual monitoring.
- **INV-3 — Sandbox Isolation:** The agent shall never execute operations outside its assigned sandbox boundary without immediate escalation.

## Requirements

- **E01-REQ-01 (OKR-1) — Agent Supervisor FSM:** WHEN the agent starts, the system shall initialize a GenServer finite state machine with state transitions for Babysit, Delegate, and Autonomous modes, supporting runtime mode switching via configuration.
- **E01-REQ-02 — Execution Mode Behavior:** The system shall enforce mode-specific behavior: Babysit (full human approval for all tool usage and file updates), Delegate (PR-style review of changeset), Autonomous (only human review on sandbox boundary violations).
- **E01-REQ-03 (OKR-2) — Sandbox Boundary Enforcement:** WHEN the agent detects an operation outside its sandbox boundary, the system shall halt execution and escalate to human review with full context.
- **E01-REQ-04 (OKR-3) — State Exposure:** WHEN the agent state changes, the system shall expose the current state and goals via the memory visualization endpoint within 1 second for real-time monitoring.
- **E01-REQ-05 — Visual Decision Tree:** The system shall provide a decision tree visualization showing all decisions, actions, and outcomes for the agent's current session.
- **E01-REQ-06 — Babysit Timeout Escalation:** IF no human action is taken within 24 hours in Babysit mode, the system shall automatically escalate for human review.
- **E01-REQ-07 — Sandbox Creation Failure Handling:** IF sandbox creation fails, the system shall perform automatic rollback and report the error with full context.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
| --- | --- | --- | --- | --- |
| **E01-S01** | Core Agent Supervisor State Machine | E01-REQ-01 | INV-1, INV-2 | OKR-1 |
| **E01-S02** | Execution Mode Configuration | E01-REQ-02 | INV-1 | OKR-1 |
| **E01-S03** | Sandbox Management Integration | E01-REQ-03 | INV-1, INV-3 | OKR-2 |
| **E01-S04** | Visual State Exposure | E01-REQ-04, E01-REQ-05 | INV-2 | OKR-3 |
| **E01-S05** | Boundary Enforcement | E01-REQ-03, E01-REQ-06, E01-REQ-07 | INV-1, INV-3 | OKR-2 |

## Done when

- [x] All five stories are implemented and passing
- [x] Agent starts in <1s p95 (OKR-1 pass)
- [x] Sandbox rule evaluation completes in <50ms per operation (OKR-2 pass)
- [x] Memory visualization updates within 1 second of state changes (OKR-3 pass)
- [x] Visual decision tree endpoint responds with complete decision history
- [x] All execution modes (Babysit, Delegate, Autonomous) are functional and tested
- [x] Sandbox boundary violations trigger immediate escalation to human review

## Boundaries

- Non-goal: LiteLLM cloud integration (deferred to v2 inference epic)
- Non-goal: Multi-agent orchestration (deferred to v2 agents epic)
- Non-goal: External plugin system (deferred to v2 plugins epic)
- Touch point: Tool Registry — Agents delegate tool execution to the tool registry; owner: epic-tool-system
- Touch point: Memory Subsystem — Agents store and retrieve decision trees via the memory manager; owner: epic-memory-subsystem

## References

- PRD — `_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md`, sections "Execution Modes", "Sandbox System", "Inference Gateway", "Memory Subsystem", "Security Module"
- Architecture Spine — `_bmad-output/initiative-planning-architecture/arch-spine-system-architecture.md`, section "Core Agent Loop"

## Notes

- Assumption: GenServer FSM pattern is appropriate for agent state management; verified against OTP best practices.
- Open question: Should visual state exposure use Phoenix LiveView or a simpler WebSocket-based approach? Decision deferred until E01-S04 implementation.
- Decision: Sandbox boundary enforcement uses git worktree boundaries with configurable PR rules as the primary isolation mechanism.
