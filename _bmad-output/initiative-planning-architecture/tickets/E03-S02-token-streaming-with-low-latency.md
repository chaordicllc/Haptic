---
id: 12
type: story
title: Token Streaming with Low Latency
parent: epic-inference-gateway
covers: ["E03-REQ-02", "E03-REQ-09"]
okrs: ["OKR-2"]
invariants: ["INV-1"]
after: [11]
hitl: false
risk: low
---

# E03-S02: Token Streaming with Low Latency

## Description

This story implements token streaming with low latency for inference responses. When Ollama returns tokens, the system streams tokens to the client within 100ms per token for real-time response using process-based message passing.

## Acceptance Criteria

- [ ] Token streaming latency <100ms per token (OKR-2: passable)
- [ ] Real-time token streaming via WebSocket or SSE
- [ ] Process-based message passing for live streaming
- [ ] Streaming error handling with graceful degradation

## Technical Notes

- Use Elixir processes with `GenServer` or `Task` for streaming
- Message passing: `%{token: "string", timestamp: ...}`
- Buffer size: configurable (default 100 tokens)
- Latency measurement: token arrival to client delivery

## Boundaries

- Non-goal: Multiple stream formats (deferred to v2)
- Touch point: Ollama Integration (E03-S01) — token source
- Touch point: Confidence Scoring (E03-S03) — token analysis
