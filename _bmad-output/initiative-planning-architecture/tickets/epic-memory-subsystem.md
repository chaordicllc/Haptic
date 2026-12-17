---
status: draft
tracker_id: ""
type: epic
title: Memory Subsystem
parent: initiative-planning-architecture
covers: []
okrs: []
invariants: []
sources: ["_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md"]
companions: []
after: ["epic-core-agent-infrastructure"]
refined: true
risk: low
---

# Memory Subsystem

## Description

This epic implements the memory subsystem for Haptic v1. It stores and retrieves agent decision trees, exposes decision tree visualization via web panel, and implements configurable throttling for state updates. The subsystem provides transparency by allowing humans to review agent decision trees, state changes, and outcomes in a visual format.

## Outcome

When this epic ships, veteran engineers can visualize complete agent decision trees showing all decisions, actions, and outcomes in real-time via web panel. State updates are throttled to prevent overwhelming the visualization while maintaining low-latency updates. The target measure is <1 second from state change to visualization update with 100% decision tree persistence.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OKR-1 | Memory visualization update | State change to render | <1s | 500ms | 200ms | `test/performance/visualization_test.exs` | E04-S02 |
| OKR-2 | Decision tree storage | Per-session | <500ms | 250ms | 100ms | `test/memory/storage_test.exs` | E04-S01 |
| OKR-3 | Throttle update latency | Configurable mode | <200ms debounce | 100ms | 50ms | `test/memory/throttle_test.exs` | E04-S03 |
| OKR-4 | Memory reconnection | State retention | 5min retention | 10min | 15min | `test/memory/reconnection_test.exs` | E04-S04 |

## Invariants

- **INV-1 — Decision Tree Storage:** All agent decisions, actions, and outcomes shall be stored in decision tree format for complete audit trail.
- **INV-2 — Visualization Endpoint:** The system shall provide a decision tree visualization endpoint accessible via web panel.
- **INV-3 — Throttled Updates:** State visualization updates shall use configurable batching modes (debounce, skip, immediate) with default 200ms debounce.
- **INV-4 — State Persistence:** Decision tree state shall be persisted and retrievable across agent restarts with 5-minute retention window.

## Requirements

- **E04-REQ-01 (OKR-2) — Decision Tree Storage:** WHEN an agent makes a decision, the system shall store the decision (decision ID, timestamp, input, model response, chosen action, outcome) in decision tree format.
- **E04-REQ-02 (OKR-2) — Decision Tree Retrieval:** WHEN visualization requests a session's decision tree, the system shall retrieve and return complete tree structure with all decisions, actions, and outcomes.
- **E04-REQ-03 (OKR-1) — Visualization Endpoint:** The system shall provide a visualization endpoint that serves decision tree data in real-time via web panel with <1 second update latency.
- **E04-REQ-04 (OKR-3) — Throttle Debounce Mode:** WHEN throttle mode is debounce, the system shall batch updates and render at configured interval (default 200ms) to prevent visualization flooding.
- **E04-REQ-05 (OKR-3) — Throttle Skip Mode:** WHEN throttle mode is skip, the system shall skip updates during rapid state changes and render only the latest state after debounce period.
- **E04-REQ-06 (OKR-3) — Throttle Immediate Mode:** WHEN throttle mode is immediate, the system shall render state changes without batching for real-time visualization.
- **E04-REQ-07 (OKR-4) — Memory Reconnection:** WHEN an agent reconnects within 5 minutes of disconnection, the system shall retain and restore state from cache without invalidation.
- **E04-REQ-08 (OKR-4) — Cache Invalidat** IF agent disconnected for >5 minutes, the system shall invalidate cached state and require full state restoration.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
| --- | --- | --- | --- | --- |
| **E04-S01** | Decision Tree Storage and Retrieval | E04-REQ-01, E04-REQ-02 | INV-1 | OKR-2 |
| **E04-S02** | Decision Tree Visualization Endpoint | E04-REQ-03 | INV-2 | OKR-1 |
| **E04-S03** | Configurable Throttling Modes | E04-REQ-04, E04-REQ-05, E04-REQ-06 | INV-3 | OKR-3 |
| **E04-S04** | State Persistence and Reconnection | E04-REQ-07, E04-REQ-08 | INV-4 | OKR-4 |

## Done when

- [ ] All four stories are implemented and passing
- [ ] Visualization updates <1 second from state change (OKR-1 pass)
- [ ] Decision tree storage and retrieval <500ms (OKR-2 pass)
- [ ] Throttle debounce mode with 200ms default (OKR-3 pass)
- [ ] Memory reconnection retains state for 5 minutes (OKR-4 pass)
- [ ] Decision tree endpoint responds with complete session history
- [ ] All three throttle modes (debounce, skip, immediate) functional and tested
- [ ] Cache invalidation triggers correctly after 5 minutes

## Boundaries

- Non-goal: Advanced memory compression (deferred to v2)
- Non-goal: Cross-agent memory sharing (deferred to v2)
- Touch point: Agent Supervisor — Agents store decisions in memory subsystem; owner: epic-core-agent-infrastructure
- Touch point: Telemetry Hooks — Memory events logged via telemetry; owner: epic-telemetry-hooks

## References

- PRD — `_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md`, sections "Memory Subsystem", "Out-of-Scope for v1"
- Architecture Spine — `_bmad-output/initiative-planning-architecture/arch-spine-system-architecture.md`, section "Transparent Memory"

## Notes

- Assumption: Decision tree format sufficient for audit trail; verified against agent decision patterns.
- Open question: Should visualization use Phoenix LiveView or simpler WebSocket approach? Decision deferred until E04-S02 implementation.
- Decision: Default throttle debounce interval set to 200ms based on typical agent decision frequency; configurable via CLI.
