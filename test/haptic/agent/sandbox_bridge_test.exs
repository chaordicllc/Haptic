defmodule Haptic.Agent.SandboxBridgeTest do
  use ExUnit.Case, async: true

  describe "report_violation/1" do
    test "reports sandbox violation with agent context" do
      context = %{
        agent_id: "agent-1",
        rule: "no_file_deletion",
        details: %{file: "important.ex"}
      }

      {:error, error} = Haptic.Agent.SandboxBridge.report_violation(context)

      assert error.type == :sandbox_violation
      assert error.message == "Sandbox boundary violation detected. Human review required."
      assert error.metadata[:agent_id] == "agent-1"
      assert error.metadata[:rule] == "no_file_deletion"
      assert error.metadata[:details] == %{file: "important.ex"}
      assert error.metadata[:timestamp] != nil
    end

    test "reports sandbox violation with minimal context" do
      context = %{}

      {:error, error} = Haptic.Agent.SandboxBridge.report_violation(context)

      assert error.type == :sandbox_violation
      assert error.message == "Sandbox boundary violation detected. Human review required."
      assert error.metadata[:timestamp] != nil
    end

    test "includes current timestamp in metadata" do
      context = %{agent_id: "agent-2"}

      {:error, error} = Haptic.Agent.SandboxBridge.report_violation(context)

      assert error.metadata[:timestamp]
      assert is_struct(error.metadata[:timestamp], NaiveDateTime)
    end

    test "preserves all context fields in metadata" do
      context = %{
        agent_id: "agent-3",
        rule: "memory_limit_exceeded",
        details: %{limit: 1024, used: 2048},
        severity: :high
      }

      {:error, error} = Haptic.Agent.SandboxBridge.report_violation(context)

      assert error.metadata[:agent_id] == "agent-3"
      assert error.metadata[:rule] == "memory_limit_exceeded"
      assert error.metadata[:details] == %{limit: 1024, used: 2048}
      assert error.metadata[:severity] == :high
    end
  end

  describe "check_operation/2 allowed operations" do
    test "allows read operation" do
      result = Haptic.Agent.SandboxBridge.check_operation(:read, %{file: "README.md"})
      assert result == :ok
    end

    test "allows write operation" do
      result = Haptic.Agent.SandboxBridge.check_operation(:write, %{file: "output.txt"})
      assert result == :ok
    end

    test "allows modify operation" do
      result = Haptic.Agent.SandboxBridge.check_operation(:modify, %{file: "config.ex"})
      assert result == :ok
    end
  end

  describe "check_operation/2 denied operations" do
    test "denies delete operation" do
      result = Haptic.Agent.SandboxBridge.check_operation(:delete, %{file: "important.ex"})
      assert result == {:error, :operation_not_allowed}
    end

    test "denies unknown operation with destroy atom" do
      result = Haptic.Agent.SandboxBridge.check_operation(:destroy, %{file: "data.ex"})
      assert result == {:error, :unknown_operation}
    end

    test "denies unknown operation with remove atom" do
      result = Haptic.Agent.SandboxBridge.check_operation(:remove, %{file: "data.ex"})
      assert result == {:error, :unknown_operation}
    end
  end

  test "check_operation ignores context parameter in decision" do
    assert Haptic.Agent.SandboxBridge.check_operation(:read, %{file: "safe.ex"}) == :ok
    assert Haptic.Agent.SandboxBridge.check_operation(:read, %{file: "dangerous.ex"}) == :ok
    assert Haptic.Agent.SandboxBridge.check_operation(:delete, %{file: "safe.ex"}) == {:error, :operation_not_allowed}
  end
end
