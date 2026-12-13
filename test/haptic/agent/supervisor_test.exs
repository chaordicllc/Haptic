defmodule Haptic.Agent.SupervisorTest do
  use ExUnit.Case, async: true

  alias Haptic.Agent.Supervisor
  alias Haptic.Agent.State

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

      # Update multiple times
      Supervisor.update_mode(pid, :babysit)
      Supervisor.update_mode(pid, :autonomous)
      Supervisor.update_mode(pid, :delegate)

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
end
