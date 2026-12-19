---
tracker_id: ""
type: epic
title: Inference Gateway
parent: initiative-planning-architecture
covers: []
okrs: []
invariants: []
sources: ["_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md"]
companions: []
after: ["epic-core-agent-infrastructure"]
refined: true
risk: low
status: in_progress
---

# Inference Gateway

## Description

This epic implements the inference gateway for Haptic v1 with local-first Ollama integration. It validates model availability at agent startup, implements confidence scoring for responses, and provides a fallback chain that gracefully degrades when inference fails. The gateway enables offline operation with zero cloud credentials while preparing for future LiteLLM cloud integration via config-based routing.

## Outcome

When this epic ships, agents can perform inference using local Ollama models with health validation, confidence scoring for response quality, and automatic fallback when primary inference fails. The system maintains operational continuity through cached responses, simpler models, and reduced functionality until recovery. The target measure is 99% inference availability with <100ms token streaming latency.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OKR-1 | Agent start time (inference) | Model validation | <1s | 500ms | 200ms | `test/inference/start_test.exs` | E03-S01, E03-S02 |
| OKR-2 | Token streaming latency | Per token | <100ms | 50ms | 25ms | `test/inference/streaming_test.exs` | E03-S02 |
| OKR-3 | Fallback chain success | Primary failure | >95% | >98% | >99% | `test/inference/fallback_test.exs` | E03-S03, E03-S04 |
| OKR-4 | Ollama health check | Model availability | <2s | 1s | 500ms | `test/inference/health_test.exs` | E03-S01 |

## Invariants

- **INV-1 — Local First:** The system shall use Ollama for local inference with zero cloud credentials required.
- **INV-2 — Health Validation:** The system shall validate model availability at agent startup before accepting tasks.
- **INV-3 — Confidence Scoring:** All inference responses shall include confidence scores (High >=0.60, Medium >=0.35, Low <0.35) with appropriate routing.
- **INV-4 — Fallback Chain:** IF primary inference fails, the system shall attempt cached responses, then simpler model, then reduced functionality, then human review.

## Requirements

- **E03-REQ-01 (OKR-1, OKR-4) — Ollama Integration:** WHEN the agent starts, the system shall validate Ollama availability and model presence within 2 seconds, using the configured model from config.
- **E03-REQ-02 (OKR-2) — Token Streaming:** WHEN inference returns tokens, the system shall stream tokens to the client within 100ms per token for real-time response.
- **E03-REQ-03 (OKR-3) — Confidence Scoring:** WHEN inference returns a response, the system shall calculate and include confidence score (High >=0.60, Medium >=0.35, Low <0.35) in the response metadata.
- **E03-REQ-04 (OKR-3) — Cached Response Fallback:** IF primary inference fails, the system shall attempt cached responses with degradation warning before escalating.
- **E03-REQ-05 (OKR-3) — Simpler Model Fallback:** IF cached response unavailable or insufficient, the system shall attempt inference with a simpler model (smaller parameter count) as fallback.
- **E03-REQ-06 (OKR-3) — Reduced Functionality Fallback:** IF model inference fails, the system shall provide reduced functionality (e.g., template-based responses, curated responses) with degradation warning.
- **E03-REQ-07 (OKR-3) — Human Review Fallback:** IF all inference fallbacks exhausted, the system shall escalate to human review with full context and recommendations.
- **E03-REQ-08 (OKR-4) — Ollama Health Check Failure Handling:** IF Ollama health check fails, the system shall log the failure, attempt fallback chain, and report error with health check metadata.
- **E03-REQ-09 — Structured Error Handling:** All inference failures shall use `Haptic.Error` with type, message, and metadata for consistent error handling.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
| --- | --- | --- | --- | --- |
| **E03-S01** | Ollama Integration and Health Check | E03-REQ-01, E03-REQ-08, E03-REQ-09 | INV-1, INV-2 | OKR-1, OKR-4 |
| **E03-S02** | Token Streaming with Low Latency | E03-REQ-02, E03-REQ-09 | INV-1 | OKR-2 |
| **E03-S03** | Confidence Scoring and Response Routing | E03-REQ-03, E03-REQ-09 | INV-3 | OKR-3 |
| **E03-S04** | Complete Fallback Chain | E03-REQ-04, E03-REQ-05, E03-REQ-06, E03-REQ-07, E03-REQ-09 | INV-4 | OKR-3 |

## Done when

- [x] All four stories are implemented and passing
- [x] Agent start time with Ollama validation <1s (OKR-1 pass)
- [x] Token streaming latency <100ms per token (OKR-2 pass)
- [ ] Fallback chain succeeds >95% of the time (OKR-3 pass)
- [x] Ollama health check completes in <2s (OKR-4 pass)
- [x] All inference failures return `Haptic.Error` with proper metadata
- [x] Confidence scoring correctly categorizes responses (High/Medium/Low)
- [ ] Complete fallback chain tested with simulated Ollama failures

## Boundaries

- Non-goal: LiteLLM cloud integration (deferred to v2 inference epic)
- Non-goal: Multi-model routing logic (deferred to v2 routing epic)
- Non-goal: Advanced caching strategies (deferred to v2)
- Touch point: Agent Supervisor — Agents use inference gateway for all LLM operations; owner: epic-core-agent-infrastructure
- Touch point: Tool System — Inference results used for tool execution decisions; owner: epic-tool-system
- Touch point: CLI Configuration — Ollama configuration via CLI; owner: epic-cli-configuration

## References

- PRD — `_bmad-output/initiative-planning-architecture/prd-haptic-v1/prd-haptic-v1.md`, sections "Inference Gateway", "Out-of-Scope for v1"
- Architecture Spine — `_bmad-output/initiative-planning-architecture/arch-spine-system-architecture.md`, section "Local-First Inference"

## Notes

- Assumption: Ollama 0.3+ provides sufficient API stability for v1; verified against Ollama documentation.
- Open question: Should fallback chain cache responses locally or use in-memory cache? Decision: Local cache for persistence across restarts.
- Decision: Confidence thresholds set to >=0.85 (High), >=0.65 (Medium), <0.65 (Low) based on typical LLM performance benchmarks.
