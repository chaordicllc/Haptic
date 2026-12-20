---
title: 'Autonomous Agent Loop'
type: feature
ticket: '1'
created: '2026-12-20'
status: built
baseline_revision: 'a264be1d1fdba8642571d002030a5e3998ed18bc8b9cee5f8ee8aba90e203e19'
route: 'full'
route_source: 'auto'
risk: 'medium'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 1
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** MVP-REQ-01, MVP-REQ-02, MVP-REQ-03, INV-MVP-1, OKR-MVP-1

**Problem:** The CLI session currently requires manual input at every turn (`IO.gets("> ")`). The agent cannot autonomously chain tool calls, stream reasoning, or pause for user input when needed.

**Approach:** Extend `Haptic.CLI.Session` with an autonomous execution mode that injects a system prompt, drives turns automatically (tool call → result → next turn), streams all output in real time, detects `[done]` for completion and `[ask:user]` for human input pauses. Add `--prompt` CLI flag and config file support for system prompt customization.

## Boundaries & Constraints

**Always:** INV-MVP-1: Tool operations run in the working directory without sandbox isolation (sandboxing deferred post-MVP).

**Never:** Do not modify existing `/mode`, `/help`, `/exit`, `/state`, `/clear` session commands. Do not implement actual bash/glob/grep tool execution (S2–S5). Do not change the agent supervisor's mode logic or state machine.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| MVP-REQ-01a | System prompt injection | Session starts in autonomous mode | System prompt is prepended to first model call | If prompt file missing, fall back to default |
| MVP-REQ-01b | Autonomous multi-turn | Agent emits tool call | Tool result is fed back, next turn starts automatically | Timeout returns to prompt |
| MVP-REQ-01c | Completion detection | Agent emits `[done]` | Loop stops, returns to session prompt | Ignore malformed `[done]` |
| MVP-REQ-01d | Custom prompt via flag | `--prompt "You are X"` | System prompt is "You are X" | Empty flag ignored, default used |
| MVP-REQ-02 | Streaming visibility | Agent processes a turn | Tokens, tool calls, results appear in real time | Stream timeout logged, loop continues |
| MVP-REQ-03 | User input pause | Agent emits `[ask:user]` | Loop pauses, displays question, waits for input, resumes | Empty input resubmitted as-is |

</frozen-after-approval>

## Code Map

- `lib/haptic/cli/session.ex` — Core REPL loop. Add system prompt field to struct, extend `parse_tool_requests/1` for all tool types, add autonomous turn-driving logic, add `[ask:user]` pause/resume, add `[done]` detection.
- `lib/mix/tasks/haptic.session.ex` — CLI entry point. Add `--prompt` switch, pass system prompt to `Session.start/3`.
- `lib/haptic/config.ex` — Config management. Add `:system_prompt` key support.

## Tasks & Acceptance

**Execution:**
- [x] `lib/haptic/cli/session.ex` — Extend `parse_tool_requests/1` to handle all tool types: bash, read, write, glob, grep, ask, done. Parse `[tool: <name>] ... [/tool]` blocks and `[ask:user] ... [/ask]`, `[done] ... [/done]` tags.
- [x] `lib/haptic/cli/session.ex` — Add system prompt support: add `system_prompt` to struct, inject at start of autonomous turns, support config file lookup and `start/3` parameter.
- [x] `lib/haptic/cli/session.ex` — Implement autonomous loop: after tool results, auto-feed next turn; detect `[done]` → return to prompt; detect `[ask:user]` → pause, display, wait for input, resume.
- [x] `lib/mix/tasks/haptic.session.ex` — Add `--prompt` / `-p` CLI switch, pass system prompt to `Session.start/3`.
- [x] `lib/haptic/config.ex` — Add `:system_prompt` config key support with default and persistence.

