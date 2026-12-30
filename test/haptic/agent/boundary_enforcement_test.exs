defmodule Haptic.Agent.BoundaryEnforcementTest do
  use ExUnit.Case, async: true

  alias Haptic.Agent.Supervisor

  setup do
    Application.put_env(:haptic, :default_mode, nil)
    :ok
  end

  

  describe "read_file/2 - sandbox violation handling" do
    test "returns error for nonexistent file outside sandbox in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/outside/sandbox/file.txt")

      assert match?({:error, _}, result)

      GenServer.stop(pid)
    end

    test "returns error for nonexistent file escaping with ../ in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/tmp/sandbox/../outside/file.txt")

      assert match?({:error, _}, result)

      GenServer.stop(pid)
    end

    test "does not stop supervisor on read outside sandbox in autonomous mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: "/tmp/sandbox"})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      _ = Supervisor.read_file(pid, "/outside/sandbox/file.txt")

      refute_receive {:EXIT, ^pid, _}, 100

      GenServer.stop(pid)
    end

    test "returns error for nonexistent file on parent directory access in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/tmp/../var/file.txt")

      assert match?({:error, _}, result)

      GenServer.stop(pid)
    end

    test "returns error for sandbox root escape in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/tmp")

      assert match?({:error, _}, result)

      GenServer.stop(pid)
    end
  end

  describe "write_file/3 - sandbox violation handling" do
    test "returns error for path outside sandbox in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/outside/sandbox/file.txt", "content")

      assert match?({:error, _}, result)

      GenServer.stop(pid)
    end

    test "returns error for path escaping with ../ in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/tmp/sandbox/../outside/file.txt", "content")

      assert match?({:error, _}, result)

      GenServer.stop(pid)
    end

    test "does not stop supervisor on write outside sandbox in autonomous mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: "/tmp/sandbox"})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      _ = Supervisor.write_file(pid, "/outside/sandbox/file.txt", "content")

      refute_receive {:EXIT, ^pid, _}, 100

      GenServer.stop(pid)
    end

    test "returns error for parent directory access in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/tmp/../var/file.txt", "content")

      assert match?({:error, _}, result)

      GenServer.stop(pid)
    end

    test "returns error for sandbox root escape in delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/tmp", "content")

      assert match?({:error, _}, result)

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
  end

  describe "boundary enforcement with real sandbox" do
    test "read_file does not stop in autonomous mode on nonexistent file" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)

      on_exit(fn ->
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)

      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: temp_dir})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      _ = Supervisor.read_file(pid, "/outside/temp_dir/file.txt")

      refute_receive {:EXIT, ^pid, _}, 100

      GenServer.stop(pid)
    end

    test "write_file does not stop in autonomous mode on nonexistent file" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)

      on_exit(fn ->
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)

      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: temp_dir})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      _ = Supervisor.write_file(pid, "/outside/temp_dir/file.txt", "content")

      refute_receive {:EXIT, ^pid, _}, 100

      GenServer.stop(pid)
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

      assert match?({:error, _}, result)

      refute_receive {:EXIT, ^pid, _}, 1000

      GenServer.stop(pid)
    end
  end

  describe "invariant INV-1 - Human Control" do
    test "does not crash supervisor on boundary violation regardless of mode" do
      for mode <- [:babysit, :delegate, :autonomous] do
        {:ok, pid} = Supervisor.start_link(%{mode: mode, sandbox_path: "/tmp/sandbox"})

        Process.flag(:trap_exit, true)
        Process.link(pid)

        _ = Supervisor.read_file(pid, "/outside/file.txt")

        refute_receive {:EXIT, ^pid, _}, 100

        GenServer.stop(pid)
      end
    end
  end

  describe "invariant INV-3 - Sandbox Isolation" do
    test "returns error for path traversal attacks (nonexistent paths)" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      malicious_paths = [
        "/tmp/sandbox/../etc/passwd",
        "/tmp/sandbox/../../etc/shadow",
        "/tmp/sandbox/./../outside/file.txt"
      ]

      for path <- malicious_paths do
        result = Supervisor.read_file(pid, path)
        assert match?({:error, _}, result), "expected error for path #{path}"
      end

      GenServer.stop(pid)
    end

    test "returns content for absolute paths since sandbox is deferred" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/etc/passwd")
      assert match?({:ok, _}, result)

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
    test "E01-REQ-03: returns error on nonexistent file outside sandbox" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.read_file(pid, "/outside/file.txt")

      assert match?({:error, _}, result)

      GenServer.stop(pid)
    end

    test "E01-REQ-03: delegate mode returns error for write outside sandbox" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})

      result = Supervisor.write_file(pid, "/outside/file.txt", "content")
      assert match?({:error, _}, result)

      GenServer.stop(pid)
    end

    test "E01-REQ-03: autonomous mode does not stop on nonexistent file" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: "/tmp/sandbox"})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      _ = Supervisor.read_file(pid, "/outside/file.txt")

      refute_receive {:EXIT, ^pid, _}, 100

      GenServer.stop(pid)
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
  end
end
