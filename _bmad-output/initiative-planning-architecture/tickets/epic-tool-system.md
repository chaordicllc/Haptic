---
status: draft
tracker_id: ""
type: epic
title: Tool System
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

# Tool System

## Description

This epic implements the tool system for Haptic v1. It provides a registry pattern for dynamic tool discovery and invocation, executes tools in parallel via Task.Supervisor, implements retry logic with exponential backoff, and categorizes tools by side effects. The system enables agents to perform operations while maintaining safety through categorization, retry limits, and rate limiting.

## Outcome

When this epic ships, agents can execute tools in parallel with configurable retry logic and rate limiting, while maintaining clear categorization of side effects (read, write, delete, modify). Tools are hot-swappable via the registry, and failed tools gracefully retry or escalate based on configuration. The target measure is 100% of tool executions respecting category constraints with <50ms average execution latency.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OKR-1 | Tool execution latency | Per tool | <50ms | 25ms | 10ms | `test/tool/latency_test.exs` | E05-S01, E05-S02 |
| OKR-2 | Parallel execution capacity | Concurrent tools | >10 | >20 | >50 | `test/tool/parallel_test.exs` | E05-S02 |
| OKR-3 | Retry success rate | Transient failures | >95% | >98% | >99% | `test/tool/retry_test.exs` | E05-S03 |
| OKR-4 | Rate limiting accuracy | Constrained load | <5% deviation | <2% | <1% | `test/tool/rate_test.exs` | E05-S04 |

## Invariants

- **INV-1 — Registry Pattern:** All tools shall be registered in ToolRegistry with discoverable metadata (name, category, description, arguments).
- **INV-2 — Parallel Execution:** Tool execution shall use Task.Supervisor for parallel execution with configurable concurrency limits.
- **INV-3 — Category-Based Grouping:** Tools shall be grouped by side effects (read, write, delete, modify) for safety and PR triggering.
- **INV-4 — Retry with Backoff:** Failed tools shall retry with exponential backoff (default multiplier: 2.0x) up to configured max retries (default: 3).

## Requirements

- **E05-REQ-01 (OKR-1) — Tool Registry Pattern:** WHEN a tool is invoked, the system shall look up the tool in ToolRegistry and execute with registered metadata (name, category, description, arguments).
- **E05-REQ-02 (OKR-2) — Parallel Execution:** WHEN multiple tools are invoked, the system shall execute them in parallel via Task.Supervisor with configurable concurrency limits.
- **E05-REQ-03 (OKR-3) — Retry Logic:** WHEN a tool fails, the system shall retry up to max_retries_per_tool (default 3) with exponential backoff (default multiplier 2.0x).
- **E05-REQ-04 (OKR-4) — Rate Limiting:** WHEN tool execution exceeds configured rate, the system shall apply exponential backoff (default multiplier 2.0x) to enforce rate limits.
- **E05-REQ-05 — Tool Categorization:** WHEN a tool is registered, the system shall categorize it by side effects (read, write, delete, modify) for safety classification.
- **E05-REQ-06 — Hot-Swap Registration:** WHEN tool registry is updated, the system shall apply changes without restart (hot-swappable).
- **E05-REQ-07 — Tool Discovery Security Evaluation:** WHEN a tool is discovered, the system shall verify signature and sandbox before registering to prevent malicious tools.
- **E05-REQ-08 — Partial Retry Failure Handling:** WHEN some tools in batch succeed and others fail, the system shall return partial results with failures logged and escalated appropriately.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
| --- | --- | --- | --- | --- |
| **E05-S01** | Tool Registry and Discovery | E05-REQ-01, E05-REQ-05, E05-REQ-07 | INV-1 | OKR-1 |
| **E05-S02** | Parallel Execution with Task.Supervisor | E05-REQ-02, E05-REQ-06 | INV-2 | OKR-2 |
| **E05-S03** | Retry Logic with Exponential Backoff | E05-REQ-03, E05-REQ-08 | INV-3, INV-4 | OKR-3 |
| **E05-S04** | Rate Limiting and Configuration | E05-REQ-04 | INV-4 | OKR-4 |

## Done when

- [ ] All four stories are implemented and passing
- [ ] Tool execution latency <50ms (OKR-1 pass)
- [ ] Parallel execution supports >10 concurrent tools (OKR-2 pass)
- [ ] Retry success rate >95% for transient failures (OKR-3 pass)
- [ ] Rate limiting maintains <5% deviation (OKR-4 pass)
- [ ] Tool registry supports hot-swap updates without restart
- [ ] All tools correctly categorized by side effects
- [ ] Partial retry failures handled gracefully with proper logging

## Boundaries

- Non-goal: External plugin tool discovery (deferred to v2 plugins epic)
- Non-goal: Tool result caching (deferred to v2)
- Touch point: Agent Supervisor — Agents invoke tools via tool system; owner: epic-core-agent-infrastructure
- Touch point: Sandbox System — Tool categorization triggers PR creation via sandbox rules; owner: epic-sandbox-system

## References

- PRD — `_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md`, sections "Tool System", "Out-of-Scope for v1"
- Architecture Spine — `_bmad-output/initiative-planning-architecture/arch-spine-system-architecture.md`, section "Tool Execution"

## Notes

- Assumption: Task.Supervisor provides sufficient isolation for tool execution; verified against OTP best practices.
- Open question: Should rate limiting be per-tool or global? Decision: Per-tool for granular control per PRD requirements.
- Decision: Default max_retries_per_tool set to 3 with 2.0x backoff multiplier based on typical transient failure patterns.
