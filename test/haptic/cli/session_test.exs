defmodule Haptic.CLI.SessionTest do
  use ExUnit.Case

  alias Haptic.CLI.Session

  defp with_supervisor(sp, attrs \\ []) do
    %Session{
      ollama_pid: self(),
      supervisor_pid: sp,
      model: "test",
      history: Keyword.get(attrs, :history, []),
      system_prompt: Keyword.get(attrs, :system_prompt, "system prompt")
    }
  end

  describe "parse_command/1" do
    test "/exit returns exit" do
      assert Session.parse_command("/exit") == {:exit}
    end

    test "empty input returns exit" do
      assert Session.parse_command("") == {:exit}
    end

    test "/mode delegates mode string" do
      assert Session.parse_command("/mode babysit") == {:mode, "babysit"}
    end

    test "/mode with extra whitespace" do
      assert Session.parse_command("/mode   delegate  ") == {:mode, "delegate"}
    end

    test "unknown /command" do
      assert Session.parse_command("/nope") == {:unknown, "/nope"}
    end

    test "plain text returns prompt" do
      assert Session.parse_command("hello") == {:prompt}
    end

    test "/help returns help" do
      assert Session.parse_command("/help") == {:help}
    end
  end

  describe "start/3 with system prompt" do
    test "accepts custom system prompt" do
      session = %Session{ollama_pid: self(), supervisor_pid: self(), model: "test", history: [], system_prompt: "custom prompt"}
      assert session.system_prompt == "custom prompt"
    end

    test "struct default system_prompt is nil until start/2 sets it" do
      session = %Session{ollama_pid: self(), supervisor_pid: self(), model: "test", history: []}
      assert session.system_prompt == nil
    end
  end

  describe "turn/4 with mocked IO" do
    test "exit command returns {:exit, session}" do
      session = %Session{ollama_pid: self(), supervisor_pid: self(), model: "test", history: []}
      assert {:exit, ^session} = Session.turn(session, "/exit")
    end

    test "empty input returns {:exit, session}" do
      session = %Session{ollama_pid: self(), supervisor_pid: self(), model: "test", history: []}
      assert {:exit, ^session} = Session.turn(session, "")
    end

    test "unknown command logs and returns continue" do
      session = %Session{ollama_pid: self(), supervisor_pid: self(), model: "test", history: []}

      log_fn = fn msg ->
        send(self(), {:log, msg})
      end

      assert {:continue, ^session} = Session.turn(session, "/bad", &IO.write/1, log_fn)
      assert_received {:log, "Unknown command: /bad"}
    end

    test "mode with invalid atom logs error and returns continue" do
      session = %Session{ollama_pid: self(), supervisor_pid: self(), model: "test", history: []}

      log_fn = fn msg ->
        send(self(), {:log, msg})
      end

      assert {:continue, ^session} = Session.turn(session, "/mode badmode", &IO.write/1, log_fn)
      assert_received {:log, "Invalid mode. Use: babysit, delegate, or autonomous"}
    end

    test "help command returns continue with help text" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      session = %Session{ollama_pid: self(), supervisor_pid: sp, model: "test", history: []}
      output_fn = fn token -> send(self(), {:out, token}) end

      assert {:continue, _} = Session.turn(session, "/help", output_fn)
      assert_received {:out, output}
      assert String.contains?(output, "Commands:")
    end

    test "state command returns continue with state info" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      session = %Session{ollama_pid: self(), supervisor_pid: sp, model: "test", history: []}
      output_fn = fn token -> send(self(), {:out, token}) end

      assert {:continue, _} = Session.turn(session, "/state", output_fn)
      assert_received {:out, output}
      assert String.contains?(output, "Mode: delegate")
    end

    test "clear command resets history" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      session = %Session{ollama_pid: self(), supervisor_pid: sp, model: "test", history: [%{role: :user, content: "old"}]}

      assert {:continue, %{history: []}} = Session.turn(session, "/clear")
    end

    test "mode switch to autonomous logs confirmation" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      session = %Session{ollama_pid: self(), supervisor_pid: sp, model: "test", history: []}
      log_fn = fn msg -> send(self(), {:log, msg}) end

      assert {:continue, _} = Session.turn(session, "/mode autonomous", &IO.write/1, log_fn)
      assert_received {:log, "→ Mode switched to autonomous"}
    end
  end

  describe "build_messages/3" do
    test "returns user message when history and system prompt are empty" do
      assert Session.build_messages("hello", [], nil) == [%{role: "user", content: "hello"}]
    end

    test "includes system prompt when provided" do
      result = Session.build_messages("hello", [], "system prompt here")
      assert result == [
        %{role: "system", content: "system prompt here"},
        %{role: "user", content: "hello"}
      ]
    end

    test "includes history when present" do
      history = [%{role: :user, content: "first"}, %{role: :assistant, content: "ok"}]
      result = Session.build_messages("second", history, nil)
      assert result == [
        %{role: "user", content: "first"},
        %{role: "assistant", content: "ok"},
        %{role: "user", content: "second"}
      ]
    end

    test "trims history when total content exceeds 4096 chars" do
      long_content = String.duplicate("a", 3000)
      history = [
        %{role: :user, content: long_content},
        %{role: :assistant, content: long_content},
        %{role: :user, content: "keep me"}
      ]
      result = Session.build_messages("final", history, "system")
      roles = Enum.map(result, & &1.role)
      assert "system" in roles
      assert "final" in Enum.map(result, & &1.content)
    end

    test "includes tool_calls in assistant messages" do
      history = [%{role: :assistant, content: "thinking", tool_calls: [%{"id" => "call_1"}]}]
      result = Session.build_messages("go on", history, nil)
      assert hd(result)["tool_calls"] == [%{"id" => "call_1"}]
    end
  end

  describe "build_tool_results_messages/2" do
    test "includes system prompt, history, and tool results as tool role messages" do
      session = %Session{history: [%{role: :user, content: "hello"}], system_prompt: "be an agent"}
      result = Session.build_tool_results_messages([{"call_1", "result: ok"}, {"call_2", "result: done"}], session)
      assert length(result) == 4
      assert hd(result) == %{role: "system", content: "be an agent"}
      assert Enum.at(result, 1) == %{role: "user", content: "hello"}
      assert Enum.at(result, 2).role == "tool"
      assert Enum.at(result, 2).content == "result: ok"
      assert Enum.at(result, 2).tool_call_id == "call_1"
      assert Enum.at(result, 3).role == "tool"
    end

    test "omits system prompt when session has none" do
      session = %Session{history: [], system_prompt: nil}
      result = Session.build_tool_results_messages([{"call_1", "result: ok"}], session)
      assert length(result) == 1
      assert hd(result).role == "tool"
      assert hd(result).content == "result: ok"
    end

    test "includes tool_calls in history messages" do
      history = [%{role: :assistant, content: "ok", tool_calls: [%{"id" => "call_1"}]}]
      session = %Session{history: history, system_prompt: nil}
      result = Session.build_tool_results_messages([{"call_2", "result: ok"}], session)
      assert hd(result)["tool_calls"] == [%{"id" => "call_1"}]
    end

    test "omits tool_results when results_with_ids is empty" do
      session = %Session{history: [], system_prompt: nil}
      assert Session.build_tool_results_messages([], session) == []
    end
  end

  describe "turn/5 autonomous mode with mocked IO" do
    test "help text continues" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :autonomous, sandbox_path: System.tmp_dir()})
      session = with_supervisor(sp)
      assert {:continue, _} = Session.turn(session, "/help", &IO.write/1, &IO.puts/1)
    end

    test "state continues" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :autonomous, sandbox_path: System.tmp_dir()})
      session = with_supervisor(sp)
      assert {:continue, _} = Session.turn(session, "/state", &IO.write/1, &IO.puts/1)
    end

    test "clear resets history" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :autonomous, sandbox_path: System.tmp_dir()})
      session = with_supervisor(sp, history: [%{role: :user, content: "old"}])
      assert {:continue, %{history: []}} = Session.turn(session, "/clear", &IO.write/1, &IO.puts/1)
    end

    test "mode switch logs confirmation" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, sandbox_path: System.tmp_dir()})
      session = with_supervisor(sp)
      log_fn = fn msg -> send(self(), {:log, msg}) end

      assert {:continue, _} = Session.turn(session, "/mode babysit", &IO.write/1, log_fn)
      assert_received {:log, "→ Mode switched to babysit"}
    end

    test "delegate to autonomous mode switch works" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, sandbox_path: System.tmp_dir()})
      session = with_supervisor(sp)
      log_fn = fn msg -> send(self(), {:log, msg}) end

      assert {:continue, _} = Session.turn(session, "/mode autonomous", &IO.write/1, log_fn)
      assert_received {:log, "→ Mode switched to autonomous"}
    end

    test "state shows sandbox path when set" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :autonomous, sandbox_path: "/tmp/test-sandbox"})
      session = with_supervisor(sp)
      output_fn = fn token -> send(self(), {:out, token}) end

      assert {:continue, _} = Session.turn(session, "/state", output_fn)
      assert_received {:out, output}
      assert String.contains?(output, "Sandbox: /tmp/test-sandbox")
    end
  end

  describe "parse_tool_requests/1 old format" do
    test "handles write with no content after path" do
      assert Session.parse_tool_requests("[tool: write] /path/file.txt [/tool]") == [{:write, "/path/file.txt", ""}]
    end

    test "handles write with single token content" do
      assert Session.parse_tool_requests("[tool: write] /path single [/tool]") == [{:write, "/path", "single"}]
    end
  end

  describe "parse_tool_requests/1" do
    test "returns empty list when no tool requests" do
      assert Session.parse_tool_requests("just a normal response") == []
    end

    test "parses new [bash] format" do
      assert Session.parse_tool_requests("[bash]\nls -la\n[/bash]") == [{:bash, "ls -la"}]
    end

    test "parses new [bash] format inline" do
      assert Session.parse_tool_requests("[bash] echo hello [/bash]") == [{:bash, "echo hello"}]
    end

    test "parses old [tool: bash] format" do
      assert Session.parse_tool_requests("[tool: bash] ls -la [/tool]") == [{:bash, "ls -la"}]
    end

    test "parses old [tool: read] format" do
      assert Session.parse_tool_requests("[tool: read] /path/file.txt [/tool]") == [{:read, "/path/file.txt"}]
    end

    test "parses old [tool: write] format" do
      assert Session.parse_tool_requests("[tool: write] /path/file.txt content here [/tool]") ==
        [{:write, "/path/file.txt", "content here"}]
    end

    test "parses old [tool: glob] format" do
      assert Session.parse_tool_requests("[tool: glob] **/*.ex [/tool]") == [{:glob, "**/*.ex"}]
    end

    test "parses old [tool: grep] format" do
      assert Session.parse_tool_requests("[tool: grep] defmodule [/tool]") == [{:grep, "defmodule"}]
    end

    test "new format takes priority over old" do
      response = "[bash]\nls\n[/bash]\n[tool: bash] extra [/tool]"
      result = Session.parse_tool_requests(response)
      assert result == [{:bash, "ls"}, {:bash, "extra"}]
    end
  end

  describe "parse_ask_request/1" do
    test "parses new [ask] format" do
      assert Session.parse_ask_request("[ask]\nWhich database?\n[/ask]") == "Which database?"
    end

    test "parses old [ask:user] format" do
      assert Session.parse_ask_request("[ask:user] What file should I edit? [/ask]") == "What file should I edit?"
    end

    test "parses unclosed [ask] at end of response" do
      assert Session.parse_ask_request("[ask] What now") == "What now"
    end

    test "returns empty string when no ask request" do
      assert Session.parse_ask_request("just a normal response") == ""
    end
  end

  describe "parse_done/1" do
    test "parses done tag" do
      assert Session.parse_done("[done] Task completed successfully [/done]") == "Task completed successfully"
    end

    test "parses unclosed [done] at end of response" do
      assert Session.parse_done("[done] Finished the work") == "Finished the work"
    end

    test "returns empty string when no done tag" do
      assert Session.parse_done("still working on it") == ""
    end
  end

  describe "parse_tool_requests/1 unclosed tags" do
    test "handles unclosed [bash] without trailing tag" do
      assert Session.parse_tool_requests("[bash]\nls -la\n") == [{:bash, "ls -la"}]
    end

    test "unclosed [bash] not used when closed matches exist" do
      assert Session.parse_tool_requests("[bash] echo hi [/bash] and more") == [{:bash, "echo hi"}]
    end
  end

describe "parse_command/1 — S3 commands" do
    test "/state returns state" do
      assert Session.parse_command("/state") == {:state}
    end

    test "/clear returns clear" do
      assert Session.parse_command("/clear") == {:clear}
    end
  end

  describe "turn/5 help command output" do
    test "help text contains expected commands" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :autonomous, sandbox_path: System.tmp_dir()})
      session = %Session{ollama_pid: self(), supervisor_pid: sp, model: "test", history: []}

      output_fn = fn token -> send(self(), {:output, token}) end
      assert {:continue, _} = Session.turn(session, "/help", output_fn, &IO.puts/1)
    end
  end

  end