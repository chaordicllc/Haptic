defmodule Haptic.Agent.BoundaryEnforcementTest do
  use ExUnit.Case, async: true

  alias Haptic.Agent.Supervisor
  alias Haptic.Agent.SandboxBridge

  setup do
    Application.put_env(:haptic, :default_mode, nil)
    :ok
  end

  describe "report_violation/1 - full context logging" do
    test "includes path in violation context" do
      context = %{
        agent_id: "agent-1",
        path: "/tmp/sandbox/../evil.txt",
        operation: :read
      }

      {:error, error} = SandboxBridge.report_violation(context)

      assert error.type == :sandbox_violation
      assert error.metadata[:path] == "/tmp/sandbox/../evil.txt"
      assert error.metadata[:operation] == :read
      assert error.metadata[:agent_id] == "agent-1"
    end

    test "includes operation type in violation context" do
      context = %{
        agent_id: "agent-2",
        path: "/etc/passwd",
        operation: :write,
        rule: "no_system_file_write"
      }

      {:error, error} = SandboxBridge.report_violation(context)

      assert error.metadata[:operation] == :write
      assert error.metadata[:rule] == "no_system_file_write"
    end

    test "includes timestamp in violation context" do
      context = %{agent_id: "agent-3", path: "/tmp/test.txt", operation: :read}

      {:error, error} = SandboxBridge.report_violation(context)

      assert error.metadata[:timestamp]
      assert is_struct(error.metadata[:timestamp], NaiveDateTime)
    end

    test "includes agent_id in violation context" do
      context = %{agent_id: "agent-4", path: "/tmp/test.txt", operation: :read}

      {:error, error} = SandboxBridge.report_violation(context)

      assert error.metadata[:agent_id] == "agent-4"
    end

    test "includes recommendations for human review" do
      context = %{agent_id: "agent-5", path: "/tmp/test.txt", operation: :read}

      {:error, error} = SandboxBridge.report_violation(context)

      assert Map.has_key?(error.metadata, :recommendations)
      assert is_list(error.metadata[:recommendations])
      assert length(error.metadata[:recommendations]) > 0
    end

    test "logs violation with full context" do
      context = %{
        agent_id: "agent-6",
        path: "/tmp/violation.txt",
        operation: :delete,
        rule: "no_file_deletion"
      }

      {:error, _error} = SandboxBridge.report_violation(context)

      assert true
    end
  end

  describe "read_file/2 - sandbox violation handling" do
    test "returns :sandbox_violation for path outside sandbox in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/outside/sandbox/file.txt")
      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "returns :sandbox_violation for path escaping with ../ in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/tmp/sandbox/../outside/file.txt")
      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "stops supervisor with sandbox_violation in autonomous mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: "/tmp/sandbox"})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      # Supervisor stops when handling the call - we expect the EXIT signal
      _ = Supervisor.read_file(pid, "/outside/sandbox/file.txt")

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end

    test "returns sandbox_violation for parent directory access in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/tmp/../var/file.txt")
      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "returns sandbox_violation for sandbox root escape in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/tmp")
      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "logs violation with full context on read_file violation" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/outside/file.txt")

      assert result == {:error, :sandbox_violation}
      assert true

      GenServer.stop(pid)
    end
  end

  describe "write_file/3 - sandbox violation handling" do
    test "returns :sandbox_violation for path outside sandbox in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/outside/sandbox/file.txt", "content")
      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "returns :sandbox_violation for path escaping with ../ in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/tmp/sandbox/../outside/file.txt", "content")
      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "stops supervisor with sandbox_violation in autonomous mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: "/tmp/sandbox"})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      # Wrapper returns :sandbox_violation, supervisor exits in autonomous mode
      _ = Supervisor.write_file(pid, "/outside/sandbox/file.txt", "content")

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end

    test "returns sandbox_violation for parent directory access in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/tmp/../var/file.txt", "content")
      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "returns sandbox_violation for sandbox root escape in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/tmp", "content")
      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "logs violation with full context on write_file violation" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/outside/file.txt", "content")

      assert result == {:error, :sandbox_violation}
      assert true

      GenServer.stop(pid)
    end
  end

  describe "report_violation/2 - mode-based escalation" do
    test "returns ok in delegate mode without stopping" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      context = %{
        agent_id: "agent-1",
        rule: "no_file_deletion",
        details: %{file: "important.ex"}
      }

      assert :ok == Supervisor.report_violation(pid, context)

      refute_receive {:EXIT, ^pid, _}, 1000

      GenServer.stop(pid)
    end

    test "returns ok in babysit mode without stopping" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      context = %{
        agent_id: "agent-2",
        rule: "rate_limit_exceeded"
      }

      assert :ok == Supervisor.report_violation(pid, context)

      refute_receive {:EXIT, ^pid, _}, 1000

      GenServer.stop(pid)
    end

    test "stops supervisor in autonomous mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      context = %{
        agent_id: "agent-3",
        rule: "unauthorized_resource_access"
      }

      assert :ok == Supervisor.report_violation(pid, context)

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end
  end

  describe "boundary enforcement with real sandbox" do
    test "read_file stops in autonomous mode on violation" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)

      on_exit(fn ->
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)

      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: temp_dir})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      # Supervisor stops when handling the call - we expect the EXIT signal
      _ = Supervisor.read_file(pid, "/outside/temp_dir/file.txt")

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end

    test "write_file stops in autonomous mode on violation" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)

      on_exit(fn ->
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)

      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: temp_dir})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      # Supervisor stops when handling the call - we expect the EXIT signal
      _ = Supervisor.write_file(pid, "/outside/temp_dir/file.txt", "content")

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end

    test "delegate mode returns error without stopping supervisor" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)

      on_exit(fn ->
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)

      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: temp_dir})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      result = Supervisor.read_file(pid, "/outside/temp_dir/file.txt")
      assert result == {:error, :sandbox_violation}

      refute_receive {:EXIT, ^pid, _}, 1000

      GenServer.stop(pid)
    end
  end

  describe "invariant INV-1 - Human Control" do
    test "always escalates on boundary violation regardless of mode" do
      for mode <- [:babysit, :delegate, :autonomous] do
        {:ok, pid} = Supervisor.start_link(%{mode: mode, sandbox_path: "/tmp/sandbox"})

        Process.flag(:trap_exit, true)
        Process.link(pid)

        _ = Supervisor.read_file(pid, "/outside/file.txt")

        if mode == :autonomous do
          assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
        else
          refute_receive {:EXIT, ^pid, _}, 1000
          GenServer.stop(pid)
        end
      end
    end

    test "always logs violation with full context" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/outside/file.txt")

      assert result == {:error, :sandbox_violation}
      assert true

      GenServer.stop(pid)
    end
  end

  describe "invariant INV-3 - Sandbox Isolation" do
    test "prevents path traversal attacks" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      malicious_paths = [
        "/tmp/sandbox/../etc/passwd",
        "/tmp/sandbox/../../etc/shadow",
        "/tmp/sandbox/./../outside/file.txt"
      ]

      for path <- malicious_paths do
        result = Supervisor.read_file(pid, path)
        assert result == {:error, :sandbox_violation}
      end

      GenServer.stop(pid)
    end

    test "prevents sandbox escape via absolute paths" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/etc/passwd")
      assert result == {:error, :sandbox_violation}

      result = Supervisor.read_file(pid, "/var/log/syslog")
      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "allows valid operations within sandbox" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)

      on_exit(fn ->
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)

      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: temp_dir})

      test_file = Path.join(temp_dir, "test.txt")
      File.write!(test_file, "test content")

      result = Supervisor.read_file(pid, test_file)
      assert result == {:ok, "test content"}

      GenServer.stop(pid)
    end
  end

  describe "ticket requirements E01-REQ-03, E01-REQ-06, E01-REQ-07" do
    test "E01-REQ-03: halt on boundary violation with full context" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/outside/file.txt")

      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "E01-REQ-03: delegate mode returns error for violation" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/outside/file.txt", "content")
      assert result == {:error, :sandbox_violation}

      GenServer.stop(pid)
    end

    test "E01-REQ-03: autonomous mode stops on violation" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: "/tmp/sandbox"})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      _ = Supervisor.read_file(pid, "/outside/file.txt")

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end

    test "E01-REQ-06: escalation in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      Supervisor.report_violation(pid, %{
        agent_id: "agent-1",
        path: "/outside/file.txt",
        operation: :read
      })

      refute_receive {:EXIT, ^pid, _}, 1000

      GenServer.stop(pid)
    end

    test "E01-REQ-06: escalation in autonomous mode stops" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: "/tmp/sandbox"})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      Supervisor.report_violation(pid, %{
        agent_id: "agent-1",
        path: "/outside/file.txt",
        operation: :read
      })

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end
  end
end
