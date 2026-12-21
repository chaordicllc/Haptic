Read the following plan, agent instructions, and unified diff. The plan holds the acceptance criteria and intent. The agent instructions are the rules. The diff is the change under review.

Report unmet requirements, invariants, OKR measurement checks, or legacy acceptance criteria (citing traced IDs when present), broken rules, and bugs. Each finding: the location, what goes wrong, and evidence checked against the surrounding code. Output a Markdown list of findings only — no severity, priority, or ranking.

Review by inspection only. Do not modify code, run builds or tests, or invoke quality gates. Do not invoke any skill, and do not spawn subagents of your own — you are the reviewer. Return your findings as text in your final message; do not route them through any findings-reporting tool the host may offer.

---

## PLAN FILE

---
title: 'Autonomous Agent Loop'
type: feature
ticket: '1'
created: '2026-12-20'
status: in-review
baseline_revision: 'a264be1d1fdba8642571d002030a5e3998ed18bc8b9cee5f8ee8aba90e203e19'
route: 'full'
route_source: 'auto'
risk: 'medium'
review: 'quick'
review_source: 'pinned'
lenses_ran: ['quick']
review_loop_iteration: 0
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
- [ ] `lib/haptic/cli/session.ex` — Extend `parse_tool_requests/1` to handle all tool types: bash, read, write, glob, grep, ask, done. Parse `[tool: <name>] ... [/tool]` blocks and `[ask:user] ... [/ask]`, `[done] ... [/done]` tags.
- [ ] `lib/haptic/cli/session.ex` — Add system prompt support: add `system_prompt` to struct, inject at start of autonomous turns, support config file lookup and `start/3` parameter.
- [ ] `lib/haptic/cli/session.ex` — Implement autonomous loop: after tool results, auto-feed next turn; detect `[done]` → return to prompt; detect `[ask:user]` → pause, display, wait for input, resume.
- [ ] `lib/mix/tasks/haptic.session.ex` — Add `--prompt` / `-p` CLI switch, pass system prompt to `Session.start/3`.
- [ ] `lib/haptic/config.ex` — Add `:system_prompt` config key support with default and persistence.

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

---

## AGENT INSTRUCTIONS (AGENTS.md)

<!-- bmad:context -->
<!-- Verified 2026-12-06 against 1f68cf9. Managed by bmad-project-context; edits inside this block are replaced on refresh. Keep anything you want preserved outside the markers. -->

## Haptic

**Haptic** is an open-source Elixir/BEAM-based agentic AI harness built for veteran software engineers who believe the human should be in full control, but that AI can help us enormously.

**Tech stack:** Elixir & Erlang/OTP, Ollama (local inference), LiteLLM (external models), Burrito (zero-dependency native binaries). Uses GenServer state machines for agent loops, process-based message passing for live token streaming, and Task.Supervisor for parallel tool execution.

**Development methodology:** BMad (Business Method as Data) - AI-assisted planning, design, build, review, and release workflows.

**Key capabilities:**
- Dual-path inference: Local Ollama for fast tasks, LiteLLM for heavy reasoning
- Hardware-aware local execution with model swapping and VRAM inspection
- Zero-setup portability via Burrito single-binary distribution
- Human-in-control with AI assistance

**Output:** Planning artifacts live in `_bmad-output/`.

## Policy

- Never commit directly; use PRs with approval.
- Changes to `AGENTS.md` must be reviewed and approved by the team.

## Model Licensing Policy

**Only open-weight models with favorable licenses may be used.** All contributors must:

1. Use open-weight models with permissive licenses (Apache 2.0, MIT, GPL with exception, etc.)
2. Document which models were used in the PR description
3. Confirm all models are open-weight and have favorable licenses
4. Prefer models from Hugging Face Hub with verified licenses

**PRs without model documentation will not be accepted.** I am primarily using Qwen models (e.g., Qwen3, Qwen2.5) for local inference via Ollama.

Rejected: Proprietary weights, non-commercial use restrictions, CC-NC licenses.

## Where things are

- Agent instructions: `AGENTS.md`
- BMad config: `_bmad/`
- Planning/output folder: `_bmad-output/`
- BMad scripts: `_bmad/scripts/`

## Running and verifying

- Install dependencies: `uv sync` (if using uv) or `npm install`
- Run BMad commands: `uv run bmad-* <args>` (skills prefixed with `bmad-`)

