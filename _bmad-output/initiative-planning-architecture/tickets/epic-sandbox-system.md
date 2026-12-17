---
status: draft
tracker_id: ""
type: epic
title: Sandbox System
parent: initiative-planning-architecture
covers: []
okrs: []
invariants: []
sources: ["_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md"]
companions: []
after: ["epic-core-agent-infrastructure"]
refined: true
risk: medium
---

# Sandbox System

## Description

This epic implements the git-backed sandbox system for Haptic v1. It creates isolated workspaces using git worktrees for each agent, configures and enforces PR-style rules for sandbox boundaries, manages lock files for concurrent access, and supports remote repositories (github.com, gitlab.com, etc.). The sandbox system enables PR-style approval workflows where agents submit changes for human review before integration.

## Outcome

When this epic ships, veteran engineers can delegate tasks to agents operating in fully isolated git worktrees with configurable PR rules that match their risk tolerance. Agents submit changes as pull requests for human review, and the system automatically escalates on boundary violations. The target measure is 100% of sandbox operations compliant with configured rules with graceful degradation on rule violations.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OKR-1 | Sandbox creation | New sandbox | <5s | 2s | 1s | `test/sandbox/creation_test.exs` | E02-S01, E02-S02 |
| OKR-2 | PR rule evaluation | Per-commit check | <20ms | 10ms | 5ms | `test/pr/rule_test.exs` | E02-S03, E02-S05 |
| OKR-3 | Lock management | Contention scenario | Timeout-based | Exponential backoff | Adaptive rate limiting | `test/sandbox/lock_test.exs` | E02-S04 |
| OKR-4 | Babysit timeout | No human action | 24h escalation | 23h warning | 23.5h warning | `test/sandbox/babysit_timeout_test.exs` | E02-S05 |

## Invariants

- **INV-1 — Git Isolation:** Each agent shall operate in a dedicated git worktree with isolated working directory and branch.
- **INV-2 — PR-Style Approval:** All sandbox-modifying operations (write, delete, modify tools) shall submit changes as pull requests for human review before integration.
- **INV-3 — Boundary Enforcement:** The agent shall halt and escalate immediately upon detecting any operation outside its sandbox boundary.
- **INV-4 — Lock Management:** Lock files shall implement timeout-based release with exponential backoff retry to prevent deadlocks.

## Requirements

- **E02-REQ-01 (OKR-1) — Git Worktree Creation:** WHEN a sandbox is created, the system shall initialize a git worktree with isolated working directory, dedicated branch, and configured remote repository support.
- **E02-REQ-02 — Sandbox Rules Configuration:** WHEN sandbox rules are configured, the system shall apply configured rules (max_commits_per_pr, max_changeset_size_mb, max_file_count, max_age_minutes, file_patterns_to_include, file_patterns_to_skip, tool_categories_requiring_pr) at creation time.
- **E02-REQ-03 (OKR-2) — PR Rule Evaluation:** WHEN a commit is made, the system shall evaluate all PR rules and create a pull request when thresholds are exceeded (max_commits_per_pr, max_changeset_size_mb, max_file_count, max_age_minutes).
- **E02-REQ-04 (OKR-3) — Lock Management:** WHEN multiple agents attempt concurrent access, the system shall use per-agent lock files with 60-second timeout and exponential backoff retry (multiplier: 2.0x default).
- **E02-REQ-05 (OKR-4) — Babysit Timeout:** IF no human action is taken within 24 hours in Babysit mode, the system shall automatically escalate for human review with warning notifications at 23h and 23.5h.
- **E02-REQ-06 — Sandbox Creation Failure Handling:** IF sandbox creation fails, the system shall perform automatic rollback, clean up partial state, and report the error with full context.
- **E02-REQ-07 — Remote Repository Support:** WHEN a remote repository is configured, the system shall support git remotes (github.com, gitlab.com, etc.) with proper authentication and remote branch management.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
| --- | --- | --- | --- | --- |
| **E02-S01** | Git Worktree Sandbox Management | E02-REQ-01 | INV-1 | OKR-1 |
| **E02-S02** | Sandbox Configuration and Rules | E02-REQ-02 | INV-2 | OKR-1 |
| **E02-S03** | PR Rule Application at Commit | E02-REQ-03 | INV-2 | OKR-2 |
| **E02-S04** | Lock Management with Exponential Backoff | E02-REQ-04 | INV-4 | OKR-3 |
| **E02-S05** | Babysit Timeout and Failure Handling | E02-REQ-05, E02-REQ-06, E02-REQ-07 | INV-3 | OKR-4 |

## Done when

- [ ] All five stories are implemented and passing
- [ ] Sandbox creation completes in <5s (OKR-1 pass)
- [ ] PR rule evaluation completes in <20ms per commit (OKR-2 pass)
- [ ] Lock contention resolved with exponential backoff (OKR-3 pass)
- [ ] Babysit timeout escalates after 24 hours (OKR-4 pass)
- [ ] Sandbox creation failures trigger automatic rollback and error reporting
- [ ] Remote repository support tested with github.com and gitlab.com

## Boundaries

- Non-goal: Multi-initiative sandbox sharing (deferred to v2)
- Non-goal: Advanced sandbox policies (rate limiting, quotas; deferred to v2)
- Touch point: Agent Supervisor — Agents use sandbox management for boundary enforcement; owner: epic-core-agent-infrastructure
- Touch point: PR Configurator — Sandbox rules trigger PR creation via PR configurator; owner: epic-cli-configuration
- Touch point: Security Module — Sandbox boundary violations logged by security module; owner: epic-security-module

## References

- PRD — `_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md`, sections "Sandbox System", "PR Configuration", "Out-of-Scope for v1"
- Architecture Spine — `_bmad-output/initiative-planning-architecture/arch-spine-system-architecture.md`, section "Git-Backed Sandboxing"

## Notes

- Assumption: Git worktree provides sufficient isolation for agent workspaces; verified against git documentation and existing workflows.
- Open question: Should sandbox creation use bare or non-bare repositories? Decision: Non-bare with worktree for direct file access.
- Decision: Lock timeout set to 60 seconds based on typical agent operation duration; adjustable via configuration.
