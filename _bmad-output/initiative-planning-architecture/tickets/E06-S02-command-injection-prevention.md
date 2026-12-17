---
status: draft
id: 24
type: story
title: Command Injection Prevention
parent: epic-security-module
covers: ["E06-REQ-02"]
okrs: ["OKR-2"]
invariants: ["INV-2"]
after: [23]
hitl: false
risk: high
---

# E06-S02: Command Injection Prevention

## Description

This story implements command injection prevention for Haptic v1. All subprocess calls use `Haptic.Security.run_cmd/2` with argument validation to prevent command injection attacks. Argument validation ensures arguments are passed as separate parameters, not concatenated into shell strings.

## Acceptance Criteria

- [ ] Command injection prevention 100% (OKR-2: passable)
- [ ] All subprocess calls use `Haptic.Security.run_cmd/2`
- [ ] Argument validation prevents shell injection
- [ ] No command injection vulnerabilities in test suite
- [ ] Subprocess calls validated in code review

## Technical Notes

- `run_cmd/2` signature: `run_cmd(command, args)` where args is list
- Never concatenate args into shell string
- Use `System.cmd/3` with list of args
- Argument validation: type check, length check, pattern check

## Boundaries

- Non-goal: Input encoding (deferred to v2)
- Touch point: Input Sanitization (E06-S01) — sanitized arguments
- Touch point: Sandbox Boundary (E06-S04) — path validation
