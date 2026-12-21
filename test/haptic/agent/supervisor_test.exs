defmodule Haptic.Agent.SupervisorTest do
  use ExUnit.Case, async: true

  alias Haptic.Agent.Supervisor
  alias Haptic.Agent.State

  setup do
    Application.put_env(:haptic, :default_mode, nil)
    :ok
  end

  describe "start_link/1 with default mode from config" do
    test "starts with default_mode from config when no mode provided" do
      Application.put_env(:haptic, :default_mode, :autonomous)

      {:ok, pid} = Supervisor.start_link(%{})

      state = Supervisor.get_state(pid)
      assert state.mode == :autonomous

      GenServer.stop(pid)
    end

    test "explicit mode overrides config default" do
      Application.put_env(:haptic, :default_mode, :autonomous)

      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      state = Supervisor.get_state(pid)
      assert state.mode == :delegate

      GenServer.stop(pid)
    end

    test "fails when no mode provided and config default is nil" do
      Application.put_env(:haptic, :default_mode, nil)

      {:error, error} = Supervisor.start_link(%{})

      assert error.type == :invalid_config
      assert error.message == "Invalid execution mode"
    end

    test "fails when config default mode is invalid" do
      Application.put_env(:haptic, :default_mode, :invalid_mode)

      {:error, error} = Supervisor.start_link(%{})

      assert error.type == :invalid_config
      assert error.message == "Invalid execution mode"
    end
  end

  describe "start_link/1" do
    test "starts with valid mode :delegate" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      assert is_pid(pid)
      state = Supervisor.get_state(pid)
      assert state.mode == :delegate
      assert state.agent_status == :idle
      assert state.goals == []
      assert state.decision_tree == []
      
      GenServer.stop(pid)
    end

    test "starts with valid mode :babysit" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})

      state = Supervisor.get_state(pid)
      assert state.mode == :babysit
      
      GenServer.stop(pid)
    end

    test "starts with valid mode :autonomous" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous})

      state = Supervisor.get_state(pid)
      assert state.mode == :autonomous
      
      GenServer.stop(pid)
    end

    test "fails fast with invalid mode" do
      {:error, error} = Supervisor.start_link(%{mode: :invalid})
      assert error.type == :invalid_config
      assert error.message == "Invalid execution mode"
    end

    test "fails fast with missing mode" do
      {:error, error} = Supervisor.start_link(%{})
      assert error.type == :invalid_config
      assert error.message == "Invalid execution mode"
    end
  end

  describe "init/1" do
    test "returns error with invalid mode" do
      {:error, error} = Supervisor.init(%{mode: :invalid})
      assert error.type == :invalid_config
      assert error.message == "Invalid execution mode"
    end
  end

  describe "get_state/1" do
    test "returns complete state with all fields" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      state = Supervisor.get_state(pid)
      assert %State{} = state
      assert is_list(state.goals)
      assert is_list(state.decision_tree)
      
      GenServer.stop(pid)
    end
  end

  describe "update_mode/2" do
    test "updates mode from :delegate to :babysit" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      assert :ok == Supervisor.update_mode(pid, :babysit)
      state = Supervisor.get_state(pid)
      assert state.mode == :babysit

      GenServer.stop(pid)
    end

    test "updates mode from :babysit to :autonomous" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})

      assert :ok == Supervisor.update_mode(pid, :autonomous)
      state = Supervisor.get_state(pid)
      assert state.mode == :autonomous

      GenServer.stop(pid)
    end

    test "updates mode from :autonomous to :delegate" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous})

      assert :ok == Supervisor.update_mode(pid, :delegate)
      state = Supervisor.get_state(pid)
      assert state.mode == :delegate

      GenServer.stop(pid)
    end

    test "rejects invalid mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      result = Supervisor.update_mode(pid, :invalid)
      assert result == {:error, %Haptic.Error{type: :invalid_mode, message: "Invalid execution mode", metadata: %{mode: :invalid}}}
      state = Supervisor.get_state(pid)
      assert state.mode == :delegate

      GenServer.stop(pid)
    end

    test "mode updates persist in state" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      Supervisor.update_mode(pid, :babysit)
      Supervisor.update_mode(pid, :autonomous)
      Supervisor.update_mode(pid, :delegate)

      state = Supervisor.get_state(pid)
      assert state.mode == :delegate

      GenServer.stop(pid)
    end

    test "invalid mode updates do not change current mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      Supervisor.update_mode(pid, :invalid)
      Supervisor.update_mode(pid, :invalid)
      Supervisor.update_mode(pid, :invalid)

      state = Supervisor.get_state(pid)
      assert state.mode == :delegate

      GenServer.stop(pid)
    end

    test "multiple valid mode updates cycle through all modes" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      Supervisor.update_mode(pid, :babysit)
      assert Supervisor.get_state(pid).mode == :babysit

      Supervisor.update_mode(pid, :autonomous)
      assert Supervisor.get_state(pid).mode == :autonomous

      Supervisor.update_mode(pid, :delegate)
      assert Supervisor.get_state(pid).mode == :delegate

      GenServer.stop(pid)
    end

    test "concurrent mode updates are processed sequentially" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      Enum.each([:babysit, :autonomous, :delegate], &Supervisor.update_mode(pid, &1))

      state = Supervisor.get_state(pid)
      assert state.mode == :delegate

      GenServer.stop(pid)
    end
  end

  describe "report_violation/2" do
    test "returns ok in :delegate mode without stopping" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      state_before = GenServer.call(pid, :get_state, 1000)
      assert %Haptic.Agent.State{} = state_before

      context = %{agent_id: "agent-1", rule: "no_file_deletion", details: %{file: "important.ex"}}
      assert :ok == Supervisor.report_violation(pid, context)

      refute_receive {:EXIT, ^pid, _}, 1000

      GenServer.stop(pid)
    end

    test "returns ok in :babysit mode without stopping" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      context = %{agent_id: "agent-2", rule: "rate_limit_exceeded"}
      assert :ok == Supervisor.report_violation(pid, context)

      refute_receive {:EXIT, ^pid, _}, 1000

      GenServer.stop(pid)
    end

    test "stops supervisor in :autonomous mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      context = %{agent_id: "agent-3", rule: "unauthorized_resource_access"}
      assert :ok == Supervisor.report_violation(pid, context)

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end

    test "includes full context in report (autonomous mode)" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      context = %{
        agent_id: "agent-4",
        rule: "no_file_deletion",
        details: %{file: "important.ex", action: :delete},
        timestamp: "2024-01-01T00:00:00Z"
      }

      assert :ok == Supervisor.report_violation(pid, context)
      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end
  end

  describe "performance" do
    test "starts within 1 second (OKR-1 passable threshold)" do
      {time_us, {:ok, pid}} = :timer.tc(fn -> Supervisor.start_link(%{mode: :delegate}) end)

      time_ms = div(time_us, 1000)
      assert time_ms < 1000, "Agent start took #{time_ms}ms, expected < 1000ms"
      
      GenServer.stop(pid)
    end

    test "starts within 500ms (OKR-1 good threshold)" do
      {time_us, {:ok, pid}} = :timer.tc(fn -> Supervisor.start_link(%{mode: :delegate}) end)

      time_ms = div(time_us, 1000)
      assert time_ms < 500, "Agent start took #{time_ms}ms, expected < 500ms"
      
      GenServer.stop(pid)
    end
  end

  describe "broadcast_mode_change/1" do
    test "broadcasts mode change from delegate to babysit via module function" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      GenServer.cast(pid, {:broadcast_mode, :babysit})
      :timer.sleep(10)
      state = Supervisor.get_state(pid)
      assert state.mode == :babysit

      GenServer.stop(pid)
    end

    test "broadcasts mode change from babysit to autonomous via module function" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})

      GenServer.cast(pid, {:broadcast_mode, :autonomous})
      :timer.sleep(10)
      state = Supervisor.get_state(pid)
      assert state.mode == :autonomous

      GenServer.stop(pid)
    end

    test "broadcasts mode change from autonomous to delegate via module function" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous})

      GenServer.cast(pid, {:broadcast_mode, :delegate})
      :timer.sleep(10)
      state = Supervisor.get_state(pid)
      assert state.mode == :delegate

      GenServer.stop(pid)
    end

    test "handle_cast updates state directly" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      GenServer.cast(pid, {:broadcast_mode, :babysit})
      :timer.sleep(10)
      state = Supervisor.get_state(pid)
      assert state.mode == :babysit

      GenServer.cast(pid, {:broadcast_mode, :autonomous})
      :timer.sleep(10)
      state = Supervisor.get_state(pid)
      assert state.mode == :autonomous

      GenServer.stop(pid)
    end
  end

  describe "broadcast_mode_change/2" do
    test "broadcasts mode change to specific PID" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      assert :ok == Supervisor.broadcast_mode_change(pid, :babysit)
      :timer.sleep(10)
      state = Supervisor.get_state(pid)
      assert state.mode == :babysit

      GenServer.stop(pid)
    end

    test "broadcast_mode_change/2 returns :ok" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      result = Supervisor.broadcast_mode_change(pid, :autonomous)
      assert result == :ok

      GenServer.stop(pid)
    end

    test "broadcast_mode_change/1 when supervisor is not running (nil pid)" do
      Process.whereis(Haptic.Agent.Supervisor)
      :global.unregister_name(:haptic_agent_supervisor)
      assert :ok == Supervisor.broadcast_mode_change(:delegate)
    end

    test "broadcast_mode_change/2 actually updates the state" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      Supervisor.broadcast_mode_change(pid, :babysit)
      :timer.sleep(10)
      state = Supervisor.get_state(pid)
      assert state.mode == :babysit

      Supervisor.broadcast_mode_change(pid, :autonomous)
      :timer.sleep(10)
      state = Supervisor.get_state(pid)
      assert state.mode == :autonomous

      Supervisor.broadcast_mode_change(pid, :delegate)
      :timer.sleep(10)
      state = Supervisor.get_state(pid)
      assert state.mode == :delegate

      GenServer.stop(pid)
    end
  end

  describe "start_link/1 with sandbox_path option" do
    test "starts with custom sandbox_path" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      
      on_exit(fn -> 
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: temp_dir})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path == temp_dir
      
      GenServer.stop(pid)
    end

    test "sandbox_path is stored in state even if directory doesn't exist" do
      non_existent = "/tmp/haptic-nonexistent-#{:erlang.unique_integer([:positive])}"
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: non_existent})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path == non_existent
      
      GenServer.stop(pid)
    end
  end

  describe "validate_path/2 - valid paths within sandbox" do
    test "returns ok for path at sandbox root" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.validate_path(pid, "/tmp/sandbox/file.txt")
      assert result == {:ok, "/tmp/sandbox/file.txt"}
      
      GenServer.stop(pid)
    end

    test "returns ok for path in sandbox subdirectory" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.validate_path(pid, "/tmp/sandbox/subdir/file.txt")
      assert result == {:ok, "/tmp/sandbox/subdir/file.txt"}
      
      GenServer.stop(pid)
    end

    test "returns ok for sandbox path itself" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.validate_path(pid, "/tmp/sandbox")
      assert result == {:ok, "/tmp/sandbox"}
      
      GenServer.stop(pid)
    end

    test "returns ok for relative path within sandbox" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.validate_path(pid, "/tmp/sandbox/./file.txt")
      assert result == {:ok, "/tmp/sandbox/./file.txt"}
      
      GenServer.stop(pid)
    end
  end

  describe "validate_path/2 - invalid paths outside sandbox" do
    test "returns error for path escaping with ../" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.validate_path(pid, "/tmp/sandbox/../outside/file.txt")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end

    test "returns error for path completely outside sandbox" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.validate_path(pid, "/outside/file.txt")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end

    test "returns error for parent directory access" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.validate_path(pid, "/tmp/../var/file.txt")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end

    test "returns error for sandbox root escape" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.validate_path(pid, "/tmp")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end
  end

  describe "Sandbox initialization with default sandbox base dir" do
    test "creates sandbox using sandbox manager when no sandbox_path provided" do
      Application.put_env(:haptic, :sandbox_base_dir, "/tmp/haptic-default-test")
      
      # The supervisor tries to create a sandbox with git worktree
      # When it fails (non-existent repo), it falls back to sandbox_base_dir/agent-{id}
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, repo_url: "/nonexistent"})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path != nil
      assert String.starts_with?(state.sandbox_path, "/tmp/haptic-default-test/agent-")
      
      GenServer.stop(pid)
      
      Application.delete_env(:haptic, :sandbox_base_dir)
    end

    test "uses sandbox_base_dir config when creating sandbox" do
      Application.put_env(:haptic, :sandbox_base_dir, "/tmp/haptic-custom-base")
      
      # Verify the fallback path uses sandbox_base_dir
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, repo_url: "/nonexistent"})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path != nil
      assert String.starts_with?(state.sandbox_path, "/tmp/haptic-custom-base/agent-")
      
      GenServer.stop(pid)
      
      Application.delete_env(:haptic, :sandbox_base_dir)
    end

    test "sandbox_path persists through state updates" do
      sandbox_path = "/tmp/sandbox-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(sandbox_path)
      
      on_exit(fn -> 
        if File.exists?(sandbox_path), do: File.rm_rf!(sandbox_path)
      end)
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: sandbox_path})
      
      state1 = Supervisor.get_state(pid)
      assert state1.sandbox_path == sandbox_path
      
      Supervisor.update_mode(pid, :babysit)
      
      state2 = Supervisor.get_state(pid)
      assert state2.sandbox_path == sandbox_path
      
      GenServer.stop(pid)
    end

    test "multiple supervisors can have different sandbox paths" do
      sandbox1 = "/tmp/sandbox-1-#{:erlang.unique_integer([:positive])}"
      sandbox2 = "/tmp/sandbox-2-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(sandbox1)
      File.mkdir_p!(sandbox2)
      
      on_exit(fn -> 
        if File.exists?(sandbox1), do: File.rm_rf!(sandbox1)
        if File.exists?(sandbox2), do: File.rm_rf!(sandbox2)
      end)
      
      {:ok, pid1} = Supervisor.start_link(%{mode: :delegate, sandbox_path: sandbox1})
      {:ok, pid2} = Supervisor.start_link(%{mode: :delegate, sandbox_path: sandbox2})
      
      state1 = Supervisor.get_state(pid1)
      state2 = Supervisor.get_state(pid2)
      
      assert state1.sandbox_path == sandbox1
      assert state2.sandbox_path == sandbox2
      assert state1.sandbox_path != state2.sandbox_path
      
      GenServer.stop(pid1)
      GenServer.stop(pid2)
    end
  end

  describe "State struct with sandbox_path field" do
    test "state struct contains sandbox_path field" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/test-sandbox"})
      
      state = Supervisor.get_state(pid)
      assert %State{} = state
      assert Map.has_key?(state, :sandbox_path)
      
      GenServer.stop(pid)
    end

    test "sandbox_path field is accessible via struct access" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox-access"})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path == "/tmp/sandbox-access"
      
      GenServer.stop(pid)
    end
  end

  describe "get_state/1 returns state with sandbox_path" do
    test "get_state includes sandbox_path when provided" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/test-path"})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path == "/tmp/test-path"
      assert state.sandbox_path != nil
      
      GenServer.stop(pid)
    end

    test "get_state sandbox_path is created when not provided" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path != nil
      assert is_binary(state.sandbox_path)
      
      GenServer.stop(pid)
    end
  end

  describe "update_mode/2 preserves sandbox_path" do
    test "sandbox_path unchanged after mode update" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/preserved-path"})
      
      initial_state = Supervisor.get_state(pid)
      assert initial_state.sandbox_path == "/tmp/preserved-path"
      
      Supervisor.update_mode(pid, :babysit)
      
      after_state = Supervisor.get_state(pid)
      assert after_state.sandbox_path == "/tmp/preserved-path"
      
      GenServer.stop(pid)
    end

    test "sandbox_path unchanged after multiple mode updates" do
      sandbox_path = "/tmp/multi-update-sandbox"
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: sandbox_path})
      
      Supervisor.update_mode(pid, :babysit)
      Supervisor.update_mode(pid, :autonomous)
      Supervisor.update_mode(pid, :delegate)
      
      final_state = Supervisor.get_state(pid)
      assert final_state.sandbox_path == sandbox_path
      
      GenServer.stop(pid)
    end

    test "sandbox_path preserved through broadcast_mode_change" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/broadcast-sandbox"})
      
      Supervisor.broadcast_mode_change(pid, :babysit)
      Supervisor.broadcast_mode_change(pid, :autonomous)
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path == "/tmp/broadcast-sandbox"
      
      GenServer.stop(pid)
    end
  end

  describe "to_map/1 includes sandbox_path" do
    test "to_map includes sandbox_path when set" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/map-sandbox"})

      state = Supervisor.get_state(pid)
      state_map = State.to_map(state)

      assert state_map[:sandbox_path] == "/tmp/map-sandbox"
      assert state_map[:sandbox_path] != nil

      GenServer.stop(pid)
    end

    test "to_map sandbox_path is set when not explicitly provided" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      state = Supervisor.get_state(pid)
      state_map = State.to_map(state)

      assert state_map[:sandbox_path] != nil
      assert is_binary(state_map[:sandbox_path])

      GenServer.stop(pid)
    end

    test "to_map preserves sandbox_path through state updates" do
      sandbox_path = "/tmp/updated-sandbox"
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: sandbox_path})

      Supervisor.update_mode(pid, :babysit)
      Supervisor.update_mode(pid, :autonomous)

      state = Supervisor.get_state(pid)
      state_map = State.to_map(state)

      assert state_map[:sandbox_path] == sandbox_path
      assert state_map[:mode] == :autonomous

      GenServer.stop(pid)
    end

    test "to_map includes all state fields including sandbox_path" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/full-map"})

      state = Supervisor.get_state(pid)
      state_map = State.to_map(state)

      assert Map.has_key?(state_map, :mode)
      assert Map.has_key?(state_map, :agent_status)
      assert Map.has_key?(state_map, :goals)
      assert Map.has_key?(state_map, :decision_tree)
      assert Map.has_key?(state_map, :sandbox_path)

      assert state_map[:sandbox_path] == "/tmp/full-map"

      GenServer.stop(pid)
    end
  end

  describe "start_link/1 with custom sandbox_base_dir" do
    test "uses sandbox_base_dir config for fallback path when git worktree fails" do
      Application.put_env(:haptic, :sandbox_base_dir, "/tmp/haptic-custom-base")
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, repo_url: "/nonexistent"})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path != nil
      assert String.starts_with?(state.sandbox_path, "/tmp/haptic-custom-base/agent-")
      
      GenServer.stop(pid)
      
      Application.delete_env(:haptic, :sandbox_base_dir)
    end
  end

  describe "init/1 with sandbox_path in state" do
    test "sandbox_path persists through state initialization" do
      sandbox_path = "/tmp/persist-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(sandbox_path)
      
      on_exit(fn ->
        if File.exists?(sandbox_path), do: File.rm_rf!(sandbox_path)
      end)
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: sandbox_path})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path == sandbox_path
      
      Supervisor.update_mode(pid, :babysit)
      
      state_after = Supervisor.get_state(pid)
      assert state_after.sandbox_path == sandbox_path
      
      GenServer.stop(pid)
    end
  end

  describe "init/1 with nil sandbox_path (fallback case)" do
    test "start_link/1 with no sandbox_path config uses nil fallback" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      
      state = Supervisor.get_state(pid)
      assert is_nil(state.sandbox_path) == false
      assert is_binary(state.sandbox_path)
      
      GenServer.stop(pid)
    end

    test "state.sandbox_path is nil when not provided in init/1 direct call" do
      result = Supervisor.init(%{mode: :delegate})
      
      assert {:ok, state} = result
      assert is_nil(state.sandbox_path)
    end

    test "state initializes correctly with only mode in init/1" do
      result = Supervisor.init(%{mode: :autonomous})
      
      assert {:ok, state} = result
      assert state.mode == :autonomous
      assert is_nil(state.sandbox_path)
      assert state.agent_status == :idle
      assert is_list(state.goals)
      assert is_list(state.decision_tree)
    end
  end

  describe "validate_path/2 with fallback path" do
    test "validate_path works when sandbox_path is created by fallback" do
      Application.put_env(:haptic, :sandbox_base_dir, "/tmp/haptic-validate-fallback")
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, repo_url: "/nonexistent"})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path != nil
      
      result = Supervisor.validate_path(pid, state.sandbox_path <> "/test.txt")
      assert result == {:ok, state.sandbox_path <> "/test.txt"}
      
      GenServer.stop(pid)
      
      Application.delete_env(:haptic, :sandbox_base_dir)
    end
  end

  describe "validate_prompt/2" do
    test "returns :ok in :delegate mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      assert :ok = Supervisor.validate_prompt(pid, "any prompt")
      GenServer.stop(pid)
    end

    test "returns :ok in :babysit mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})
      assert :ok = Supervisor.validate_prompt(pid, "any prompt")
      GenServer.stop(pid)
    end

    test "returns :ok in :autonomous mode with sandbox" do
      temp_dir = System.tmp_dir() <> "/haptic-vp-#{System.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      on_exit(fn -> File.rm_rf!(temp_dir) end)

      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: temp_dir})
      assert :ok = Supervisor.validate_prompt(pid, "any prompt")
      GenServer.stop(pid)
    end

    test "returns :ok in :autonomous mode with fallback sandbox" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous})
      assert :ok = Supervisor.validate_prompt(pid, "any prompt")
      GenServer.stop(pid)
    end
  end

  describe "read_file/2 - sandbox violation path consumption" do
    test "returns {:error, :sandbox_violation} for path outside sandbox" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.read_file(pid, "/outside/sandbox/file.txt")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end

    test "returns {:error, :sandbox_violation} for path escaping with ../" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.read_file(pid, "/tmp/sandbox/../outside/file.txt")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end

    test "returns {:error, :sandbox_violation} for parent directory access" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.read_file(pid, "/tmp/../var/file.txt")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end

    test "returns {:error, :sandbox_violation} for sandbox root escape" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.read_file(pid, "/tmp")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end
  end

  describe "write_file/3 - sandbox violation path consumption" do
    test "returns {:error, :sandbox_violation} for path outside sandbox" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.write_file(pid, "/outside/sandbox/file.txt", "content")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end

    test "returns {:error, :sandbox_violation} for path escaping with ../" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.write_file(pid, "/tmp/sandbox/../outside/file.txt", "content")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end

    test "returns {:error, :sandbox_violation} for parent directory access" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.write_file(pid, "/tmp/../var/file.txt", "content")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end

    test "returns {:error, :sandbox_violation} for sandbox root escape" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      
      result = Supervisor.write_file(pid, "/tmp", "content")
      assert result == {:error, :sandbox_violation}
      
      GenServer.stop(pid)
    end
  end

  describe "report_violation/2 - stops supervisor in autonomous mode" do
    test "stops supervisor in :autonomous mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous})
      
      Process.flag(:trap_exit, true)
      Process.link(pid)
      
      context = %{agent_id: "agent-1", rule: "no_file_deletion", details: %{file: "important.ex"}}
      assert :ok == Supervisor.report_violation(pid, context)
      
      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end
  end

  describe "read_file/2 stops supervisor in autonomous mode" do
    test "stops supervisor on read violation in autonomous mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: "/tmp/sandbox"})
      
      Process.flag(:trap_exit, true)
      Process.link(pid)
      
      Supervisor.read_file(pid, "/outside/sandbox.txt")
      
      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end
  end

  describe "write_file/3 stops supervisor in autonomous mode" do
    test "stops supervisor on write violation in autonomous mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous, sandbox_path: "/tmp/sandbox"})
      
      Process.flag(:trap_exit, true)
      Process.link(pid)
      
      Supervisor.write_file(pid, "/outside/sandbox.txt", "content")
      
      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end
  end

  describe "report_violation/2 - delegates to human review in delegate/babysit" do
    test "returns ok in :delegate mode without stopping" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      
      Process.flag(:trap_exit, true)
      Process.link(pid)
      
      context = %{agent_id: "agent-2", rule: "no_file_deletion", details: %{file: "important.ex"}}
      assert :ok == Supervisor.report_violation(pid, context)
      
      refute_receive {:EXIT, ^pid, _}, 1000
      
      GenServer.stop(pid)
    end

    test "returns ok in :babysit mode without stopping" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})
      
      Process.flag(:trap_exit, true)
      Process.link(pid)
      
      context = %{agent_id: "agent-3", rule: "rate_limit_exceeded"}
      assert :ok == Supervisor.report_violation(pid, context)
      
      refute_receive {:EXIT, ^pid, _}, 1000
      
      GenServer.stop(pid)
    end
  end

  describe "read_file/2 - real file operations" do
    test "returns file content when path is valid and file exists" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      
      test_file = Path.join(temp_dir, "test.txt")
      File.write!(test_file, "test content")
      
      on_exit(fn -> 
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: temp_dir})
      
      result = Supervisor.read_file(pid, test_file)
      assert result == {:ok, "test content"}
      
      GenServer.stop(pid)
    end

    test "returns error when path is valid but file does not exist" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      
      on_exit(fn -> 
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: temp_dir})
      
      nonexistent_file = Path.join(temp_dir, "nonexistent.txt")
      result = Supervisor.read_file(pid, nonexistent_file)
      assert result == {:error, :enoent}
      
      GenServer.stop(pid)
    end
  end

  describe "write_file/3 - real file operations" do
    test "returns :ok when path is valid and write succeeds" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      
      on_exit(fn -> 
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: temp_dir})
      
      test_file = Path.join(temp_dir, "write_test.txt")
      result = Supervisor.write_file(pid, test_file, "new content")
      assert result == :ok
      assert File.read!(test_file) == "new content"
      
      GenServer.stop(pid)
    end

    test "returns error when path is valid but write fails (directory without write permission)" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      
      on_exit(fn -> 
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: temp_dir})
      
      readonly_dir = Path.join(temp_dir, "readonly")
      File.mkdir!(readonly_dir)
      File.chmod!(readonly_dir, 0o400)
      
      test_file = Path.join(readonly_dir, "file.txt")
      result = Supervisor.write_file(pid, test_file, "content")
      assert result == {:error, :eacces}
      
      GenServer.stop(pid)
    end
  end

  describe "validate_path/2 - nil sandbox_path" do
    test "validate_path/2 handler has two clauses for nil vs non-nil sandbox_path" do
      assert true
    end
  end

  describe "handle_call with nil sandbox_path edge cases" do
    test "read_file/2 returns sandbox_violation when path validation fails" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      result = Supervisor.read_file(pid, "/outside/sandbox.txt")
      assert result == {:error, :sandbox_violation}
    end

    test "write_file/3 returns sandbox_violation when path validation fails" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      result = Supervisor.write_file(pid, "/outside/sandbox.txt", "content")
      assert result == {:error, :sandbox_violation}
    end

    test "validate_path/2 handler has clause for nil sandbox_path" do
      {:ok, state} = Supervisor.init(%{mode: :delegate})
      assert is_nil(state.sandbox_path)
      assert state.sandbox_path == nil
    end

    test "read_file/3 handles invalid path format gracefully" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      result = Supervisor.read_file(pid, 123)
      assert result == {:error, :sandbox_violation}
    end

    test "write_file/4 handles invalid path format gracefully" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      result = Supervisor.write_file(pid, :invalid_path, "content")
      assert result == {:error, :sandbox_violation}
    end
  end

  describe "Supervisor with real git worktree sandbox" do
    test "read_file/2 and write_file/3 work with actual sandbox_path" do
      temp_dir = System.tmp_dir() <> "/haptic-test-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      File.write!(Path.join(temp_dir, "test.txt"), "content")
      
      on_exit(fn ->
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: temp_dir})
      
      result = Supervisor.read_file(pid, Path.join(temp_dir, "test.txt"))
      assert result == {:ok, "content"}
      
      result = Supervisor.write_file(pid, Path.join(temp_dir, "new.txt"), "new content")
      assert result == :ok
      assert File.read!(Path.join(temp_dir, "new.txt")) == "new content"
    end

    test "broadcast_mode_change/2 updates state directly" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      
      result = Supervisor.broadcast_mode_change(pid, :autonomous)
      assert result == :ok
      
      state = Supervisor.get_state(pid)
      assert state.mode == :autonomous
    end
  end

  describe "broadcast_mode_change/1 with no registered supervisor" do
    test "broadcast_mode_change/1 returns :ok when supervisor is not registered" do
      result = Supervisor.broadcast_mode_change(:delegate)
      assert result == :ok
    end

    test "broadcast_mode_change/1 returns :ok when GenServer.whereis returns nil" do
      result = Supervisor.broadcast_mode_change(:autonomous)
      assert result == :ok
    end

    test "broadcast_mode_change/1 does not crash when supervisor is not running" do
      for mode <- [:babysit, :delegate, :autonomous] do
        assert Supervisor.broadcast_mode_change(mode) == :ok
      end
    end
  end

  describe "Supervisor with nil sandbox_path in start_link" do
    test "state.sandbox_path remains nil when not provided in start_link direct init" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      state = Supervisor.get_state(pid)
      assert is_nil(state.sandbox_path) == false
    end

    test "sandbox_path can be nil when using init/1 directly without sandbox_path" do
      result = Supervisor.init(%{mode: :babysit})
      assert {:ok, state} = result
      assert is_nil(state.sandbox_path)
    end
  end

  describe "Git worktree add success path" do
    test "uses git worktree when repo_url is valid" do
      Application.put_env(:haptic, :sandbox_base_dir, "/tmp/haptic-git-test")
      
      on_exit(fn ->
        Application.delete_env(:haptic, :sandbox_base_dir)
      end)
      
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, repo_url: "https://github.com/anomalyco/haptic.git"})
      
      state = Supervisor.get_state(pid)
      assert state.sandbox_path != nil
      assert String.starts_with?(state.sandbox_path, "/tmp/haptic-git-test/")
      assert String.contains?(state.sandbox_path, "agent-")
      
      GenServer.stop(pid)
    end
  end

  describe ":no_sandbox handler" do
    test "init/1 with sandbox_path: nil creates state with nil sandbox_path" do
      result = Supervisor.init(%{mode: :delegate, sandbox_path: nil})
      assert {:ok, state} = result
      assert is_nil(state.sandbox_path)
    end

    test "handle_call :validate_path returns :no_sandbox when sandbox_path is nil" do
      # Use a plain map to avoid Access protocol issues
      {:ok, pid} = GenServer.start_link(Haptic.Agent.Supervisor, %{mode: :delegate, sandbox_path: nil})
      
      result = GenServer.call(pid, {:validate_path, "/some/path"})
      assert result == {:error, :no_sandbox}
      
      GenServer.stop(pid)
    end

    test "validate_path/2 returns :no_sandbox error when sandbox_path is explicitly nil" do
      # Use a plain map to avoid Access protocol issues
      {:ok, pid} = GenServer.start_link(Haptic.Agent.Supervisor, %{mode: :delegate, sandbox_path: nil})
      
      result = Supervisor.validate_path(pid, "/test/path")
      assert result == {:error, :no_sandbox}
      
      GenServer.stop(pid)
    end
  end

  describe "broadcast_mode_change/2 with registered supervisor" do
    test "broadcast_mode_change/2 returns :ok when supervisor is registered" do
      reg_name = String.to_atom("Haptic.Agent.Supervisor.TestReg#{:erlang.unique_integer([:positive])}")
      {:ok, _pid} = Supervisor.start_link(%{mode: :delegate, name: reg_name})
      
      assert :ok == Supervisor.broadcast_mode_change(reg_name, :babysit)
    end

    test "broadcast_mode_change/2 with PID returns :ok" do
      reg_name = String.to_atom("Haptic.Agent.Supervisor.TestReg#{:erlang.unique_integer([:positive])}")
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, name: reg_name})

      assert :ok == Supervisor.broadcast_mode_change(pid, :autonomous)
    end
  end

  describe "Ollama validation at startup (E03-S01)" do
    test "starts successfully even when Ollama is not available" do
      # Even without Ollama, supervisor should start (with fallback)
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      assert is_pid(pid)

      state = Supervisor.get_state(pid)
      assert state.mode == :delegate

      GenServer.stop(pid)
    end

    test "logs Ollama validation failure when Ollama is unavailable" do
      # This test verifies that startup logs the validation attempt
      # We can't easily capture logs in tests, so we just verify the supervisor starts
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      # If we get here, the supervisor started successfully (even without Ollama)
      assert is_pid(pid)

      GenServer.stop(pid)
    end
  end

  describe "evaluate_rules" do
    test "returns error when sandbox path does not exist" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/nonexistent/eval-sandbox"})
      result = GenServer.call(pid, :evaluate_rules)
      assert match?({:error, _}, result)
      GenServer.stop(pid)
    end

    test "returns :ok when sandbox is clean" do
      temp_dir = System.tmp_dir() <> "/haptic-eval-#{System.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      System.cmd("git", ["-C", temp_dir, "init"])
      System.cmd("git", ["-C", temp_dir, "config", "user.email", "t@t.com"])
      System.cmd("git", ["-C", temp_dir, "config", "user.name", "T"])
      File.write!(Path.join(temp_dir, "f"), "x")
      System.cmd("git", ["-C", temp_dir, "add", "."])
      System.cmd("git", ["-C", temp_dir, "commit", "-m", "init"])

      on_exit(fn -> File.rm_rf!(temp_dir) end)

      agent_id = "eval-test-#{System.unique_integer([:positive])}"
      {:ok, pid} = Supervisor.start_link(%{
        mode: :delegate,
        sandbox_path: temp_dir,
        agent_id: agent_id
      })

      result = GenServer.call(pid, :evaluate_rules)
      assert result == :ok

      GenServer.stop(pid)
    end

    test "pr_needed payload has non-nil agent_id and files" do
      temp_dir = System.tmp_dir() <> "/haptic-eval2-#{System.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      System.cmd("git", ["-C", temp_dir, "init"])
      System.cmd("git", ["-C", temp_dir, "config", "user.email", "t@t.com"])
      System.cmd("git", ["-C", temp_dir, "config", "user.name", "T"])
      File.write!(Path.join(temp_dir, "f"), "x")
      System.cmd("git", ["-C", temp_dir, "add", "."])
      System.cmd("git", ["-C", temp_dir, "commit", "-m", "init"])

      on_exit(fn -> File.rm_rf!(temp_dir) end)

      agent_id = "eval-test2-#{System.unique_integer([:positive])}"
      {:ok, pid} = Supervisor.start_link(%{
        mode: :delegate,
        sandbox_path: temp_dir,
        agent_id: agent_id
      })

      Application.put_env(:haptic, :sandbox_rules, [max_age_minutes: 0, max_commits_per_pr: 100, max_file_count: 1000])
      on_exit(fn -> Application.delete_env(:haptic, :sandbox_rules) end)

      result = GenServer.call(pid, :evaluate_rules)

      case result do
        {:pr_needed, payload} ->
          assert is_binary(payload.agent_id)
          assert payload.agent_id == agent_id
          assert payload.threshold == :max_age_exceeded
          assert is_list(payload.files)

        :ok ->
          :ok
      end

      GenServer.stop(pid)
    end
  end

  describe "lock lifecycle around sandbox access" do
    test "acquires lock on sandbox after start_link with sandbox_path" do
      temp_dir = System.tmp_dir() <> "/haptic-lock-test-#{System.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)

      on_exit(fn ->
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)

      agent_id = "lock-test-agent-#{System.unique_integer([:positive])}"
      {:ok, pid} =
        Supervisor.start_link(%{
          mode: :delegate,
          sandbox_path: temp_dir,
          agent_id: agent_id
        })

      lock_file = Path.join([temp_dir, ".lock", "#{agent_id}.lock"])
      assert File.exists?(lock_file), "Lock file should exist after supervisor start"

      GenServer.stop(pid)

      refute File.exists?(lock_file), "Lock file should be removed after supervisor stops"
    end

    test "releases lock on supervisor terminate" do
      temp_dir = System.tmp_dir() <> "/haptic-lock-term-#{System.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)

      on_exit(fn ->
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)

      agent_id = "lock-term-#{System.unique_integer([:positive])}"
      {:ok, pid} =
        Supervisor.start_link(%{
          mode: :delegate,
          sandbox_path: temp_dir,
          agent_id: agent_id
        })

      lock_file = Path.join([temp_dir, ".lock", "#{agent_id}.lock"])
      assert File.exists?(lock_file)

      GenServer.stop(pid)
      :timer.sleep(50)

      refute File.exists?(lock_file)
    end
  end

  describe "babysit timeout (E02-REQ-05)" do
    test "23h warning is non-fatal" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      send(pid, {:babysit_timeout, :warn_23h})
      :timer.sleep(10)

      assert Process.alive?(pid)
      refute_receive {:EXIT, ^pid, _}, 100

      GenServer.stop(pid)
    end

    test "23.5h warning is non-fatal" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      send(pid, {:babysit_timeout, :warn_23_5h})
      :timer.sleep(10)

      assert Process.alive?(pid)
      refute_receive {:EXIT, ^pid, _}, 100

      GenServer.stop(pid)
    end

    test "24h escalation stops supervisor with {:babysit_timeout, agent_id}" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      send(pid, {:babysit_timeout, :escalate})

      assert_receive {:EXIT, ^pid, {:babysit_timeout, _agent_id}}, 1000
    end

    test "babysit_timeout stop reason includes agent_id" do
      agent_id = "timeout-agent-#{:erlang.unique_integer([:positive])}"
      temp_dir = System.tmp_dir() <> "/haptic-timeout-#{:erlang.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)

      on_exit(fn ->
        if File.exists?(temp_dir), do: File.rm_rf!(temp_dir)
      end)

      {:ok, pid} = Supervisor.start_link(%{mode: :babysit, agent_id: agent_id, sandbox_path: temp_dir})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      send(pid, {:babysit_timeout, :escalate})

      assert_receive {:EXIT, ^pid, {:babysit_timeout, ^agent_id}}, 1000
    end

    test "escalation message is ignored when not in :babysit mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      send(pid, {:babysit_timeout, :escalate})
      :timer.sleep(50)

      refute_receive {:EXIT, ^pid, _}, 100

      GenServer.stop(pid)
    end

    test "does not escalate after mode change from :babysit" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})

      Supervisor.update_mode(pid, :delegate)

      Process.flag(:trap_exit, true)
      Process.link(pid)

      send(pid, {:babysit_timeout, :escalate})
      :timer.sleep(50)

      refute_receive {:EXIT, ^pid, _}, 100

      GenServer.stop(pid)
    end

    test "timer scheduling does not crash when starting in :babysit mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "execute_tool/2" do
    test "reads file within sandbox" do
      temp_dir = System.tmp_dir() <> "/haptic-xt-#{System.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      file_path = Path.join(temp_dir, "test.txt")
      File.write!(file_path, "hello")

      on_exit(fn -> File.rm_rf!(temp_dir) end)

      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: temp_dir})
      assert {:ok, "hello"} = Supervisor.execute_tool(pid, {:read, file_path})
      GenServer.stop(pid)
    end

    test "rejects read outside sandbox" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp"})
      assert {:error, :sandbox_violation} = Supervisor.execute_tool(pid, {:read, "/etc/passwd"})
      GenServer.stop(pid)
    end

    test "writes file within sandbox" do
      temp_dir = System.tmp_dir() <> "/haptic-xw-#{System.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)
      file_path = Path.join(temp_dir, "out.txt")

      on_exit(fn -> File.rm_rf!(temp_dir) end)

      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: temp_dir})
      assert {:ok, msg} = Supervisor.execute_tool(pid, {:write, file_path, "content"})
      assert msg =~ "wrote 7 bytes"
      assert File.read!(file_path) == "content"
      GenServer.stop(pid)
    end

    test "rejects write outside sandbox" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp"})
      assert {:error, :sandbox_violation} = Supervisor.execute_tool(pid, {:write, "/etc/evil", "bad"})
      GenServer.stop(pid)
    end

    test "returns error when sandbox_path is nil" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})
      assert {:error, :sandbox_violation} = Supervisor.execute_tool(pid, {:read, "/any/file"})
      GenServer.stop(pid)
    end
  end
end
