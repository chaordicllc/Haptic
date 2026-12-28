---
id: 12
type: story
title: "Native Ollama tool calling"
parent: epic-mvp-core-loop
after: [1, 2, 3, 4, 5]
hitl: false
risk: medium
---

# S12: Native Ollama tool calling

## Description

S1 chose a custom XML tag protocol (`[tool: bash]...[/tool]` → `[bash]...[/bash]`) based on the assumption that small Ollama models would not support structured tool output. That assumption was wrong. Ollama's `/api/chat` has supported native function-calling tools since July 2024 via the `tools` parameter, `tool_calls` response, and `tool` role. Models like Qwen3, Llama 3.1, Mistral, and many others are fine-tuned for this JSON protocol — they produce correct tool call output natively when tools are declared. The custom XML tags required models to learn an ad-hoc syntax from the system prompt alone, which no model was trained for.

This story replaces the XML tag protocol with Ollama's native `tools` parameter. Tool definitions are declared as JSON Schema in the API request body. The model returns `tool_calls` in the response. Tool results are fed back as `tool`-role messages.

The system prompt becomes simpler — it no longer needs to teach a custom protocol. It just describes the agent's role and goals.

## Requirements

- ~~[S11] Protocol simplification and harness enforcement~~ **SUPERSEDED by S12.** Ollama's native parser handles format enforcement. Stop sequences for custom tags are no longer needed. GBNF grammars are unnecessary. Temperature/sampling can move toward model-recommended defaults.

- **MVP-REQ-12a — Native tool definitions:** WHEN creating a chat request, the harness shall pass tool definitions using Ollama's `[{type: "function", function: {name, description, parameters}}]` format via the `tools` parameter.

- **MVP-REQ-12b — Tool call response parsing:** WHEN the model responds with `tool_calls`, the harness shall parse the function name and arguments from the response and route them to the appropriate tool executor.

- **MVP-REQ-12c — Tool result injection:** WHEN a tool completes, the harness shall inject the result as a `tool`-role message with `tool_name` and `content`, NOT as a `user`-role message with "Continue with the next step." text.

- **MVP-REQ-12d — Fallback for non-tool models:** WHEN a model does not support native tool calling (no `tool_calls` in response), the harness shall fall back gracefully — the model's text response is treated as a normal assistant reply.

- **MVP-REQ-12e — Simplified system prompt:** The system prompt shall describe the agent's role and goals, not the tool protocol. Tool availability is communicated via the `tools` parameter instead.

- **MVP-REQ-12f — `[ask]` and `[done]` remain:** The `[ask]...[/ask]` and `[done]...[/done]` tags are not tool calls — they're agent-to-user communication markers. They remain in the system prompt as lightweight protocol, parsed by the harness as before.

## Boundaries

- Must not change: The tool execution layer (`Haptic.Agent.Supervisor.execute_tool/2`) — only the invocation protocol changes
- Must not change: The streaming infrastructure — native tools work with streaming (tool_calls arrive in the stream)
- Must not change: `[ask]`/`[done]` parsing and behavior
- Touch point: `Haptic.Inference.Ollama.do_chat/4` — add `tools` to the request body
- Touch point: `Haptic.Inference.Ollama.process_ndjson_body/2` — handle `tool_calls` in streamed responses
- Touch point: `Haptic.CLI.Session.build_messages/3` — simplify system prompt, remove tool format instructions
- Touch point: `Haptic.CLI.Session.build_tool_results_messages/3` — use `tool` role instead of `user` role
- Touch point: `Haptic.CLI.Session.parse_tool_requests/1` — still needed for `[ask]`/`[done]`, no longer for tool calls
- Touch point: `Haptic.CLI.Session.do_process_autonomous_response/6` — handle `tool_calls` from response instead of regex parsing

## Tool Definitions

Each Ollama-compatible tool follows this JSON Schema format:

```json
{
  "type": "function",
  "function": {
    "name": "bash",
    "description": "Execute a shell command and return stdout, stderr, and exit code",
    "parameters": {
      "type": "object",
      "properties": {
        "command": {
          "type": "string",
          "description": "The shell command to execute"
        }
      },
      "required": ["command"]
    }
  }
}
```

All five MVP tools (bash, read, write, glob, grep) get native definitions. The harness also defines tool-choice behavior: the model may call zero, one, or multiple tools per turn.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| [MVP-REQ-12a] | Start Haptic, inspect outgoing API request | Request body contains `tools` array with 5 tool definitions in JSON Schema format | Inspect HTTP log or test mock |
| [MVP-REQ-12b] | Model returns `tool_calls: [{function: {name: "bash", arguments: "{\"command\": \"ls\"}"}}]` | Harness executes `bash ls` and captures result | Integration test |
| [MVP-REQ-12c] | Tool result is returned to model | Next API request contains `{role: "tool", content: "...", tool_name: "bash"}` message | Integration test |
| [MVP-REQ-12d] | Non-tool-capable model responds with plain text | Text is treated as assistant reply, no crash | Integration test |
| [MVP-REQ-12f] | Model emits `[ask]` or `[done]` | Tags are parsed by regex as before, behavior unchanged | Integration test |
| S11 behaviors | S11's desired outcomes (one action per generation, no invalid formats) | Achieved naturally by Ollama's native tool parser rather than custom enforcement | Observation |

## References

- parent — `_bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md`, section Corrections
- Ollama API docs — `https://github.com/ollama/ollama/blob/main/docs/api.md#tool-calling`
- Qwen3 function calling docs — `https://qwen.readthedocs.io/en/latest/framework/function_call.html`
- Ollama tool model list — `https://ollama.com/search?c=tools`
- S1 Decision (SUPERSEDED) — `story-autonomous-agent-loop.md`, Notes section
- S11 (SUPERSEDED) — `story-protocol-simplification-and-harness-enforcement.md`
- Existing tool execution — `lib/haptic/agent/supervisor.ex`
- Existing Ollama integration — `lib/haptic/inference/ollama.ex`
- Existing session loop — `lib/haptic/cli/session.ex`

## Notes

- Decision: `[ask]`/`[done]` tags remain as lightweight agent-to-user protocol alongside native tool calling. These are not tool calls — they're communication markers for human-in-the-loop and task completion. They live in the system prompt and are parsed by regex as before.
- Decision: S11 is fully superseded. Its goals (simpler protocol, format enforcement, stop sequences, GBNF grammars) were attempts to fix the fundamental problem that S12 addresses directly. The Ollama native parser replaces GBNF grammars and format recovery. Stop sequences for custom tag completion are no longer needed. Temperature can move toward model defaults.
- Research context: Small models like Qwen3-8B, Llama 3.1-8B, Mistral Nemo 12B, and even tiny 1.7B models like LFM3 support native tool calling. The problem was never model capability — it was that our custom XML protocol was unrecognized by the model's training. Once tools are declared via the standard JSON Schema format, even 3B-parameter models produce correct tool calls.