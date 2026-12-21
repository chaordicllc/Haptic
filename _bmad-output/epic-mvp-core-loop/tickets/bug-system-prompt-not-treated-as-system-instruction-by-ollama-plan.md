---
title: 'System prompt not treated as system instruction by Ollama'
type: bug
ticket: '8'
created: '2026-12-20'
status: built
baseline_revision: 'aa8de5b79cd3b07e71392a4e2a7ff6c72a3773c3c577a4737e4756e710227c77'
route: 'full'
route_source: 'auto'
risk: 'high'
review: ''
review_source: ''
lenses_ran: []
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** MVP-REQ-01a, INV-MVP-1, OKR-MVP-1

**Problem:** The system prompt is injected as flat text prepended to the user prompt via Ollama `/api/generate`. The model never sees it as a system instruction, so it ignores the agent persona and tool protocol. The agent responds as a generic AI.

**Approach:** Replace all `/api/generate` usage with `/api/chat` in `Haptic.Inference.Ollama`. Add proper role-based messages (system, user, assistant). Update `Haptic.CLI.Session` to build structured message lists instead of flat prompt strings, including the system prompt as a system-role message. Remove old flat-prompt code paths.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| MVP-REQ-01a | System prompt delivered as role message | Agent starts in autonomous mode | System prompt is the first `system` role message in the `/api/chat` call | Error logged if `/api/chat` fails |
| MVP-REQ-04 | Bash tool call | Agent emits bash tool | Tool executed, result streamed back | Tool result appended as `user` message to continue loop |

</frozen-after-approval>

## Code Map

- `lib/haptic/inference/ollama.ex` — Add `do_chat_generate/4` and `stream_chat_tokens/4` using `/api/chat` endpoint. Add client API `chat_generate/2` and `stream_chat/2`. Handle `/api/chat` response shapes (`message.content` instead of `response`).
- `lib/haptic/cli/session.ex` — Change `stream_and_collect` to accept a list of message maps. Change all prompt-building functions to produce structured messages. Each message is `%{role: String.t(), content: String.t()}`.

## Tasks & Acceptance

**Execution:**
- [x] `lib/haptic/inference/ollama.ex` — Replace `do_generate/4` with `do_chat/4` using `POST /api/chat`, accepting a `messages` list instead of a flat prompt. Parse response `message.content`. Remove old `do_generate` and `stream_tokens_to_streamer` that use `/api/generate`.
- [x] `lib/haptic/inference/ollama.ex` — Add `stream_chat/2` client API and `handle_cast({:stream_chat, streamer_pid, messages})` — streaming variant using `POST /api/chat` with `stream: true`. Parse NDJSON `message.content` tokens.
- [x] `lib/haptic/inference/ollama.ex` — Update `process_ndjson_body/2` to handle `message.content` (chat) tokens — remove old `response` parser.
- [x] `lib/haptic/cli/session.ex` — Change all prompt assembly to build structured message lists. `handle_autonomous_turn/5` builds `[system] ++ history ++ [user]`. Tool results re-prompt builds a `user` message. Remove `build_prompt/2` and `build_tool_results_prompt/2` — replace with `build_messages/3` and `build_tool_results_messages/3`.
- [x] `lib/haptic/cli/session.ex` — Update `stream_and_collect/3` to pass messages to the chat API. All modes use `/api/chat`.

**Acceptance Criteria:**
- MVP-REQ-01a: WHEN session starts in autonomous mode, the system prompt is delivered as a `system` role message via `/api/chat`. The model acts as a coding agent and uses `[tool: bash]` without being reminded.
- All modes (babysit, delegate, autonomous) use `/api/chat` with structured messages. Interactive modes get no system prompt entry, which is fine — models handle missing system roles gracefully.

## Implementation Notes

Oneshot: moderate complexity change. Core change is adding chat endpoint support to Ollama and message building to Session. The Ollama module gets new functions without modifying existing ones — `/api/generate` stays for non-autonomous and fallback paths.

## Plan Change Log

## Review Triage Log

## Design Notes

The chat API request body looks like:
```json
{
  "model": "mistral:7b",
  "messages": [
    {"role": "system", "content": "You are a coding agent..."},
    {"role": "user", "content": "list all TODO comments"},
    {"role": "assistant", "content": "[tool: bash] grep -r TODO [/tool]"},
    {"role": "tool", "content": "(exit 0) src/foo.ex:42"}
  ],
  "stream": false
}
```

Streaming response tokens come as `{"message": {"role": "assistant", "content": "token"}}` — different from `/api/generate`'s `{"response": "token"}`.

History is built from session.history `%{role: :user | :assistant, content: string}` list, mapped to `%{role: role_string, content: content}`. The tool results re-prompt (from `build_tool_results_prompt`) becomes a `user` message.

The session struct changes: `chat_mode` boolean flag (default: true for autonomous, false for interactive). This lets us test the chat path in autonomous mode while keeping interactive mode unchanged.

## Verification

**Commands:**
- `mix compile --warnings-as-errors` — expected: clean compilation
- `mix test` — expected: all tests pass

**Manual checks:**
- `mix haptic.session --mode autonomous` — give a bash task. Agent should use tools without being asked. Streaming output should appear normally.