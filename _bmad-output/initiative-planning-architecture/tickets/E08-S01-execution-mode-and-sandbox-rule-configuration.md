---
status: draft
id: 30
type: story
title: Execution Mode and Sandbox Rule Configuration
parent: epic-cli-configuration
covers: ["E08-REQ-01", "E08-REQ-02"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1", "INV-2"]
after: []
hitl: false
risk: low
---

# E08-S01: Execution Mode and Sandbox Rule Configuration

## Description

This story implements CLI-based configuration for execution modes and sandbox rules. Users configure execution mode (Babysit, Delegate, Autonomous) and sandbox rules via CLI before agent start. Configuration is validated and applied at startup.

## Acceptance Criteria

- [ ] User onboarding time <5 minutes (OKR-1: passable)
- [ ] CLI validation latency <100ms (OKR-2: passable)
- [ ] Execution mode configuration: Babysit, Delegate, Autonomous
- [ ] Sandbox rules configuration:
  - max_commits_per_pr
  - max_changeset_size_mb
  - max_file_count
  - max_age_minutes
  - file_patterns_to_include
  - file_patterns_to_skip
  - tool_categories_requiring_pr
- [ ] Validation prevents invalid configurations

## Technical Notes

- CLI command: `haptic config execution-mode <mode>`
- CLI command: `haptic config sandbox <rule> <value>`
- Validation: type check, range check, pattern check
- Config file: `.haptic/config.exs` with Elixir config

## Boundaries

- Non-goal: GUI configuration (deferred to v2)
- Touch point: Configuration Validation (E08-S02) — validation logic
- Touch point: Tool Registration (E08-S03) — shared CLI
