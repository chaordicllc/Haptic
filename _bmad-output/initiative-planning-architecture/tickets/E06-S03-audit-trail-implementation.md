---
status: draft
id: 25
type: story
title: Audit Trail Implementation
parent: epic-security-module
covers: ["E06-REQ-03"]
okrs: ["OKR-3"]
invariants: ["INV-3"]
after: [24]
hitl: false
risk: high
---

# E06-S03: Audit Trail Implementation

## Description

This story implements audit trail logging for security events in Haptic v1. All sandbox boundary violations and security events are logged with full context including timestamp, agent ID, operation, and context. No sensitive data (secrets, tokens, passwords) is included in logs.

## Acceptance Criteria

- [ ] Audit trail completeness 100% (OKR-3: passable)
- [ ] Log fields: timestamp, agent_id, operation, context
- [ ] No secrets in logs verified
- [ ] Security events: sandbox violations, injection attempts
- [ ] Audit trail queryable by agent ID and timestamp

## Technical Notes

- Logger with custom formatter for structured logging
- Log format: `%{timestamp, agent_id, operation, context, event_type}`
- Event types: `:sandbox_violation`, `:injection_attempt`, `:security_event`
- Structured metadata for filtering (agent_id, operation, context)

## Boundaries

- Non-goal: Log aggregation (deferred to v2)
- Touch point: Input Sanitization (E06-S01) — sanitize before logging
- Touch point: Command Injection (E06-S02) — injection attempt logging
