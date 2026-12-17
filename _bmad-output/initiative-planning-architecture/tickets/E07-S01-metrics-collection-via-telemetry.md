---
status: draft
id: 27
type: story
title: Metrics Collection via Telemetry
parent: epic-telemetry-hooks
covers: ["E07-REQ-01"]
okrs: ["OKR-1"]
invariants: ["INV-1"]
after: []
hitl: false
risk: low
---

# E07-S01: Metrics Collection via Telemetry

## Description

This story implements metrics collection via telemetry hooks for Haptic v1. Latency and error rate metrics are collected for all major operations (inference, tool execution, sandbox operations) via telemetry hooks. Telemetry overhead <1% of agent operation time.

## Acceptance Criteria

- [ ] Telemetry overhead <1% (OKR-1: passable)
- [ ] Metrics collected for: inference, tool execution, sandbox operations
- [ ] Metrics: latency, error_rate
- [ ] Non-blocking telemetry (asynchronous or background)
- [ ] All major operations instrumented

## Technical Notes

- Use Elixir `:telemetry` library
- Events: `[:haptic, :inference, :start]`, `[:haptic, :inference, :stop]`, etc.
- Metrics: duration, error count, event count
- Non-blocking: async handler or separate process

## Boundaries

- Non-goal: Distributed tracing (deferred to v2)
- Touch point: Trace Logging (E07-S02) — shared metrics
- Touch point: Structured Logging (E07-S03) — correlated events
