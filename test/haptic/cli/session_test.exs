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
end