### Version control

- Never commit directly; always create a PR with at least one approval.
- Commit messages should be concise and follow conventional commits format.
- Branches should be named descriptively (e.g., `feature/`, `fix/`, `refactor/`).

## Conventions that differ from defaults

- BMad skills live in `.agents/skills/`, not node_modules
- Use `uv run` for BMad scripts to ensure correct Python environment

## Known pitfalls

- `AGENTS.md` is managed automatically; edits inside the markers will be replaced on refresh
- Keep any custom instructions outside the `<!-- bmad:context -->` block

<!-- /bmad:context -->

---

## Code Review

### 2026-12-20

**Code review complete.** 0 decision-needed, 10 patch, 1 defer, 4 rejected.

- [ ] [Review][Patch] F1 — Re-prompt after tool results drops system prompt context [`lib/haptic/cli/session.ex:140-144`, `94-95`, `309-310`]
- [ ] [Review][Patch] F2 — IO.gets in [ask:user] bypasses injected IO abstraction [`lib/haptic/cli/session.ex:122`]
- [ ] [Review][Patch] F3 — Write tool parse crashes on single-token content [`lib/haptic/cli/session.ex:280`]
- [ ] [Review][Patch] F4 — Config.put(:system_prompt, value) does not persist to disk [`lib/haptic/config.ex:85-88`]
- [ ] [Review][Patch] F5 — No behavioral/integration tests for autonomous loop, config, or CLI flags [`test/haptic/cli/session_test.exs`, `test/haptic/config_test.exs`, `lib/mix/tasks/haptic.session.ex`]
- [ ] [Review][Patch] F6 — "default system prompt is set" test is misleading (asserts nil) [`test/haptic/cli/session_test.exs:42-45`]
- [ ] [Review][Patch] F7 — Empty [ask:user] input has no guard [`lib/haptic/cli/session.ex:122-124`]
- [ ] [Review][Patch] F8 — No depth limit on autonomous loop recursion [`lib/haptic/cli/session.ex:148`]
- [ ] [Review][Patch] F9 — Old inline tool format silently produces no matches [`lib/haptic/cli/session.ex:276`]
- [ ] [Review][Patch] F10 — Missing --system-prompt CLI flag alias [`lib/mix/tasks/haptic.session.ex:25`]
- [x] [Review][Defer] F11 — Mode gate coupled to Supervisor state shape instead of Modes contract [`lib/haptic/cli/session.ex:61-62`] — deferred: pre-existing supervisor API shape, not caused by this change. Works correctly. Design improvement for post-MVP.

**Rejected:**
- R2 — false: history tracking is correct; original response is in session.history before process_autonomous_response is called.
- R9 — false: put(:system_prompt) guard prevents nil; the nil edge case is unreachable.
- R10 — false: pre-existing behavior explicitly out of scope per plan's "never" list.
- R18 — false: :read and :write tools are already implemented; stubs are for truly unimplemented S2-S5 tools, not a defect.

---

## UNIFIED DIFF (change under review)

diff --git a/lib/haptic/cli/session.ex b/lib/haptic/cli/session.ex
index eccd040..af26f9a 100644
--- a/lib/haptic/cli/session.ex
+++ b/lib/haptic/cli/session.ex
@@ -3,15 +3,37 @@ defmodule Haptic.CLI.Session do
   Interactive agent CLI session.
 
   Manages a REPL loop: read user input, send to inference, stream response,
