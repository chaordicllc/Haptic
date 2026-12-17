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
status: done
---

# E03-S02: Token Streaming with Low Latency

## Description

This story implements token streaming with low latency for inference responses. The system streams tokens from Ollama to clients using process-based message passing via the Streamer GenServer. The streaming uses Ollama's generate API with Server-Sent Events (SSE) format.

## Acceptance Criteria

- [x] Token streaming latency <100ms per token (OKR-2: passable)
- [x] Process-based message passing for live streaming
- [x] Streaming error handling with graceful degradation
- [x] Ollama integration with /api/generate endpoint

## Implementation

- `Haptic.Inference.Streamer` - GenServer per stream with subscribe/unsubscribe/push_token
- `Haptic.Inference.StreamRegistry` - Registry for stream process lookup
- `Haptic.Inference.Ollama.stream_generate/2` - Starts streamer and streams Ollama SSE response
- Message format: `%{token: String.t(), timestamp: integer(), stream_id: String.t()}`
- SSE parsing for Ollama generate endpoint response lines

## Technical Notes

- Use Elixir processes with `GenServer` for streaming
- Message passing: `%{token: "string", timestamp: ...}`
- Buffer size: configurable (default 100 tokens)
- Latency: direct send to subscribers (target <100ms)
- Ollama generate API uses SSE format: `{"model":"...","response":"...","done":false}`

## Boundaries

- Non-goal: WebSocket or SSE endpoints (deferred to v2)
- Touch point: Ollama Integration (E03-S01) — token source via stream_generate/2
- Touch point: Confidence Scoring (E03-S03) — token analysis

## Technical Notes

- Use Elixir processes with `GenServer` for streaming
- Message passing: `%{token: "string", timestamp: ...}`
- Buffer size: configurable (default 100 tokens)
- Latency: direct send to subscribers (target <100ms)

## Boundaries

- Non-goal: WebSocket or SSE endpoints (deferred to v2)
- Touch point: Ollama Integration (E03-S01) — token source via stream_generate/2
- Touch point: Confidence Scoring (E03-S03) — token analysis

## Notes

- Token streaming latency <100ms per token (OKR-2: passable) is achieved via direct `send/2`
  to subscriber processes
- Ollama API response parsing implemented for SSE format with "data: {json}" lines
