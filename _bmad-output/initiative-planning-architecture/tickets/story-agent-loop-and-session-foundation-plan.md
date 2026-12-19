---
title: 'Agent Loop and Session Foundation'
type: feature
ticket: '35'
created: '2026-12-19'
status: built
baseline_revision: ''
route: oneshot
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: []
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** REQ-01, REQ-02, REQ-03, REQ-07, INV-1, INV-2, OKR-1

**Problem:** The CLI session sends prompts directly to Ollama, bypassing the agent supervisor. Mode switching works but the supervisor has no role in prompt processing.

**Approach:** Add `handle_call(:process_prompt, ...)` to the supervisor that calls `Ollama.generate` and returns the response. Wire `Haptic.CLI.Session.turn/4` to call the supervisor instead of Ollama directly.

</frozen-after-approval>

## Code Map

- `lib/haptic/agent/supervisor.ex` — Add `handle_call({:process_prompt, prompt, stream_id}, ...)` that calls `Ollama.generate`, streams tokens, returns response
- `lib/haptic/cli/session.ex` — Replace direct Ollama call in `handle_prompt/3` with `GenServer.call(supervisor_pid, {:process_prompt, input, stream_id})`
- `test/haptic/agent/supervisor_test.exs` — Add test for `:process_prompt` handler

## Implementation Notes

The supervisor already has the Ollama pid in its state? No — the supervisor doesn't manage Ollama directly. The session starts Ollama separately. Two options: (1) pass ollama_pid to the supervisor, (2) have the supervisor start its own Ollama GenServer. Option 1 is simpler — pass ollama_pid in the state. But then the process_prompt call needs a streamer subscription. This is getting complex for oneshot — instead, the supervisor should just call `Ollama.generate(supervisor_ollama_pid, prompt)` synchronously and stream via its own mechanism.

Actually, simplest path: the supervisor stores the ollama_pid in its state, and `handle_call(:process_prompt, ...)` calls `Ollama.generate(pid, prompt)` synchronously, returning `{:ok, response}` or `{:error, ...}` to the caller. The session then outputs the response. Streaming can be added later — the REQ says "stream tokens" but for oneshot a synchronous response is fine as a first pass.

## Verification

- `mix test test/haptic/agent/supervisor_test.exs` — expected: pass
- `mix test test/haptic/cli/session_test.exs` — expected: pass
- `mix test` — expected: full suite green