---
tracker_id: ""
id: 1
type: story
title: Autonomous Agent Loop
parent: epic-mvp-core-loop
covers: ["MVP-REQ-01", "MVP-REQ-02", "MVP-REQ-03"]
okrs: ["OKR-MVP-1"]
invariants: ["INV-MVP-1"]
context: []
after: []
assignee: ""
refined: true
hitl: false
risk: medium
---

# S1: Autonomous Agent Loop

## Description

The CLI session currently uses `IO.gets("> ")` — every turn requires a human to type input. This story replaces that with an autonomous loop: a system prompt tells the model it is a coding agent with available tools, the session drives turns automatically (model thinks → requests tool → receives result → thinks again → until done), and thinking streams in real time. When the model needs human input, it pauses and presents the question.

## Requirements

- **MVP-REQ-01a — System Prompt:** WHEN the session starts, the system shall inject a system prompt with the agent's role, available tools with call formats, and the autonomous execution protocol.
- **MVP-REQ-01b — Autonomous Loop:** WHEN the agent completes a turn, the system shall feed the result back and start the next turn automatically without waiting for user input.
- **MVP-REQ-01c — Completion Detection:** WHEN the agent signals task completion, the system shall stop the loop and return to the session prompt.
- **MVP-REQ-01d — System Prompt Configuration:** The system prompt shall be readable from a config file and overridable via a `--prompt` or `--system-prompt` command-line flag.
- **MVP-REQ-02 — Streaming Visibility:** WHEN the agent processes a turn, the system shall stream its reasoning, tool calls, and results to the terminal as they are generated.
- **MVP-REQ-03 — User Input Pause:** WHEN the agent emits a `[ask:user]` request, the system shall pause execution, display the question, and resume with the user's response.

## Tool Call Protocol

The model requests tools using the existing `[tool: <name>] ... [/tool]` convention:

| Tool | Call Format |
| --- | --- |
| bash | `[tool: bash] <command> [/tool]` |
| read | `[tool: read] <path> [/tool]` |
| write | `[tool: write] <path> <content> [/tool]` |
| glob | `[tool: glob] <pattern> [/tool]` |
| grep | `[tool: grep] <pattern> [/tool]` |
| ask (user) | `[ask:user] <question> [/ask]` |
| done | `[done] <summary> [/done]` |

Tool calls are parsed from the model's output stream. The session executes the tool, captures the result, and re-injects it into the next turn.

## Invariants & Boundaries

- Binding invariants: `INV-MVP-1` (No Sandbox Bypass)
- Must not change: Existing `/mode`, `/help`, `/exit` session commands
- Touch point: `Haptic.CLI.Session` — the REPL loop must support autonomous mode in addition to interactive mode
- Touch point: `Haptic.Agent.Modes` — the `:autonomous` mode must gate whether the loop is autonomous or interactive
- Touch point: `Haptic.Inference.Streamer` — existing streaming infrastructure is reused for real-time output
- Non-goal: Actual tool implementations (S2–S5). S1 defines the protocol and routes calls; S2–S5 implement each tool.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| [MVP-REQ-01a] | Start Haptic in autonomous mode | System prompt is visible in the first model call | CLI observation |
| [MVP-REQ-01b] | Give a multi-step task | Agent executes 3+ turns without human re-prompt | CLI observation |
| [MVP-REQ-01c] | Agent completes a task | Agent emits `[done]` and loop returns to prompt | CLI observation |
| [MVP-REQ-02] | Agent processes a turn | Thinking, tool call, and result appear in terminal as they happen | CLI observation |
| [MVP-REQ-03] | Agent encounters ambiguity | Agent emits `[ask:user]`, pauses, waits for input, resumes | CLI observation |
| [MVP-REQ-01d] | Start with `--prompt "You are X"` | System prompt is "You are X" in first model call | CLI observation |
| [MVP-REQ-01d] | Edit prompt in config file and restart | New prompt is used in subsequent sessions | CLI observation |

Verify: Start Haptic in autonomous mode. Give it "list all TODO comments in this project". The agent runs multiple turns autonomously (e.g., globs for source files, greps for TODO, formats output), streaming each step, and returns a result without manual re-prompt.

## References

- parent — `_bmad-output/epic-mvp-core-loop/epic-mvp-core-loop.md`, section Requirements
- MVP Scope — `_bmad-output/company/haptic-v0.1-mvp-scope.md`
- Existing CLI session — `lib/haptic/cli/session.ex`
- Existing streaming — `lib/haptic/inference/streamer.ex`
- Existing modes — `lib/haptic/agent/modes.ex`

## Notes

- Assumption: The existing `[tool: read|write <path>]` convention in `Haptic.CLI.Session.parse_tool_requests/1` is extended to support all tool types. Actual tool implementations (bash, glob, grep) come in S2–S5.
- Decision: Tool call protocol uses XML-style `[tool: <name>] ... [/tool]` tags, consistent with the existing codebase convention and compatible with Ollama models without requiring structured output support.
  - **SUPERSEDED BY S12:** Ollama supports native tool calling via the `tools` parameter since July 2024. Custom XML tags require models to learn ad-hoc syntax no model was trained for. S12 replaces this with native function-calling JSON. See epic Correction entry and `story-native-ollama-tool-calling.md`.
- Decision: The `[ask:user]` tag is the model's mechanism to request human input. The session pauses, displays the question, and waits for terminal input before resuming.
- Decision: The `[done]` tag signals task completion. The session returns to the prompt for the next task.
- Decision: The system prompt is user-configurable via config file and overridable via `--prompt` CLI flag. Config file path follows existing `Haptic.Config` conventions.
