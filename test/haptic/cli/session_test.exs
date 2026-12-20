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

  describe "build_prompt/2" do
    test "returns input when history is empty" do
      assert Session.build_prompt("hello", []) == "hello"
    end

    test "includes history when present" do
      history = [%{role: :user, content: "first"}, %{role: :assistant, content: "ok"}]
      result = Session.build_prompt("second", history)
      assert result =~ "[user]: first"
      assert result =~ "[assistant]: ok"
      assert result =~ "[user]: second"
    end
  end

  describe "parse_tool_requests/1" do
    test "returns empty list when no tool requests" do
      assert Session.parse_tool_requests("just a normal response") == []
    end

    test "parses read tool request" do
      assert Session.parse_tool_requests("[tool: read /path/file.txt]") == [{:read, "/path/file.txt"}]
    end

    test "parses write tool request" do
      assert Session.parse_tool_requests("[tool: write /path/file.txt content here]") ==
        [{:write, "/path/file.txt", "content here"}]
    end

    test "parses multiple tool requests" do
      response = "[tool: read /a.txt] and [tool: write /b.txt data]"
      result = Session.parse_tool_requests(response)
      assert result == [{:read, "/a.txt"}, {:write, "/b.txt", "data"}]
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