---
id: 2
type: story
title: Execution Mode Configuration
parent: epic-core-agent-infrastructure
covers: ["E01-REQ-02"]
okrs: ["OKR-1"]
invariants: ["INV-1"]
after: [1]
hitl: false
risk: low
status: done
---

# E01-S02: Execution Mode Configuration

## Description

This story implements CLI-based configuration for execution modes (Babysit, Delegate, Autonomous). Users can set the mode before agent start via CLI, and the configuration is validated and applied at startup.

## Acceptance Criteria

- [ ] CLI command `haptic config mode <mode>` sets execution mode
- [ ] Mode validation prevents invalid mode values
- [ ] Configuration persisted to config file for reuse
- [ ] Agent enforces mode-specific behavior at runtime:
  - Babysit: Full human approval for all tool usage and file updates
  - Delegate: PR-style review of changeset
  - Autonomous: Only human review on sandbox boundary violations
- [ ] Agent start within 1 second with mode applied (OKR-1: passable)

## Technical Notes

- CLI uses `Config` module for configuration management
- Valid modes: `:babysit`, `:delegate`, `:autonomous`
- Config file format: Elixir config (.exs or .conf)
- Validation at startup to fail fast on invalid settings

## Boundaries

- Non-goal: Runtime mode switching without restart (deferred to v2)
- Touch point: Agent Supervisor State Machine (E01-S01) — reads configured mode
- Touch point: CLI Configuration (E08-S01) — shared CLI interface
