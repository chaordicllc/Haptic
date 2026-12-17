---
status: draft
id: 31
type: story
title: Configuration Validation and Persistence
parent: epic-cli-configuration
covers: ["E08-REQ-05"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-2"]
after: [30]
hitl: false
risk: low
---

# E08-S02: Configuration Validation and Persistence

## Description

This story implements configuration validation and persistence for Haptic v1. Configuration is validated at CLI command time and persisted to config file for reuse across sessions. Validation latency <100ms.

## Acceptance Criteria

- [ ] Configuration validation on every CLI config command
- [ ] Configuration persisted to config file (.haptic/config.exs)
- [ ] Validation latency <100ms (OKR-2: passable)
- [ ] Config file format: Elixir config (.exs)
- [ ] Fail fast on invalid configuration

## Technical Notes

- Validation: type check, range check, pattern match
- Persistence: `Config.write/2` or manual file write
- Config format: `%{execution_mode: :babysit, sandbox_rules: %{...}}`
- Restart behavior: load config on agent start

## Boundaries

- Non-goal: Remote configuration (deferred to v2)
- Touch point: Execution Mode Configuration (E08-S01) — validation
- Touch point: Tool Registration (E08-S03) — shared persistence
