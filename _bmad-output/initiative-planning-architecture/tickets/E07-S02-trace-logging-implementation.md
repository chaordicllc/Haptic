---
status: draft
id: 28
type: story
title: Trace Logging Implementation
parent: epic-telemetry-hooks
covers: ["E07-REQ-02"]
okrs: ["OKR-2"]
invariants: ["INV-2"]
after: [27]
hitl: false
risk: low
---

# E07-S02: Trace Logging Implementation

## Description

This story implements trace logging for agent decisions in Haptic v1. All agent decisions are logged with complete decision trace including timestamp, agent ID, decision context, model response, and outcome to structured log. Trace logging latency <1ms.

## Acceptance Criteria

- [ ] Trace logging latency <1ms (OKR-2: passable)
- [ ] Decision trace fields: timestamp, agent_id, decision_context, model_response, outcome
- [ ] Structured log format with metadata
- [ ] Real-time trace viewing capability
- [ ] Trace correlation with metrics

## Technical Notes

- Logger with custom formatter for structured traces
- Trace format: `%{timestamp, agent_id, decision_id, context: %{...}, response: ..., outcome: ...}`
- Correlation ID: agent_id + decision_id for trace tracking
- Async logging to prevent blocking agent execution

## Boundaries

- Non-goal: W3C trace context (deferred to v2)
- Touch point: Metrics Collection (E07-S01) — correlated events
- Touch point: Structured Logging (E07-S03) — structured format
