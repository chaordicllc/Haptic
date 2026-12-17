---
status: draft
id: 22
type: story
title: Rate Limiting and Configuration
parent: epic-tool-system
covers: ["E05-REQ-04"]
okrs: ["OKR-4"]
invariants: ["INV-4"]
after: [21]
hitl: false
risk: low
---

# E05-S04: Rate Limiting and Configuration

## Description

This story implements rate limiting for tool execution in Haptic v1. Rate limiting is applied per-tool with exponential backoff when limits are exceeded. Configuration via CLI with validated settings.

## Acceptance Criteria

- [ ] Rate limiting per-tool with configurable limits
- [ ] Exponential backoff enforcement (default multiplier 2.0x)
- [ ] Rate limiting accuracy <5% deviation (OKR-4: passable)
- [ ] Configuration via CLI: `haptic config rate-limit <tool> <rate>`
- [ ] Backoff multiplier configurable

## Technical Notes

- Rate limiter: token bucket or sliding window algorithm
- Per-tool limits: separate rate limiter per tool ID
- Backoff: apply when rate exceeded (in addition to retry backoff)
- CLI: validate rate values (positive integers)
- Default: unlimited (no rate limiting)

## Boundaries

- Non-goal: Global rate limiting (deferred to v2)
- Touch point: Retry Logic (E05-S03) — combined backoff logic
- Touch point: Tool Registry (E05-S01) — per-tool limits
