---
id: 3
type: story
title: Sandbox Management Integration
parent: epic-core-agent-infrastructure
covers: ["E01-REQ-03"]
okrs: ["OKR-2"]
invariants: ["INV-1", "INV-3"]
after: [2]
hitl: false
risk: medium
status: done
---

# E01-S03: Sandbox Management Integration

## Description

This story integrates the Agent Supervisor with the sandbox management system. It validates sandbox boundaries before agent operations and enforces isolation. When the agent detects an operation outside its sandbox boundary, the system halts and escalates to human review.

## Acceptance Criteria

- [ ] Sandbox creation via git worktree initialization
- [ ] Boundary validation on all agent operations (file reads, writes, tool execution)
- [ ] Immediate escalation on boundary violation with full context
- [ ] Sandbox rule evaluation completes in <50ms per operation (OKR-2: passable)
- [ ] Agent state exposed via memory visualization (E04-S02)

## Technical Notes

- Use git worktree for sandbox workspace isolation
- Path validation before filesystem operations
- Escalation message includes: operation type, path, expected boundary, actual path
- Integration with Agent Supervisor state machine for immediate halt on violation

## Boundaries

- Non-goal: Multi-initiative sandbox sharing (deferred to v2)
- Touch point: Git Worktree Sandbox Management (E02-S01) — sandbox creation
- Touch point: Visual State Exposure (E01-S04) — state exposure
- Touch point: Sandbox Boundary Enforcement (E06-S04) — security layer
