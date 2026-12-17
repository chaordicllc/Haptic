---
status: draft
id: 9
type: story
title: Lock Management with Exponential Backoff
parent: epic-sandbox-system
covers: ["E02-REQ-04"]
okrs: ["OKR-3"]
invariants: ["INV-4"]
after: [8]
hitl: false
risk: medium
---

# E02-S04: Lock Management with Exponential Backoff

## Description

This story implements lock management for sandbox access control. Per-agent lock files with 60-second timeout prevent conflicts during concurrent access. Exponential backoff retry (multiplier: 2.0x default) prevents deadlock scenarios.

## Acceptance Criteria

- [ ] Per-agent lock file created on sandbox access
- [ ] Lock timeout: 60 seconds with automatic release
- [ ] Exponential backoff retry: default multiplier 2.0x
- [ ] Lock contention resolved with backoff (no deadlocks)
- [ ] Lock file includes: agent ID, timestamp, TTL

## Technical Notes

- Lock file format: `sandbox/.lock/{agent_id}.lock`
- Lock content: JSON with agent_id, created_at, ttl_seconds
- Retry logic: `max_retries * (2.0 ^ attempt)` milliseconds delay
- Cleanup on agent exit or timeout

## Boundaries

- Non-goal: Distributed lock across nodes (deferred to v2)
- Touch point: Git Worktree (E02-S01) — sandbox access
- Touch point: Babysit Timeout (E02-S05) — failure handling
