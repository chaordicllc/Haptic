defmodule Haptic.CLI.SessionTest do
  use ExUnit.Case

  alias Haptic.CLI.Session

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
      messages = []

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
  end

  describe "parse_tool_requests/1" do
    test "returns empty list when no tool requests" do
      assert Session.parse_tool_requests("just a normal response") == []
    end

    test "parses read tool request" do
      assert Session.parse_tool_requests("[tool: read] /path/file.txt [/tool]") == [{:read, "/path/file.txt"}]
    end

    test "parses write tool request" do
      assert Session.parse_tool_requests("[tool: write] /path/file.txt content here [/tool]") ==
        [{:write, "/path/file.txt", "content here"}]
    end

    test "parses bash tool request" do
      assert Session.parse_tool_requests("[tool: bash] ls -la [/tool]") == [{:bash, "ls -la"}]
    end

    test "parses multiple tool requests" do
      response = "[tool: read] /a.txt [/tool] and [tool: write] /b.txt data [/tool]"
      result = Session.parse_tool_requests(response)
      assert result == [{:read, "/a.txt"}, {:write, "/b.txt", "data"}]
    end

    test "parses glob and grep tool requests" do
      assert Session.parse_tool_requests("[tool: glob] **/*.ex [/tool]") == [{:glob, "**/*.ex"}]
      assert Session.parse_tool_requests("[tool: grep] defmodule [/tool]") == [{:grep, "defmodule"}]
    end
  end

  describe "parse_ask_request/1" do
    test "parses ask request" do
      assert Session.parse_ask_request("[ask:user] What file should I edit? [/ask]") == "What file should I edit?"
    end

    test "returns empty string when no ask request" do
      assert Session.parse_ask_request("just a normal response") == ""
    end
  end

  describe "parse_done/1" do
    test "parses done tag" do
      assert Session.parse_done("[done] Task completed successfully [/done]") == "Task completed successfully"
    end

    test "returns empty string when no done tag" do
      assert Session.parse_done("still working on it") == ""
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
end