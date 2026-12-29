---
tracker_id: ""
type: epic
title: MVP Core Loop
parent: ""
covers: []
okrs: ["OKR-MVP-1"]
invariants: ["INV-MVP-1"]
sources:
  - "_bmad-output/company/haptic-v0.1-mvp-scope.md"
companions: []
after: []
refined: true
risk: medium
---

# MVP Core Loop

## Description

When this epic ships, Michael can open Haptic, give it a software task on a real codebase, watch it think and work autonomously through bash, and get a useful result — without intervening at every turn. The agent runs autonomously, uses dedicated tools (Bash, Read, Write, Glob, Grep), streams its thinking in real time, and iterates on its own output.

## Outcome

The founder switches from opencode to Haptic for his own side projects. Haptic does the basics any agentic coding harness does — autonomous multi-turn execution, tool use, streaming visibility, and code writing without manual intervention.

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OKR-MVP-1 | Dogfood readiness | Cannot use tools or execute autonomously | Completes a real software task end-to-end | Daily use for side projects | Preferred over opencode | Founder observation | S1–S6 |

## Invariants

- **INV-MVP-1 — No Sandbox Bypass:** Tool operations shall operate on the working directory without sandbox isolation (sandboxing deferred to post-MVP).

## Requirements

- **MVP-REQ-01 — Autonomous Turn Execution:** WHEN the agent receives a task, it shall execute turns autonomously until the task is complete or user input is required.
- **MVP-REQ-02 — Streaming Visibility:** WHEN the agent processes a turn, the system shall stream its reasoning and actions to the user in real time.
- **MVP-REQ-03 — User Input Pause:** WHEN the agent needs user input, the system shall pause and present the question to the user.
- **MVP-REQ-04 — Bash Execution:** WHEN the agent requests a bash command, the system shall execute it and return stdout and stderr.
- **MVP-REQ-05 — File Read:** WHEN the agent requests file contents, the system shall read the file and return its content.
- **MVP-REQ-06 — File Write:** WHEN the agent requests a file write, the system shall write the content to the specified path.
- **MVP-REQ-07 — Glob Search:** WHEN the agent requests a file pattern search, the system shall return all matching file paths.
- **MVP-REQ-08 — Grep Search:** WHEN the agent requests a content search, the system shall return matching lines with file paths and line numbers.
- **MVP-REQ-09 — Autonomous Iteration:** WHEN a tool call completes, the system shall feed the result back to the agent for the next autonomous turn without manual re-prompt.
- **MVP-REQ-10 — Completion Signaling:** WHEN the agent has satisfied the user's request, it shall emit a completion signal (`[done]`) with a summary so the autonomous loop terminates without human intervention.
- **MVP-REQ-14a — Strip protocol tags:** WHEN the agent emits `[done]` or `[ask]`, the CLI shall strip the tag syntax from user-visible output.
- **MVP-REQ-14b — Clean tool display:** WHEN the agent uses a tool, the CLI shall show the tool call and result clearly separated from response text.
- **MVP-REQ-14c — Thinking indicator:** WHEN the agent is streaming tokens before a tool call or answer, the CLI shall indicate the agent is processing.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
| --- | --- | --- | --- | --- |
| **S1** | Autonomous Agent Loop | MVP-REQ-01, MVP-REQ-02, MVP-REQ-03 | INV-MVP-1 | OKR-MVP-1 |
| **S2** | Bash Tool | MVP-REQ-04 | INV-MVP-1 | OKR-MVP-1 |
| **S3** | File Read Tool | MVP-REQ-05 | INV-MVP-1 | OKR-MVP-1 |
| **S4** | File Write Tool | MVP-REQ-06 | INV-MVP-1 | OKR-MVP-1 |
| **S5** | Glob & Grep Tools | MVP-REQ-07, MVP-REQ-08 | INV-MVP-1 | OKR-MVP-1 |
| **S6** | Autonomous Tool Iteration | MVP-REQ-09 | INV-MVP-1 | OKR-MVP-1 |
| **S12** | Native Ollama Tool Calling | MVP-REQ-12a–12f | INV-MVP-1 | OKR-MVP-1 |
| **S13** | Reliable Completion Signaling | MVP-REQ-10 | INV-MVP-1 | OKR-MVP-1 |
| **S14** | Output UX Cleanup | MVP-REQ-14a–14c | INV-MVP-1 | OKR-MVP-1 |

## Done when

- [ ] Agent accepts a software task and executes turns autonomously without manual re-prompt per turn (S1)
- [ ] Agent uses Bash, Read, Write, Glob, and Grep tools during autonomous execution (S2–S5)
- [ ] Agent streams thinking and output in real time during autonomous execution (S1)
- [ ] Agent chains tool calls autonomously — edit file, run command, check result, iterate (S6)
- [x] Agent uses Ollama native tool calling (tools parameter, tool_calls response, tool role) instead of custom XML tags (S12)
- [x] Non-tool-capable models fall back gracefully to plain text responses (S12)
- [x] Agent reliably signals completion with [done] after satisfying a request, without asking follow-up questions or requiring manual intervention (S13)
- [ ] CLI output is clean: no raw protocol tags visible, tool execution clearly separated from model responses, thinking visually distinct from answers (S14)
- [ ] Founder can dogfood Haptic on a real side-project task end-to-end (OKR-MVP-1 pass)

## Boundaries

