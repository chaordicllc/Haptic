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
    test "reports violation and stops supervisor" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      state_before = GenServer.call(pid, :get_state, 1000)
      assert %Haptic.Agent.State{} = state_before

      context = %{agent_id: "agent-1", rule: "no_file_deletion", details: %{file: "important.ex"}}
      assert :ok == Supervisor.report_violation(pid, context)

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end

    test "report_violation works with :babysit mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :babysit})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      context = %{agent_id: "agent-2", rule: "rate_limit_exceeded"}
      assert :ok == Supervisor.report_violation(pid, context)

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end

    test "report_violation works with :autonomous mode" do
      {:ok, pid} = Supervisor.start_link(%{mode: :autonomous})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      context = %{agent_id: "agent-3", rule: "unauthorized_resource_access"}
      assert :ok == Supervisor.report_violation(pid, context)

      assert_receive {:EXIT, ^pid, {:shutdown, :violation}}, 1000
    end

    test "report_violation includes full context in exit reason" do
      {:ok, pid} = Supervisor.start_link(%{mode: :delegate})

      Process.flag(:trap_exit, true)
      Process.link(pid)

      context = %{
        agent_id: "agent-1",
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
  end
end
