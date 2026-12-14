---
id: 5
type: story
title: Boundary Enforcement
parent: epic-core-agent-infrastructure
covers: ["E01-REQ-03", "E01-REQ-06", "E01-REQ-07"]
okrs: ["OKR-2"]
invariants: ["INV-1", "INV-3"]
after: [4]
hitl: false
risk: high
status: done
---

# E01-S05: Boundary Enforcement

## Description

This story implements comprehensive boundary enforcement for the Agent Supervisor. It validates sandbox boundaries on all operations, implements babysit timeout escalation (24 hours), and handles sandbox creation failures with automatic rollback.

## Acceptance Criteria

- [ ] Sandbox boundary validation on all agent operations
- [ ] Immediate halt and escalation on boundary violation
- [ ] Babysit timeout: 24-hour escalation with warnings at 23h and 23.5h
- [ ] Sandbox creation failure: automatic rollback and error reporting
- [ ] Complete audit trail of boundary violations

## Technical Notes

- Integration with Agent Supervisor state machine for halt on violation
- Babysit timeout uses Erlang timers with periodic checks
- Error messages include: violation type, path, expected boundary, timestamp
- Rollback cleans up partial state on failure

## Boundaries

- Non-goal: Configurable timeout values (deferred to v2)
- Touch point: Sandbox Management Integration (E01-S03) — boundary validation
- Touch point: Babysit Timeout (E02-S05) — timeout implementation
- Touch point: Sandbox System (E02) — sandbox lifecycle