- Non-goal: Memory or conversation persistence across sessions (post-MVP)
- Non-goal: Multi-model routing or model selection (post-MVP)
- Non-goal: Plugin or tool ecosystem (post-MVP)
- Non-goal: Sandboxing or container isolation (post-MVP)
- Non-goal: Burrito single-binary distribution (post-MVP)
- Non-goal: Non-core tools (web fetch, API calls) (post-MVP)
- Touch point: Existing CLI session infrastructure — `Haptic.CLI.Session` struct, supervisor loop
- Touch point: Existing Ollama integration and token streaming from E03

## References

- MVP Scope — `_bmad-output/company/haptic-v0.1-mvp-scope.md`

## Notes

- Decision: Standalone epic scoped to exactly the four MVP capabilities from the v0.1 scope doc. The existing Planning & Architecture initiative's epics (sandboxing, memory, security, telemetry, multi-model routing) are all deferred to post-MVP.
- Decision: Tools are built as dedicated implementations (not through a registry) — the full Tool System (E05) with registry, retry, rate limiting comes post-MVP.
- Decision: No sandbox isolation for MVP (INV-MVP-1). All tool operations run in the working directory. Sandboxing comes in a later milestone.

## Test Architecture

Tests use ExUnit with two tiers:

- **Unit tests** (`test/haptic/`) — run with `mix test`. Test individual modules in isolation. Mock HTTP via TCP test servers for Ollama inference tests. Mock supervisors/Sessions via structs. No Ollama server required.
- **Integration tests** (`test/integration/`) — run with `mix test --only integration`. Tagged `@moduletag :integration`. Exercise the full stack: Ollama GenServer → Session → Supervisor → tool execution. Start a mock TCP server that returns realistic NDJSON chat responses. Verify the agent receives and processes tool results end-to-end.

### Key integration test coverage (S1–S8)

| Test | What it verifies |
|---|---|
| `autonomous_loop_test.exs` | Full turn: prompt → stream_chat → collect → tool parse → exec → re-prompt |
| `bash_tool_test.exs` | Bash tool execution via supervisor returns stdout, stderr, and exit codes |
| `system_prompt_test.exs` | System prompt correctly delivered as `system`-role message via `/api/chat` |

Current coverage: **83.9%** (unit tests). Integration tests excluded from coverage calculation. The remaining gap is the autonomous loop in session.ex and the inference.run do_run path which require live Ollama.

## Design Guidance (from system-prompt-suggestions.md)

The system prompt was redesigned based on expert analysis in `system-prompt-suggestions.md`. Key principles:

- **Make the harness responsible for enforcing rules.** Every deterministic responsibility moved out of the model frees reasoning capacity for engineering work.
- **One action per generation.** Enforced by the harness, not just suggested. Prevents the model from hallucinating tool results.
- **Positive examples only.** Negative examples (like `Bad: [tool: echo]`) cause models to imitate the bad format.
- **Simplify protocol.** When only one tool exists, `[bash]` is clearer than `[tool: bash]`.
- **Constrained decoding.** Ollama GBNF grammars prevent invalid tool names from being generated at all.
- **Conservative sampling.** Temperature 0.1, Top P 0.9, Top K 20 for consistent output.
- **Automatic format recovery.** Invalid responses trigger a short corrective re-prompt, not a crash or silent failure.

See `system-prompt-suggestions.md` for the full analysis. These improvements were initially tracked in S11, but **S12 supersedes S11** by adopting Ollama native tool calling — Ollama's parser handles format enforcement natively, replacing the need for GBNF grammars, custom stop sequences, and format recovery logic.

## Corrections

- **S8 corrects S1's endpoint choice:** S1 used Ollama `/api/generate` (flat prompt) for system prompt delivery. The system prompt was prepended as dead text — the model never saw it as a system instruction. S8 replaces all usage with `/api/chat` and proper role-based messages (`system`, `user`, `assistant`). The S1 acceptance criteria (`MVP-REQ-01a`) are now met.

- **S9 corrects S1's context window:** S1's `trim_history/1` limited conversation history to 4096 characters — far too small for multi-turn autonomous work with system prompts and tool results. Increased default to 31999 chars (~8192 tokens). Configurable via `:context_limit`. Ollama model context length is also queryable via `get_model_info/0` using `/api/show`. See `lib/haptic/inference/ollama.ex` — `do_show_model/3`.

- **S12 corrects S1's tool protocol (and supersedes S11):** S1 chose a custom XML tag protocol (`[tool: bash]...[/tool]` -> `[bash]...[/bash]`) based on the assumption that small Ollama models would not support structured tool output. Research and experiment showed the opposite: Ollama's `/api/chat` has supported native function-calling tools since July 2024 (`tools` field, `tool_calls` response, `tool` role). Models like Qwen3, Llama 3.1, and Mistral are fine-tuned for this JSON protocol — they produce correct `{"function": {"name": "bash", "arguments": {...}}}` output natively when tools are declared. The custom XML tags required models to learn an ad-hoc syntax from the system prompt alone, which no model was trained for. S12 replaces the XML tag protocol with Ollama's native `tools` parameter, making tool use reliable across all tool-capable models without special prompt engineering. S11's scope (protocol simplification, stop sequences, GBNF grammars, conservative sampling) is absorbed or rendered unnecessary: Ollama's native parser handles format enforcement, stop sequences are no longer needed, and temperature/sampling can default to model-recommended values. See `story-native-ollama-tool-calling.md`.
