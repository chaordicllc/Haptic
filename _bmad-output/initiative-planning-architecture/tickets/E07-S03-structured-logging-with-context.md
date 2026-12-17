---
status: draft
id: 29
type: story
title: Structured Logging with Context
parent: epic-telemetry-hooks
covers: ["E07-REQ-03", "E07-REQ-04"]
okrs: ["OKR-3"]
invariants: ["INV-3"]
after: [28]
hitl: false
risk: low
---

# E07-S03: Structured Logging with Context

## Description

This story implements structured logging with context for Haptic v1. All logger entries include structured metadata (agent ID, operation type, operation context, correlation ID) for filtering and analysis. Non-blocking logging ensures agent operation performance is not impacted.

## Acceptance Criteria

- [ ] Structured logging includes all required fields (OKR-3: passable)
- [ ] Core fields: agent_id, operation_type, operation_context, correlation_id
- [ ] Non-blocking logging verified
- [ ] Log filtering by agent_id and operation_type
- [ ] Correlation ID for trace linkage

## Technical Notes

- Logger with structured formatter (JSON or map)
- Metadata format: `%{agent_id: ..., operation: ..., context: %{...}, correlation_id: ...}`
- Non-blocking: async handler or separate process for logging
- Correlation ID: unique per agent session

## Boundaries

- Non-goal: Log aggregation (deferred to v2)
- Touch point: Trace Logging (E07-S02) — trace context
- Touch point: Metrics Collection (E07-S01) — event context
