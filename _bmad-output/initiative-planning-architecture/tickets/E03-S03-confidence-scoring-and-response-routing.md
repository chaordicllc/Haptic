---
id: 13
type: story
title: Confidence Scoring and Response Routing
parent: epic-inference-gateway
covers: ["E03-REQ-03", "E03-REQ-09"]
okrs: ["OKR-3"]
invariants: ["INV-3"]
after: [12]
hitl: false
risk: low
status: pending
---

# E03-S03: Confidence Scoring and Response Routing

## Description

This story implements confidence scoring for inference responses. All inference responses include confidence scores with appropriate routing: High (>=0.85), Medium (>=0.65), Low (<0.65). The system routes responses based on confidence level.

## Acceptance Criteria

- [ ] Confidence score calculated for each response
- [ ] Response categorization:
  - High: >=0.85 (direct response)
  - Medium: >=0.65 (review recommended)
  - Low: <0.65 (fallback chain)
- [ ] Fallback chain success >95% of the time (OKR-3: passable)
- [ ] Structured error handling with `Haptic.Error`

## Technical Notes

- Confidence calculation: based on model logits or response quality indicators
- Response metadata: `%{confidence: 0.87, category: :high}`
- Routing logic: case statement on category
- High confidence: proceed without human review
- Low confidence: trigger fallback chain

## Boundaries

- Non-goal: Advanced scoring algorithms (deferred to v2)
- Touch point: Token Streaming (E03-S02) — streaming integration
- Touch point: Complete Fallback (E03-S04) — low confidence routing
