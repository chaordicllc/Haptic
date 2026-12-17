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

This story implements Ollama integration with health validation for Haptic v1. At agent startup, the system validates Ollama availability and model presence within 2 seconds, using the configured model from config. If validation fails, the system logs the failure and continues with fallback chain. The implementation includes the basic Ollama API client with health check, model validation, and generate endpoints.

## Acceptance Criteria

- [x] Ollama availability validation at startup in <1s (OKR-1: passable)
- [x] Model presence check at startup
- [x] Health check completes in <2s (OKR-4: passable)
- [x] Health check endpoint returns Ollama status
- [x] Structured error handling with `Haptic.Error` type, message, metadata

## Implementation

- `Haptic.Inference.Ollama` module with `health_check/1`, `validate_model/1`, `get_model/1`, `generate/2`
- `Haptic.Agent.Supervisor` calls `validate_ollama_at_startup()` on init
- Graceful fallback: supervisor continues even if Ollama unavailable
- Logging: warnings when Ollama not available, errors on validation failures
- Ollama API integration using Hackney HTTP client

## Technical Notes

- Use `Haptic.Inference.Ollama` module for Ollama communication
- Health check endpoint: `GET /api/tags`
- Generate endpoint: `POST /api/generate` with streaming support
- Model presence check: compare configured model vs available models
- Error format: `%Haptic.Error{type: :inference, message: "string", metadata: %{}}`
- Startup validation uses try/catch for graceful handling when Ollama not running

## Boundaries

- Non-goal: LiteLLM cloud integration (deferred to v2)
- Touch point: Configuration (E08-S01) — model configuration
- Touch point: Token Streaming (E03-S02) — inference consumption
