---
id: 14
type: story
title: Complete Fallback Chain
parent: epic-inference-gateway
covers: ["E03-REQ-04", "E03-REQ-05", "E03-REQ-06", "E03-REQ-07", "E03-REQ-09"]
okrs: ["OKR-3"]
invariants: ["INV-4"]
after: [13]
hitl: false
risk: medium
status: pending
---

# E03-S04: Complete Fallback Chain

## Description

This story implements the complete fallback chain for inference failures. When primary inference fails, the system attempts cached responses, then simpler model, then reduced functionality, and finally escalates to human review with full context and recommendations.

## Acceptance Criteria

- [ ] Fallback chain success >95% of the time (OKR-3: passable)
- [ ] Four-tier fallback:
  1. Cached responses with degradation warning
  2. Simpler model (smaller parameter count)
  3. Reduced functionality (templates, curated responses)
  4. Human review with full context
- [ ] Each fallback level logged with metadata
- [ ] Final escalation includes recommendations for human review

## Technical Notes

- Cache format: `%{input_hash: response, timestamp, ttl}`
- Simpler model selection: configurable fallback chain
- Reduced functionality: template-based responses with placeholders
- Human review message: includes original prompt, failed responses, suggestions

## Boundaries

- Non-goal: Adaptive model selection (deferred to v2)
- Touch point: Confidence Scoring (E03-S03) — trigger fallback
- Touch point: Tool System (E05) — fallback results for tool decisions
