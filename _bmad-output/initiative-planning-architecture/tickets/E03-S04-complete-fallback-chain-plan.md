---
title: 'Complete Fallback Chain'
type: feature
ticket: '14'
created: '2026-12-19'
status: built
baseline_revision: '1e7fd34bcc207e4d67e8d1bc1eb90e562c6557c52125fa531f9bf8817b8d4037'
route: full
route_source: auto
risk: medium
review: ''
review_source: ''
lenses_ran: []
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E03-REQ-04, E03-REQ-05, E03-REQ-06, E03-REQ-07, E03-REQ-09, INV-4, OKR-3

**Problem:** When inference fails or returns low confidence, the system has no fallback — it simply returns an error. The Scorer already tags responses as `:fallback`, but nothing handles that signal.

**Approach:** Add a `Fallback` module that implements a 4-tier chain: (1) cached responses from a file-store ETS cache, (2) simpler model fallback using a configured secondary model, (3) template-based reduced functionality, (4) escalation to human review with full context. Wire it into the Ollama generate path so low-confidence or failed responses automatically fall through.

## Boundaries & Constraints

**Always:** INV-4 — IF primary inference fails and fallback is enabled, the system shall attempt cached responses, then simpler model, then reduced functionality, then human review.

**Never:** No adaptive model selection (deferred to v2). No external cache service (in-memory only). No LLM-based scoring or re-generation for fallback (use static templates).

**Configurable behavior:**
- All fallback behavior gated by `config :haptic, :inference, fallback_enabled: false` — defaults to **off**
- When disabled, the response is still returned with an `{:ok, response, %{warning: "low confidence", confidence: 0.4}}` — never drops or blocks the response
- Confidence score thresholds (`high_threshold`, `medium_threshold`) also configurable via the same config key, defaulting to the current values (0.60, 0.35)

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E03-REQ-04 | Cache hit | Input hash found in cache | `{:ok, cached_response, %{source: :cache, ...}}` | Log cache hit |
| E03-REQ-04 | Cache miss | Input hash not in cache | `:miss` (continue chain) | No error |
| E03-REQ-05 | Simpler model available | Fallback model configured and running | `{:ok, response, %{source: :fallback_model, ...}}` | Log fallback model use |
| E03-REQ-05 | Simpler model unavailable | Fallback model fails | `:miss` (continue chain) | Log failure |
| E03-REQ-06 | Template fallback | All model inference exhausted | `{:ok, template_response, %{source: :template, ...}}` | Log degradation |
| E03-REQ-07 | Human review escalation | All fallbacks exhausted | `{:review, escalation_payload, %{source: :escalation}}` | Log full trace |
| INV-4 | Full chain, all succeed | Normal generate path | `{:ok, response, %{source: :primary}}` | No error |
| INV-4 | Primary fails, cache succeeds | Generate fails, cache hit | `{:ok, response, %{source: :cache}}` | Log cache hit |
| OKR-3 | Fallback chain measured | 100 simulated failures | >95% produce response (not error) | N/A |

</frozen-after-approval>

## Code Map

- `lib/haptic/inference/cache.ex` — New. ETS-based response cache. `get/1`, `put/2`, `delete/1`. Keyed by SHA-256 of prompt. Entries have TTL (default 1 hour). File-persisted on writes via `:ets.tab2file`.
- `lib/haptic/inference/fallback.ex` — New. Orchestrates the 4-tier chain. `run/2` takes (prompt, primary_result) and tries cache → fallback model → template → escalation. Returns `{:ok, response, metadata}` or `{:review, payload, metadata}`.
- `lib/haptic/inference/ollama.ex` — Wire Fallback into `generate/1`: after primary generation, pass result through Fallback when it's an error or low confidence.
- `lib/haptic/inference/scorer.ex` — Add a `{source, metadata}` return parameter to route output.
- `test/haptic/inference/cache_test.exs` — New. Hit/miss/TTL/persistence tests.
- `test/haptic/inference/fallback_test.exs` — New. Each tier tested independently and as a chain.

## Tasks & Acceptance

**Execution:**
- [ ] `lib/haptic/inference/cache.ex` — Implement ETS-based cache with TTL and file persistence
- [ ] `lib/haptic/inference/fallback.ex` — Implement 4-tier fallback chain orchestrator
- [ ] `lib/haptic/inference/ollama.ex` — Wire Fallback into generate/1
- [ ] `test/haptic/inference/cache_test.exs` — Unit tests for cache
- [ ] `test/haptic/inference/fallback_test.exs` — Unit tests for fallback chain

**Acceptance Criteria:**
- E03-REQ-04: WHEN a cached response exists for the prompt, the system shall return it with `source: :cache` metadata.
- E03-REQ-05: WHEN cache misses and a fallback model is configured and available, the system shall attempt inference with the fallback model and return `source: :fallback_model`.
- E03-REQ-06: WHEN all model inference fails, the system shall return a template-based response with `source: :template`.
- E03-REQ-07: WHEN all fallbacks are exhausted, the system shall return `{:review, escalation_payload, %{source: :escalation}}`.
- INV-4: WHEN primary inference succeeds with high confidence, the system shall skip the fallback chain entirely.
- OKR-3: WHEN tested with simulated failures, the fallback chain shall produce a response >95% of the time.

## Implementation Notes

Config read via `Application.get_env(:haptic, :inference, [])`. Fallback chain gates on `fallback_enabled` — when false, returns the response with a metadata warning instead of entering the chain. On actual inference failure (connection error, model not found), the error is still returned regardless. Scorer reads `high_threshold` and `medium_threshold` from config instead of module attributes.

Cache: ETS table named `:inference_cache`. Key = `:crypto.hash(:sha256, prompt) |> Base.hex_encode32()`. Value = `%{response, timestamp, ttl}`. Write-through: on `put`, also async-write to `priv/inference_cache` via `:ets.tab2file`. Load on module init.

Fallback chain: `run(prompt, primary_result)` where primary_result is `{:ok, response, scored}` or `{:error, ...}`. Returns the first tier that succeeds. Each tier logs its action with metadata.

Template: A simple function that inspects the prompt for question words and returns a canned response: "I cannot answer this right now. This has been logged for review." with the prompt included.

Escalation payload: `%{prompt, failed_attempts: [tier_results], suggestions: ["Try rephrasing the prompt", "Check model configuration"]}`.

Wire in Ollama: In `generate/1`, after primary call, if result is `{:error, _}` or Scorer tags as `:fallback`, call `Fallback.run(prompt, result)`.

## Verification

**Commands:**
- `mix test test/haptic/inference/` — expected: all pass
- `mix test` — expected: full suite green