**Acceptance Criteria:**
- MVP-REQ-01a: WHEN session starts in autonomous mode, the system prompt is visible in the first model call.
- MVP-REQ-01b: WHEN given a multi-step task, the agent executes 3+ turns without human re-prompt.
- MVP-REQ-01c: WHEN agent emits `[done]`, the loop returns to the session prompt.
- MVP-REQ-01d: WHEN started with `--prompt "You are X"`, the system prompt is "You are X".
- MVP-REQ-02: WHEN agent processes a turn, thinking, tool calls, and results appear in the terminal as they happen.
- MVP-REQ-03: WHEN agent emits `[ask:user]`, the loop pauses, displays the question, waits for input, and resumes.

## Implementation Notes

## Plan Change Log

## Review Triage Log

### 2026-12-20 (quick review, 10 patch + 1 defer + 4 rejected)

- F1 — `high` — patch: system prompt not included in tool-iteration re-prompt. Fixed by prepending system prompt to every autonomous turn prompt.
- F2 — `medium` — patch: `IO.gets` bypassed injected IO abstraction. Fixed by adding `input_fn` parameter to `turn/5` and threading through autonomous functions.
- F3 — `medium` — patch: write tool parse crashes on single-token content (`[tool: write] /path [/tool]`). Fixed by handling the `[path]` case in pattern match.
- F4 — `medium` — patch: `Config.put(:system_prompt)` didn't persist to disk. Fixed by adding `persist_system_prompt/1` function.
- F5 — `low` — defer: no integration tests for autonomous loop, config, or CLI flags. Plan calls for manual checks; integration coverage deferred.
- F6 — `low` — patch: misleading test name "default system prompt is set" asserted nil. Renamed to "struct default system_prompt is nil until start/2 sets it".
- F7 — `false` — empty ask input guard: plan explicitly allows empty input resubmission per I/O matrix.
- F8 — `low` — patch: no depth limit on autonomous loop recursion. Fixed by adding `@max_autonomous_iterations 50` guard.
- F9 — `false` — old format silence: protocol intentionally changed per ticket; old format superseded.
- F10 — `low` — patch: missing `--system-prompt` CLI flag alias. Added to switch definitions.
- F11 — `medium` — defer: mode gate coupled to supervisor state shape. Pre-existing API design, not caused by this change.

## Design Notes

The system prompt is constructed as:

```
You are a coding agent with access to tools. Available tools:

- `[tool: bash] <command> [/tool]` — Run a shell command
- `[tool: read] <path> [/tool]` — Read a file
- `[tool: write] <path> <content> [/tool]` — Write content to a file
- `[tool: glob] <pattern> [/tool]` — Find files matching a pattern
- `[tool: grep] <pattern> [/tool]` — Search file contents

When you need user input: `[ask:user] <question> [/ask]`

When the task is complete: `[done] <summary> [/done]`

Execute turns autonomously. Think step by step. Use tools as needed.
```

The session flow for autonomous mode:

1. `start/3` sets `system_prompt` from config or `--prompt` flag
2. `turn/4` for prompts: builds prompt as `#{system_prompt}\n\n#{user_input}` (or history-based for subsequent autonomous turns)
3. Stream response, collect full text
4. Parse for `[done]` → if found, strip done tag, return to prompt
5. Parse for `[ask:user]` → if found, display question, wait for terminal input, inject as user response, goto 3
6. Parse for tool calls → execute each, build results prompt, goto 3
7. No control tags → return to prompt (task complete without explicit done)

Tool parsing uses regex with full tag matching: `[tool: <name>]\s*(.*?)\s*\[/tool\]` for tools, `\[ask:user\]\s*(.*?)\s*\[/ask\]` for ask, `\[done\]\s*(.*?)\s*\[/done\]` for done.

For bash/glob/grep tools (not implemented until S2–S5), return a stub message "Tool `<name>` not yet available (coming in a later story)" and continue the loop.

## Verification

**Commands:**
- `mix compile --warnings-as-errors` — expected: clean compilation
- `mix test` — expected: all tests pass

**Manual checks:**
- Run `mix haptic.session --mode autonomous` and verify system prompt is injected
- Give a multi-step task and verify 3+ autonomous turns
- Verify `[done]` returns to prompt
- Verify `[ask:user]` pauses and resumes
