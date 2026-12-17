---
status: draft
id: 10
type: story
title: Babysit Timeout and Failure Handling
parent: epic-sandbox-system
covers: ["E02-REQ-05", "E02-REQ-06", "E02-REQ-07"]
okrs: ["OKR-4"]
invariants: ["INV-3"]
after: [9]
hitl: false
risk: high
---

# E02-S05: Babysit Timeout and Failure Handling

## Description

This story implements babysit timeout escalation and failure handling for sandbox operations. If no human action is taken within 24 hours in Babysit mode, the system automatically escalates for human review with warning notifications at 23h and 23.5h. Also handles sandbox creation failures with automatic rollback.

## Acceptance Criteria

- [ ] Babysit timeout: 24-hour escalation
- [ ] Warning notifications at 23h and 23.5h
- [ ] Sandbox creation failure: automatic rollback and error reporting
- [ ] Remote repository support tested with github.com and gitlab.com
- [ ] Complete audit trail of escalations

## Technical Notes

- Timer-based escalation using Erlang timers
- Warning notifications via configured channels (console, log, external)
- Rollback cleans up partial state: removes worktree, deletes branch
- Error messages include: agent ID, operation, timestamp, context

## Boundaries

- Non-goal: Configurable timeout values (deferred to v2)
- Touch point: Boundary Enforcement (E01-S05) — timeout integration
- Touch point: Git Worktree (E02-S01) — sandbox lifecycle
- Touch point: Security Module (E06) — audit logging
