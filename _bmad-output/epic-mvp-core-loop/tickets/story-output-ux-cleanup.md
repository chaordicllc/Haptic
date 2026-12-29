---
id: 14
type: story
title: "Output UX — clean up protocol noise, tool output, and thinking display"
parent: epic-mvp-core-loop
after: [13]
hitl: false
risk: low
---

# S14: Output UX Cleanup

## Description

The current CLI output mixes protocol markers, tool execution logs, and model responses together, making it hard to tell what the agent is doing. Three specific problems:

1. **Protocol noise visible** — `[done]` and `[ask]` tags leak into user-facing output. These are internal protocol markers between the model and harness; the user should see the summary text but not the tag syntax.

2. **Tool execution is messy** — When the model uses tools, the output shows `→ Running 1 tool(s)...`, the tool name, the raw result, and then the model's response all interleaved without clear separation.

3. **Thinking vs answering** — The model streams reasoning tokens and its final answer through the same output channel. There's no visual distinction between "the model is thinking through a problem" and "this is the answer."

## Requirements

- **MVP-REQ-14a — Strip protocol tags:** WHEN the model emits `[done]` or `[ask]`, the harness shall strip the tag syntax from user-visible output. The summary text after `[done]` may be shown as a completion message.
- **MVP-REQ-14b — Clean tool display:** WHEN the model uses a tool, the harness shall show the tool call and its result in a compact, scannable format clearly separated from model response text.
- **MVP-REQ-14c — Thinking indicator:** WHEN the model is streaming tokens before a tool call or final answer, the harness shall indicate that the model is processing (e.g., a spinner, labeled section, or visual separator).

## Boundaries

- Must not change: The autonomous loop control flow or message building logic
- Must not change: The `output_fn`/`log_fn` injection pattern — keep the IO abstraction for Burrito compatibility
- Touch point: `do_process_autonomous_response/7` — where tool results are output and `[done]`/`[ask]` are detected
- Touch point: `do_stream_collect/5` — where streamed tokens are forwarded to the user
- Touch point: `stream_and_collect/3` and `chat_and_collect/3` — where model responses are collected

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| [MVP-REQ-14a] | Model emits `[done] Fixed the bug` | User sees `Fixed the bug` or `→ Task complete: Fixed the bug`, not `[done]...[/done]` | CLI observation |
| [MVP-REQ-14a] | Model emits `[ask] Which file? [/ask]` | User sees `[Agent asks]: Which file?` or equivalent, not raw `[ask]` tag | CLI observation |
| [MVP-REQ-14b] | Model calls bash tool | Tool call and result shown cleanly, separated from model's response text | CLI observation |
| [MVP-REQ-14c] | Model streams tokens before answering | Visual indicator shows model is processing before answer appears | CLI observation |

## References

- parent — `_bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md`
- Existing output flow — `lib/haptic/cli/session.ex`, `do_process_autonomous_response/7`

## Notes

- The token streaming in `do_stream_collect/5` outputs tokens one at a time via `output_fn`, making it impossible to strip tags after the fact without buffering. The simplest approach may be to buffer the model's response and strip tags before displaying, or strip them at the point of display in `do_process_autonomous_response`.
- For thinking vs answering: the model doesn't explicitly mark reasoning tokens. A practical heuristic is that text before the first tool call is "thinking" and text after the last tool result is "answering." A simpler first pass is just to add a visual separator between tool execution and model responses.
