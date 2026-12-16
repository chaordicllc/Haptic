---
id: 11
type: story
title: Ollama Integration and Health Check
parent: epic-inference-gateway
covers: ["E03-REQ-01", "E03-REQ-08", "E03-REQ-09"]
okrs: ["OKR-1", "OKR-4"]
invariants: ["INV-1", "INV-2"]
after: []
hitl: false
risk: low
status: done
---

# E03-S01: Ollama Integration and Health Check

## Description

This story implements Ollama integration with health validation for Haptic v1. At agent startup, the system validates Ollama availability and model presence within 2 seconds, using the configured model from config. If validation fails, the system logs the failure and attempts the fallback chain.

## Acceptance Criteria

- [ ] Ollama availability validation at startup in <1s (OKR-1: passable)
- [ ] Model presence check at startup
- [ ] Health check completes in <2s (OKR-4: passable)
- [ ] Health check endpoint returns Ollama status
- [ ] Structured error handling with `Haptic.Error` type, message, metadata

## Technical Notes

- Use `Haptic.Inference.Ollama` module for Ollama communication
- Health check endpoint: `GET /api/tags` or `/api/health`
- Model presence check: compare configured model vs available models
- Error format: `%Haptic.Error{type: :inference, message: "string", metadata: %{}}`

## Boundaries

- Non-goal: LiteLLM cloud integration (deferred to v2)
- Touch point: Configuration (E08-S01) — model configuration
- Touch point: Token Streaming (E03-S02) — inference consumption