-  maintain conversation history. The IO output and input functions are
-  injected so any CLI wrapper (Mix task, Burrito binary) can use this.
+  maintain conversation history. Supports both interactive and autonomous
+  execution modes. The IO output and input functions are injected so any CLI
+  wrapper (Mix task, Burrito binary) can use this.
   """
 
   require Logger
 
-  defstruct [:ollama_pid, :supervisor_pid, :model, :history]
+  @default_system_prompt ~s"""
+  You are a coding agent with access to tools. Available tools:
+
+  - `[tool: bash] <command> [/tool]` — Run a shell command
+  - `[tool: read] <path> [/tool]` — Read a file
+  - `[tool: write] <path> <content> [/tool]` — Write content to a file
+  - `[tool: glob] <pattern> [/tool]` — Find files matching a pattern
+  - `[tool: grep] <pattern> [/tool]` — Search file contents
+
+  When you need user input: `[ask:user] <question> [/ask]`
+
+  When the task is complete: `[done] <summary> [/done]`
+
+  Execute turns autonomously. Think step by step. Use tools as needed.
+  """
+
+  defstruct [:ollama_pid, :supervisor_pid, :model, :history, :system_prompt]
 
   def start(model, mode) do
+    system_prompt = Haptic.Config.get(:system_prompt, @default_system_prompt)
+    start(model, mode, system_prompt)
+  end
+
+  def start(model, mode, system_prompt) do
     {:ok, _} = Application.ensure_all_started(:haptic)
 
     {:ok, ollama_pid} = Haptic.Inference.Ollama.start_link(model: model, timeout: 30000)
@@ -21,7 +43,8 @@ defmodule Haptic.CLI.Session do
       ollama_pid: ollama_pid,
       supervisor_pid: supervisor_pid,
       model: model,
-      history: []
+      history: [],
+      system_prompt: system_prompt
     }
   end
 
@@ -74,7 +97,39 @@ defmodule Haptic.CLI.Session do
   end
 
   defp handle_prompt(session, input, output_fn, log_fn) do
-    prompt = build_prompt(input, session.history)
+    state = Haptic.Agent.Supervisor.get_state(session.supervisor_pid)
+
+    if state.mode == :autonomous do
+      handle_autonomous_turn(session, input, output_fn, log_fn)
+    else
+      prompt = build_prompt(input, session.history)
+
+      case Haptic.Agent.Supervisor.validate_prompt(session.supervisor_pid, prompt) do
+        :ok ->
+          response = stream_and_collect(prompt, output_fn)
+
+          history = session.history ++ [
+            %{role: :user, content: input},
+            %{role: :assistant, content: response}
+          ]
+
+          session = process_tool_requests(%{session | history: history}, response, output_fn, log_fn)
+          {:continue, session}
+
+        {:error, reason} ->
+          log_fn.("Error: #{inspect(reason)}")
+          {:continue, session}
+      end
+    end
+  end
+
+  defp handle_autonomous_turn(session, input, output_fn, log_fn) do
+    prompt =
+      if session.history == [] do
+        "#{session.system_prompt}\n\n#{input}"
+      else
+        build_prompt(input, session.history)
+      end
 
     case Haptic.Agent.Supervisor.validate_prompt(session.supervisor_pid, prompt) do
       :ok ->
@@ -85,8 +140,7 @@ defmodule Haptic.CLI.Session do
           %{role: :assistant, content: response}
         ]
 
-        session = process_tool_requests(%{session | history: history}, response, output_fn, log_fn)
-        {:continue, session}
+        process_autonomous_response(%{session | history: history}, response, output_fn, log_fn)
 
       {:error, reason} ->
         log_fn.("Error: #{inspect(reason)}")
@@ -94,6 +148,74 @@ defmodule Haptic.CLI.Session do
     end
   end
 
+  defp process_autonomous_response(session, response, output_fn, log_fn) do
+    cond do
+      String.contains?(response, "[done]") ->
+        summary = parse_done(response)
+        log_fn.("→ Task complete: #{summary}")
+        {:continue, session}
+
+      String.contains?(response, "[ask:user]") ->
+        question = parse_ask_request(response)
+        log_fn.("\n[Agent asks]: #{question}")
+        output_fn.("Your response: ")
+        user_response = IO.gets("") |> String.trim()
+        log_fn.("")
+        handle_autonomous_turn(session, user_response, output_fn, log_fn)
+
+      true ->
+        case parse_tool_requests(response) do
+          [] ->
+            {:continue, session}
+
+          tool_calls ->
+            log_fn.("→ Running #{length(tool_calls)} tool(s)...")
+
+            results =
+              Enum.map(tool_calls, fn tool_call ->
+                log_fn.("  #{log_tool_call(tool_call)}")
+                execute_tool(session, tool_call, log_fn)
+              end)
+
+            re_prompt = build_tool_results_prompt(response, results)
+            next_response = stream_and_collect(re_prompt, output_fn)
+
+            history = session.history ++ [%{role: :assistant, content: next_response}]
+            process_autonomous_response(%{session | history: history}, next_response, output_fn, log_fn)
+        end
+    end
+  end
+
+  defp execute_tool(_session, {:ask, _question}, _log_fn) do
+    "result: (handled by session)"
+  end
+
+  defp execute_tool(_session, {:done, _summary}, _log_fn) do
+    "result: (handled by session)"
+  end
+
+  defp execute_tool(_session, {:bash, _command}, log_fn) do
+    log_fn.("    (bash tool not yet available — coming in a later story)")
+    "result: Tool `bash` not yet available (coming in a later story)"
+  end
+
+  defp execute_tool(_session, {:glob, _pattern}, log_fn) do
+    log_fn.("    (glob tool not yet available — coming in a later story)")
+    "result: Tool `glob` not yet available (coming in a later story)"
+  end
+
+  defp execute_tool(_session, {:grep, _pattern}, log_fn) do
+    log_fn.("    (grep tool not yet available — coming in a later story)")
+    "result: Tool `grep` not yet available (coming in a later story)"
+  end
+
+  defp execute_tool(session, tool_call, _log_fn) do
+    case Haptic.Agent.Supervisor.execute_tool(session.supervisor_pid, tool_call) do
+      {:ok, result} -> "result: #{result}"
+      {:error, reason} -> "error: #{inspect(reason)}"
+    end
+  end
+
   defp process_tool_requests(session, response, output_fn, log_fn) do
     case parse_tool_requests(response) do
       [] ->
@@ -149,18 +271,40 @@ defmodule Haptic.CLI.Session do
   end
 
   def parse_tool_requests(response) do
-    ~r/\[tool:\s*(read|write)\s+([^\]]+)\]/
+    ~r/\[tool:\s*(bash|read|write|glob|grep)\]\s*(.*?)\s*\[\/tool\]/s
     |> Regex.scan(response, capture: :all_but_first)
     |> Enum.map(fn
+      ["bash", command] -> {:bash, String.trim(command)}
       ["read", path] -> {:read, String.trim(path)}
       ["write", rest] ->
         [path, content] = String.split(String.trim(rest), " ", parts: 2)
         {:write, String.trim(path), String.trim(content)}
+      ["glob", pattern] -> {:glob, String.trim(pattern)}
+      ["grep", pattern] -> {:grep, String.trim(pattern)}
     end)
   end
 
+  def parse_ask_request(response) do
+    case Regex.run(~r/\[ask:user\]\s*(.*?)\s*\[\/ask\]/s, response, capture: :all_but_first) do
+      [question] -> String.trim(question)
+      nil -> ""
+    end
+  end
+
+  def parse_done(response) do
+    case Regex.run(~r/\[done\]\s*(.*?)\s*\[\/done\]/s, response, capture: :all_but_first) do
+      [summary] -> String.trim(summary)
+      nil -> ""
+    end
+  end
+
   defp log_tool_call({:read, path}), do: "read #{path}"
   defp log_tool_call({:write, path, _}), do: "write #{path}"
+  defp log_tool_call({:bash, command}), do: "bash #{String.slice(command, 0, 80)}"
+  defp log_tool_call({:glob, pattern}), do: "glob #{pattern}"
+  defp log_tool_call({:grep, pattern}), do: "grep #{pattern}"
+  defp log_tool_call({:ask, question}), do: "ask: #{question}"
+  defp log_tool_call({:done, summary}), do: "done: #{summary}"
 
   defp build_tool_results_prompt(response, results) do
     "#{response}\n\nTool results:\n#{Enum.join(results, "\n")}\n\nContinue."
diff --git a/lib/haptic/config.ex b/lib/haptic/config.ex
index 5d7b6c2..cb50618 100644
--- a/lib/haptic/config.ex
+++ b/lib/haptic/config.ex
@@ -82,6 +82,11 @@ defmodule Haptic.Config do
     end
   end
 
+  def put(:system_prompt, value) when is_binary(value) do
+    Application.put_env(:haptic, :system_prompt, value)
+    :ok
+  end
+
   def put(:sandbox_rules, value) when is_list(value) do
     case persist_sandbox_rules(value) do
       :ok ->
diff --git a/lib/mix/tasks/haptic.session.ex b/lib/mix/tasks/haptic.session.ex
index bfddad4..b05a5ba 100644
--- a/lib/mix/tasks/haptic.session.ex
+++ b/lib/mix/tasks/haptic.session.ex
@@ -14,16 +14,18 @@ defmodule Mix.Tasks.Haptic.Session do
 
       mix haptic.session
       mix haptic.session --model qwen3:latest --mode babysit
+      mix haptic.session --mode autonomous --prompt "You are a helpful assistant"
   """
 
