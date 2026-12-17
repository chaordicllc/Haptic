---
status: draft
id: 26
type: story
title: Sandbox Boundary Enforcement
parent: epic-security-module
covers: ["E06-REQ-04", "E06-REQ-05", "E06-REQ-06"]
okrs: ["OKR-4"]
invariants: ["INV-1", "INV-2", "INV-4"]
after: [25]
hitl: false
risk: high
---

# E06-S04: Sandbox Boundary Enforcement

## Description

This story implements sandbox boundary enforcement for Haptic v1. Filesystem access is limited to sandbox boundary with no escaping paths. Path validation occurs before all filesystem operations with immediate halt and escalation on boundary violations.

## Acceptance Criteria

- [ ] Sandbox boundary checks <1ms (OKR-4: passable)
- [ ] Path validation before all filesystem operations
- [ ] No escaping paths allowed (relative, absolute, symlinks)
- [ ] Immediate halt and escalation on boundary violation
- [ ] Filesystem access limited to sandbox directory

## Technical Notes

- Boundary validation: `Path.expand/2` + `Path.relative_to?/2`
- Sandbox path: configurable base directory
- Escape detection: path traversal (`../`), absolute paths, symlinks
- Escalation: log event, halt agent, notify human

## Boundaries

- Non-goal: Permission-based access control (deferred to v2)
- Touch point: Input Sanitization (E06-S01) — sanitize paths
- Touch point: Command Injection (E06-S02) — sanitize command args
