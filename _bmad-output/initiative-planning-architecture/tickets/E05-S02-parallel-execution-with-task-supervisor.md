---
status: draft
id: 20
type: story
title: Parallel Execution with Task.Supervisor
parent: epic-tool-system
covers: ["E05-REQ-02", "E05-REQ-06"]
okrs: ["OKR-2"]
invariants: ["INV-2"]
after: [19]
hitl: false
risk: medium
---

# E05-S02: Parallel Execution with Task.Supervisor

## Description

This story implements parallel tool execution using Task.Supervisor for Haptic v1. Multiple tools can execute in parallel with configurable concurrency limits. Tools are hot-swappable via the registry without restart.

## Acceptance Criteria

- [ ] Parallel execution supports >10 concurrent tools (OKR-2: passable)
- [ ] Task.Supervisor for parallel execution with failure isolation
- [ ] Configurable concurrency limits
- [ ] Hot-swap tool registration without restart
- [ ] Partial results on mixed success/failure

## Technical Notes

- Task.Supervisor with supervision tree
- Concurrency limit: `max_concurrency` config option
- Tool invocation: `Task.Supervisor.async_nolink`
- Error handling: catch exit signals from failed tasks
- Partial results: return successful tools, log failures

## Boundaries

- Non-goal: Dynamic concurrency adjustment (deferred to v2)
- Touch point: Tool Registry (E05-S01) — tool discovery
- Touch point: Retry Logic (E05-S03) — retry for failed tools
