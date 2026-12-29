---
id: 13
type: story
title: "Reliable Completion Signaling"
parent: epic-mvp-core-loop
after: [12]
hitl: false
risk: medium
---

# S13: Reliable Completion Signaling

## Description

The autonomous loop depends on the model emitting `[done]...[/done]` to signal task completion. Currently, models like Qwen3 frequently respond to user requests with helpful text and follow-up questions ("Let me know if you'd like to explore any specific file!") instead of `[done]`. The harness falls back to treating plain text as "Task appears complete" but the loop doesn't formally terminate — the model should signal completion itself.

This story makes the model reliably emit `[done]` after satisfying the user's request. The fix is primarily prompt engineering and system prompt iteration, not harness changes.

## Requirements

- **MVP-REQ-10 — Completion Signaling:** WHEN the agent has satisfied the user's request, it shall emit a completion signal (`[done]`) with a summary.

- **MVP-REQ-13a — Few-shot examples:** WHEN the session starts, the system prompt shall include examples of tool use and completion, including when to emit `[done]`.

- **MVP-REQ-13b — No follow-up questions:** AFTER emitting the completion signal, the agent shall not ask follow-up questions or continue the conversation.

- **MVP-REQ-13c — Completion on tool result:** WHEN the agent receives a tool result that satisfies the user's request, it shall present the result and emit `[done]` without requiring an additional "continue" signal from the user.

## Boundaries

- Must not change: The `parse_done`/`parse_ask_request` regex parsing (handles unclosed tags already)
- Must not change: The autonomous loop control flow in `do_process_autonomous_response`
- Must not change: Tool definitions or the `tools` parameter
- Touch point: `@default_system_prompt` in `session.ex` — add few-shot examples
- Touch point: `Haptic.Config` — system prompt is already configurable, may want a default that ships with good examples

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| [MVP-REQ-10] | Ask "list files" in autonomous mode | Model lists files, then emits `[done] Files listed` | CLI observation |
| [MVP-REQ-13b] | Ask a single-turn question | Model responds and emits `[done]`, session returns to prompt, no follow-up | CLI observation |
| [MVP-REQ-13c] | Ask a multi-step task (e.g., "find all TODO comments") | Model chains tool calls, presents result, emits `[done]` | CLI observation |

## References

- parent — `_bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md`, section Requirements
- Anthropic guide on building effective agents — `https://www.anthropic.com/engineering/building-effective-agents`
- S12 — `story-native-ollama-tool-calling.md`
- Existing system prompt — `lib/haptic/cli/session.ex`, `@default_system_prompt`
- Configurable prompt — `lib/haptic/config.ex`, `:system_prompt` key

## Notes

- Decision: This is a prompt iteration story, not a harness story. The harness already handles `[done]` correctly (S12). The problem is the model not emitting it.
- Decision: Start with few-shot examples in the system prompt. If that's insufficient, consider `tool_choice` configuration or a separate "completion checker" call.
- Research context (from S12 testing): Qwen3:8b reliably produces native tool_calls but then continues the conversation instead of declaring completion. The Anthropic guide emphasizes that tool descriptions and prompt engineering are the highest-leverage interventions for agent reliability.