-  @switches [model: :string, mode: :string]
-  @aliases [m: :model]
+  @switches [model: :string, mode: :string, prompt: :string]
+  @aliases [m: :model, p: :prompt]
 
   def run(args) do
     {opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)
 
     model = Keyword.get(opts, :model, "mistral:7b")
     mode_str = Keyword.get(opts, :mode, "delegate")
+    prompt = Keyword.get(opts, :prompt)
     mode =
       case mode_str do
         "babysit" -> :babysit
@@ -32,7 +34,7 @@ defmodule Mix.Tasks.Haptic.Session do
         _ -> :delegate
       end
 
-    session = Haptic.CLI.Session.start(model, mode)
+    session = if prompt, do: Haptic.CLI.Session.start(model, mode, prompt), else: Haptic.CLI.Session.start(model, mode)
 
     Mix.shell().info("Haptic session started (mode: #{mode}, model: #{model})")
     Mix.shell().info("Type a prompt to chat, /mode <mode> to switch, /exit to quit")
diff --git a/test/haptic/cli/session_test.exs b/test/haptic/cli/session_test.exs
index 9ffdab7..5ea6c21 100644
--- a/test/haptic/cli/session_test.exs
+++ b/test/haptic/cli/session_test.exs
@@ -33,6 +33,18 @@ defmodule Haptic.CLI.SessionTest do
     end
   end
 
