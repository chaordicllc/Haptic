---
title: 'Reliable Completion Signaling'
type: feature
ticket: '13'
created: '2026-12-29'
status: built
baseline_revision: '78e2806'
route: oneshot
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: []
review_loop_iteration: 0
context:
  - lib/haptic/cli/session.ex
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** MVP-REQ-10, MVP-REQ-13a, MVP-REQ-13b, MVP-REQ-13c

**Problem:** The autonomous loop depends on the model emitting `[done]` to signal task completion, but models like Qwen3 respond with helpful text and follow-up questions instead. The harness falls back to "Task appears complete" but never formally terminates — the model should signal completion itself.

**Approach:** Add few-shot examples to `@default_system_prompt` in `session.ex` showing the model exactly when and how to emit `[done]`, including a tool-use-then-complete example and a direct-answer-then-complete example.

</frozen-after-approval>

## Implementation Notes

Oneshot route: single-file prompt engineering change to `lib/haptic/cli/session.ex` lines 13-21. The harness already handles `[done]` correctly — the model just needs clearer examples of when to emit it.

**Decisions:**
- Used arrow notation (`→`) in examples to avoid implying any specific message format (avoids confusion with legacy [bash] tags vs native tool_calls)
- Added two examples: direct answer + [done], and tool use + result + [done]
- Review found examples initially used [bash] tags which were misleading since the model uses native tool_calls, not inline markup. Fixed to show the flow without implying message format.

## Verification

**Commands:**
- `mix test test/haptic/cli/session_test.exs` — all session tests pass
- `mix test --cover` — coverage maintained

**Manual checks:**
- Review the rendered system prompt in `@default_system_prompt` for clarity and correctness of examples

## Plan Change Log

## Review Triage Log

| Finding | Verdict | Evidence |
|---------|---------|----------|
| Contradiction between "every response" and "after tools" | medium — fixed | The added "After you use a tool..." instruction was redundant and potentially conflicting. Removed it, keeping only the existing hard rule plus clean examples. |
| Examples show [bash] tags but model uses native tool_calls | high — fixed | Examples initially used `[bash]...[/bash]` markup which is the legacy format. The model uses native Ollama tool_calls, not inline tags. Rewrote examples using arrow notation (`→`) to show the flow without implying any specific message format. |
| No test coverage for prompt content | low — rejected | The system prompt is an instruction to the model, not code logic. Testing its exact text would make it brittle and prevent prompt iteration. Manual review of the rendered prompt is sufficient. |
| [done] format in examples not aligned with parse_done | false | `parse_done/1` handles unclosed `[done]` tags via its fallback regex. The examples show `[done] summary` which matches both regex paths. |
| baseline_revision drift | false | Working tree was clean at baseline. Diff generated against that exact commit. |
