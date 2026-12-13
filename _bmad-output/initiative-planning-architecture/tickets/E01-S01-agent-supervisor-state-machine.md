---
id: 1
type: story
title: Agent Supervisor State Machine
parent: epic-core-agent-infrastructure
covers: ["E01-REQ-01"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-2"]
after: []
hitl: false
risk: medium
status: done
---

# E01-S01: Agent Supervisor State Machine

## Description

This story implements the Agent Supervisor as a GenServer finite state machine (FSM) that manages the three execution modes: Babysit, Delegate, and Autonomous. The supervisor handles state transitions, runtime mode switching via configuration, and integrates with the memory subsystem for state exposure.

## Acceptance Criteria

- [ ] Agent Supervisor initialized as GenServer FSM with states for Babysit, Delegate, Autonomous
- [ ] State transitions trigger via configuration updates without restart
- [ ] Current mode exposed via memory visualization endpoint
- [ ] Agent starts within 1 second (OKR-1: passable)
- [ ] State persistence implemented for crash recovery

## Technical Notes

- Use Elixir GenServer with `:state` field tracking current execution mode
- Implement `handle_call`/`handle_cast` for mode switching
- Store mode in GenServer state for fast lookup
- Integrate with memory subsystem for state exposure (E04-S02)

## Boundaries

- Non-goal: Multi-agent coordination (deferred to v2 agents epic)
- Touch point: Execution Mode Configuration (E01-S02) — consumes mode configuration
- Touch point: Visual State Exposure (E01-S04) — provides state for visualization
