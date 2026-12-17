---
status: draft
id: 21
type: story
title: Retry Logic with Exponential Backoff
parent: epic-tool-system
covers: ["E05-REQ-03", "E05-REQ-08"]
okrs: ["OKR-3"]
invariants: ["INV-3", "INV-4"]
after: [20]
hitl: false
risk: medium
---

# E05-S03: Retry Logic with Exponential Backoff

## Description

This story implements retry logic with exponential backoff for tool execution failures. Failed tools retry up to max_retries_per_tool (default 3) with exponential backoff (default multiplier 2.0x). Partial results handled when some tools in batch succeed and others fail.

## Acceptance Criteria

- [ ] Retry up to max_retries_per_tool (default 3)
- [ ] Exponential backoff: default multiplier 2.0x
- [ ] Retry success rate >95% for transient failures (OKR-3: passable)
- [ ] Partial results on mixed success/failure with proper logging
- [ ] Backoff multiplier configurable

## Technical Notes

- Retry implementation: `retry_with_backoff/3` function
- Backoff formula: `delay = base_delay * (multiplier ^ attempt)`
- Default: base_delay 100ms, multiplier 2.0x, max_retries 3
- Total wait: 100ms + 200ms + 400ms = 700ms for 3 retries
- Partial results: `%{success: [...], failures: [...]}`

## Boundaries

- Non-goal: Adaptive backoff based on failure type (deferred to v2)
- Touch point: Parallel Execution (E05-S02) — retry for parallel tools
- Touch point: Rate Limiting (E05-S04) — combined backoff
