---
title: 'Native Ollama tool calling'
type: feature
ticket: '12'
created: '2026-12-28'
status: built
baseline_revision: 'e95d87c417cf1a27c1fdbdfee269304913c0c5a62eb1ff2570fe75bf9cc288ed'
route: oneshot
route_source: pinned
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick-review]
review_loop_iteration: 0
context:
  - lib/haptic/inference/ollama.ex
  - lib/haptic/cli/session.ex
  - lib/haptic/agent/supervisor.ex
  - test/haptic/cli/session_test.exs
  - test/integration/autonomous_loop_test.exs
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** MVP-REQ-12a-12f

**Problem:** The custom XML tag protocol (`[bash]...[/bash]`) requires models to learn ad-hoc syntax no model was trained for. Ollama's native `tools` parameter (supported since July 2024) lets models produce structured `tool_calls` via their built-in function-calling training.

**Approach:** Pass tool definitions as JSON Schema via Ollama's `tools` parameter. Parse `tool_calls` from responses instead of regex on XML tags. Return tool results via `tool` role messages instead of `user` role. Keep `[ask]`/`[done]` as lightweight agent-to-user protocol.

## Boundaries & Constraints

**Always:** INV-MVP-1 (No Sandbox Bypass)

**Never:** Change the tool execution layer (`supervisor.ex` handle_call patterns). Change `[ask]`/`[done]` parsing or behavior. Remove fallback for non-tool-capable models.

</frozen-after-approval>

## Review Triage Log

- Config file change out of scope — false. The `config/haptic.config.exs` change pre-exists baseline and is not part of this diff.
- supervisor.ex task not implemented — false. The implementation moved dispatch to session.ex `parse_native_tool_call`/`tool_args_to_tuple`, which is the correct layer (session handles protocol, supervisor handles execution).
- `process_tool_requests` discards native tool_calls — medium. Fixed: assistant message now stores tool_calls when present.
- `tool_args_to_tuple` catch-all creates atoms dynamically — medium. Fixed: fallback returns `{:error, :unknown_tool}` instead of creating dynamic atoms.
- Legacy fallback path changed from user-role to tool-role messages — false. Using `tool` role is correct per Ollama native protocol. The old `user`-role approach was the bug, not the feature.
- Non-streaming `do_chat` response shape changed — false. Adding `tool_calls` field is backward-compatible. No caller pattern-matches the old `/api/chat` raw response shape.

## Implementation Notes

**Why oneshot:** Tight, well-understood change across 3 source files + tests. Each file change is 5-15 lines. The design is settled from the story and investigation.

**Key design decisions:**
- **Dispatch layer in session.ex:** Ollama returns `tool_calls: [%{"function" => %{"name" => "bash", "arguments" => "{\"command\":\"ls\"}"}}]`. Session parses this into the same tuple format the supervisor expects (`{:bash, command}`), keeping the supervisor untouched.
- **`tool` role messages:** Tool results go back as `%{role: "tool", content: result, tool_call_id: id}` per Ollama's native protocol, not as a `user` role with "Continue with next step".
- **Stop tokens:** Remove `["\n[/bash]", "\n[/ask]", "\n[/done]", "[/tool]", "[/ask]", "[/done]"]` from chat_options — they're no longer needed and can interfere with tool call generation.
- **`[ask]`/`[done]` remain:** System prompt still includes them; `parse_ask_request`/`parse_done`/`parse_tool_requests` still handle them. Only `[bash]`/`[read]`/`[write]`/`[glob]`/`[grep]` tags are replaced by native tool_calls.
- **System prompt simplified:** Removes all [bash]/[read]/[write]/[glob]/[grep] format instructions. Keeps [ask]/[done] instructions. Describes role and goals only.

## Tasks & Acceptance

**Execution:**
- [ ] `lib/haptic/inference/ollama.ex` -- Add tool definitions to request body in `do_chat/4` and `stream_chat_to_streamer/3`. Update `chat_options/0` to remove XML-tag stop sequences.
- [ ] `lib/haptic/cli/session.ex` -- Add `process_tool_calls/1` to extract tool calls from Ollama's response format. Store assistant messages with `tool_calls` in history. Update `do_process_autonomous_response/6` to check for tool_calls in response.
- [ ] `lib/haptic/cli/session.ex` -- Update `build_tool_results_messages/3` to inject tool results as `tool` role messages with `tool_call_id`.
- [ ] `lib/haptic/cli/session.ex` -- Simplify `@default_system_prompt` to remove XML tool format instructions.
- [ ] `lib/haptic/agent/supervisor.ex` -- Add dispatch clause to `execute_tool/2` that handles `%{"name" => name, "arguments" => args}` maps from Ollama, converting to the existing tuple format.
- [ ] `test/haptic/cli/session_test.exs` -- Update `build_tool_results_messages` tests for `tool` role. Add `process_tool_calls` tests.
- [ ] `test/integration/autonomous_loop_test.exs` -- Update mock response to use native `tool_calls` format.
- [ ] Verify tests pass.

**Acceptance Criteria:**
- MVP-REQ-12a: WHEN creating a chat request, the system shall include tool definitions via the `tools` parameter.
- MVP-REQ-12b: WHEN the model returns `tool_calls`, the system shall execute the corresponding tool.
- MVP-REQ-12c: WHEN a tool completes, the system shall inject the result as a `tool`-role message.
- MVP-REQ-12d: WHEN the model returns no `tool_calls`, the system shall treat the text as a normal assistant reply.
- MVP-REQ-12e: WHEN a session starts, the system prompt shall describe the agent's role and goals, not the tool protocol.
- MVP-REQ-12f: WHEN the model emits `[ask]` or `[done]`, the system shall handle them as before.

## Verification

**Commands:**
- `mix test test/haptic/cli/session_test.exs` -- all tests pass
- `mix test test/haptic/inference/ollama_test.exs` -- all tests pass
- `mix test --only integration` -- integration tests pass
- `mix test` -- full suite green
- `mix format --check-formatted` -- no formatting issues