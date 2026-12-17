---
status: draft
tracker_id: ""
type: epic
title: CLI Configuration
parent: initiative-planning-architecture
covers: []
okrs: []
invariants: []
sources: ["_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md"]
companions: []
after: ["epic-core-agent-infrastructure"]
refined: true
risk: low
---

# CLI Configuration

## Description

This epic implements CLI configuration for Haptic v1. It configures execution modes (Babysit, Delegate, Autonomous), sets sandbox rules, and provides tool registration interface. The CLI serves as the primary configuration interface for human-in-control workflows, enabling users to set up agent behavior before execution.

## Outcome

When this epic ships, users can configure agent execution modes, sandbox rules, and tool registration via CLI before agent execution. The configuration is validated and applied before agent start, ensuring consistent behavior. The target measure is <5 minutes to get started with local Ollama models.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OKR-1 | User onboarding time | Get started | <5 minutes | 3 minutes | 2 minutes | `test/acceptance/onboarding_test.exs` | E08-S01, E08-S02 |
| OKR-2 | CLI validation latency | Per config | <100ms | 50ms | 20ms | `test/cli/validation_test.exs` | E08-S01 |
| OKR-3 | Tool registration count | Tools registered | >50 | >100 | >200 | `test/cli/tool_test.exs` | E08-S03 |

## Invariants

- **INV-1 — Execution Mode Configuration:** The system shall support configuration of all execution modes (Babysit, Delegate, Autonomous) via CLI with immediate validation.
- **INV-2 — Sandbox Rule Configuration:** The system shall support configuration of all sandbox rules (max_commits_per_pr, max_changeset_size_mb, max_file_count, etc.) via CLI with immediate validation.
- **INV-3 — Tool Registration Interface:** The system shall provide CLI interface for tool registration with validation of tool metadata and sandboxed evaluation.

## Requirements

- **E08-REQ-01 (OKR-1, OKR-2) — Execution Mode Configuration:** WHEN user configures execution mode via CLI, the system shall validate the mode (Babysit, Delegate, Autonomous) and apply it before agent start.
- **E08-REQ-02 (OKR-2) — Sandbox Rule Configuration:** WHEN user configures sandbox rules via CLI, the system shall validate all rules (max_commits_per_pr, max_changeset_size_mb, max_file_count, max_age_minutes, file_patterns_to_include, file_patterns_to_skip, tool_categories_requiring_pr) and apply before agent start.
- **E08-REQ-03 (OKR-1, OKR-3) — Tool Registration Interface:** WHEN user registers a tool via CLI, the system shall validate tool metadata, perform signature verification, and sandboxed evaluation before registration.
- **E08-REQ-04 — CLI Theme Customization:** WHEN user customizes CLI theme via CLI, the system shall apply theme settings for output formatting and coloring.
- **E08-REQ-05 — Configuration Persistence:** WHEN configuration is saved, the system shall persist settings to config file for reuse across sessions.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
| --- | --- | --- | --- | --- |
| **E08-S01** | Execution Mode and Sandbox Rule Configuration | E08-REQ-01, E08-REQ-02 | INV-1, INV-2 | OKR-1, OKR-2 |
| **E08-S02** | Configuration Validation and Persistence | E08-REQ-05 | INV-1, INV-2 | OKR-1 |
| **E08-S03** | Tool Registration Interface | E08-REQ-03, E08-REQ-04 | INV-3 | OKR-1, OKR-3 |

## Done when

- [ ] All three stories are implemented and passing
- [ ] User onboarding time <5 minutes (OKR-1 pass)
- [ ] CLI validation latency <100ms (OKR-2 pass)
- [ ] Tool registration supports >50 tools (OKR-3 pass)
- [ ] All execution modes configurable via CLI
- [ ] All sandbox rules configurable via CLI with validation
- [ ] Tool registration includes signature verification and sandboxed evaluation

## Boundaries

- Non-goal: GUI configuration interface (deferred to v2)
- Non-goal: Remote configuration management (deferred to v2)
- Touch point: All Modules — CLI configuration applied to all modules at startup; owner: shared responsibility

## References

- PRD — `_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md`, sections "CLI Entry Points", "Success Metrics", "Out-of-Scope for v1"
- Architecture Spine — `_bmad-output/initiative-planning-architecture/arch-spine-system-architecture.md`, section "CLI-First Philosophy"

## Notes

- Assumption: CLI configuration via config file is sufficient for v1; verified against user workflows.
- Open question: Should CLI use TOML, JSON, or Elixir config? Decision: Elixir config for tight integration with OTP.
- Decision: Configuration validation at startup to fail fast if invalid settings provided.