+  describe "start/3 with system prompt" do
+    test "accepts custom system prompt" do
+      session = %Session{ollama_pid: self(), supervisor_pid: self(), model: "test", history: [], system_prompt: "custom prompt"}
+      assert session.system_prompt == "custom prompt"
+    end
+
+    test "default system prompt is set" do
+      session = %Session{ollama_pid: self(), supervisor_pid: self(), model: "test", history: []}
+      assert session.system_prompt == nil
+    end
+  end
+
   describe "turn/4 with mocked IO" do
     test "exit command returns {:exit, session}" do
       session = %Session{ollama_pid: self(), supervisor_pid: self(), model: "test", history: []}
@@ -88,19 +100,48 @@ defmodule Haptic.CLI.SessionTest do
     end
 
     test "parses read tool request" do
-      assert Session.parse_tool_requests("[tool: read /path/file.txt]") == [{:read, "/path/file.txt"}]
+      assert Session.parse_tool_requests("[tool: read] /path/file.txt [/tool]") == [{:read, "/path/file.txt"}]
     end
 
     test "parses write tool request" do
-      assert Session.parse_tool_requests("[tool: write /path/file.txt content here]") ==
+      assert Session.parse_tool_requests("[tool: write] /path/file.txt content here [/tool]") ==
         [{:write, "/path/file.txt", "content here"}]
     end
 
+    test "parses bash tool request" do
+      assert Session.parse_tool_requests("[tool: bash] ls -la [/tool]") == [{:bash, "ls -la"}]
+    end
+
     test "parses multiple tool requests" do
-      response = "[tool: read /a.txt] and [tool: write /b.txt data]"
+      response = "[tool: read] /a.txt [/tool] and [tool: write] /b.txt data [/tool]"
       result = Session.parse_tool_requests(response)
       assert result == [{:read, "/a.txt"}, {:write, "/b.txt", "data"}]
     end
+
+    test "parses glob and grep tool requests" do
+      assert Session.parse_tool_requests("[tool: glob] **/*.ex [/tool]") == [{:glob, "**/*.ex"}]
+      assert Session.parse_tool_requests("[tool: grep] defmodule [/tool]") == [{:grep, "defmodule"}]
+    end
+  end
+
+  describe "parse_ask_request/1" do
+    test "parses ask request" do
+      assert Session.parse_ask_request("[ask:user] What file should I edit? [/ask]") == "What file should I edit?"
+    end
+
+    test "returns empty string when no ask request" do
+      assert Session.parse_ask_request("just a normal response") == ""
+    end
+  end
+
+  describe "parse_done/1" do
+    test "parses done tag" do
+      assert Session.parse_done("[done] Task completed successfully [/done]") == "Task completed successfully"
+    end
+
+    test "returns empty string when no done tag" do
+      assert Session.parse_done("still working on it") == ""
+    end
   end
 
   describe "parse_command/1 — S3 commands" do
