defmodule Haptic.Agent.StateTest do
  use ExUnit.Case, async: true

  alias Haptic.Agent.State

  describe "new/1" do
    test "creates state with :delegate mode" do
      state = State.new(:delegate)

      assert state.mode == :delegate
      assert state.agent_status == :idle
      assert state.goals == []
      assert state.decision_tree == []
    end

    test "creates state with :babysit mode" do
      state = State.new(:babysit)

      assert state.mode == :babysit
      assert state.agent_status == :idle
    end

    test "creates state with :autonomous mode" do
      state = State.new(:autonomous)

      assert state.mode == :autonomous
      assert state.agent_status == :idle
    end
  end

  describe "update/2" do
    test "updates mode field" do
      state = State.new(:delegate)
      new_state = State.update(state, %{mode: :babysit})

      assert new_state.mode == :babysit
      assert new_state.agent_status == :idle
    end

    test "updates agent_status field" do
      state = State.new(:delegate)
      new_state = State.update(state, %{agent_status: :running})

      assert new_state.agent_status == :running
    end

    test "updates multiple fields" do
      state = State.new(:delegate)
      new_state = State.update(state, %{mode: :autonomous, agent_status: :running})

      assert new_state.mode == :autonomous
      assert new_state.agent_status == :running
    end
  end

  describe "add_goal/2" do
    test "adds a goal to the state" do
      state = State.new(:delegate)
      goal = %{id: "goal-1", description: "Implement feature", status: :active}
      new_state = State.add_goal(state, goal)

      assert length(new_state.goals) == 1
      assert hd(new_state.goals) == goal
    end

    test "adds multiple goals" do
      state = State.new(:delegate)
      goal1 = %{id: "goal-1", description: "First goal", status: :active}
      goal2 = %{id: "goal-2", description: "Second goal", status: :pending}

      new_state = state |> State.add_goal(goal1) |> State.add_goal(goal2)

      assert length(new_state.goals) == 2
    end
  end

  describe "add_decision/2" do
    test "adds a decision to the tree" do
      state = State.new(:delegate)
      decision = %{
        id: "dec-1",
        timestamp: ~N[2026-12-13 10:00:00],
        input: "user request",
        action: "tool_call",
        outcome: "success"
      }

      new_state = State.add_decision(state, decision)

      assert length(new_state.decision_tree) == 1
      assert hd(new_state.decision_tree) == decision
    end

    test "adds multiple decisions" do
      state = State.new(:delegate)
      decision1 = %{id: "dec-1", timestamp: ~N[2026-12-13 10:00:00], input: "first", action: "first", outcome: "first"}
      decision2 = %{id: "dec-2", timestamp: ~N[2026-12-13 10:01:00], input: "second", action: "second", outcome: "second"}

      new_state = state |> State.add_decision(decision1) |> State.add_decision(decision2)

      assert length(new_state.decision_tree) == 2
    end
  end

  describe "to_map/1" do
    test "converts state to map" do
      state = State.new(:delegate)
      map = State.to_map(state)

      assert is_map(map)
      assert map.mode == :delegate
      assert map.agent_status == :idle
      assert map.goals == []
      assert map.decision_tree == []
    end

    test "map preserves all state fields" do
      state = State.new(:delegate)
      state = State.update(state, %{agent_status: :running})
      state = State.add_goal(state, %{id: "g1", description: "test", status: :active})
      state = State.add_decision(state, %{id: "d1", timestamp: ~N[2026-12-13 10:00:00], input: "i", action: "a", outcome: "o"})

      map = State.to_map(state)

      assert map.mode == :delegate
      assert map.agent_status == :running
      assert length(map.goals) == 1
      assert length(map.decision_tree) == 1
    end
  end

  describe "get_mode/1" do
    test "returns current mode" do
      state = State.new(:delegate)
      assert State.get_mode(state) == :delegate
    end
  end

  describe "get_status/1" do
    test "returns current state" do
      state = State.new(:delegate)
      assert State.get_status(state) == :idle
    end
  end

  describe "new/1 with sandbox_path" do
    test "creates state with sandbox_path via update" do
      sandbox_path = "/tmp/test-sandbox"
      state = State.new(:delegate) |> State.update(%{sandbox_path: sandbox_path})

      assert state.sandbox_path == sandbox_path
    end
  end

  describe "update/2 preserves sandbox_path" do
    test "sandbox_path preserved when updating other fields" do
      sandbox_path = "/tmp/preserved-sandbox"
      state = State.new(:delegate) |> State.update(%{sandbox_path: sandbox_path})
      new_state = State.update(state, %{mode: :babysit, agent_status: :running})

      assert new_state.sandbox_path == sandbox_path
      assert new_state.mode == :babysit
      assert new_state.agent_status == :running
    end

    test "sandbox_path can be updated" do
      old_path = "/tmp/old-sandbox"
      new_path = "/tmp/new-sandbox"
      state = State.new(:delegate) |> State.update(%{sandbox_path: old_path})
      new_state = State.update(state, %{sandbox_path: new_path})

      assert new_state.sandbox_path == new_path
      assert new_state.sandbox_path != old_path
    end

    test "sandbox_path preserved when adding goals" do
      sandbox_path = "/tmp/goal-sandbox"
      state = State.new(:delegate) |> State.update(%{sandbox_path: sandbox_path})
      new_state = State.add_goal(state, %{id: "goal-1", description: "test", status: :active})

      assert new_state.sandbox_path == sandbox_path
      assert length(new_state.goals) == 1
    end

    test "sandbox_path preserved when adding decisions" do
      sandbox_path = "/tmp/decision-sandbox"
      state = State.new(:delegate) |> State.update(%{sandbox_path: sandbox_path})
      new_state = State.add_decision(state, %{
        id: "dec-1",
        timestamp: ~N[2026-12-13 10:00:00],
        input: "test",
        action: "test",
        outcome: "test"
      })

      assert new_state.sandbox_path == sandbox_path
      assert length(new_state.decision_tree) == 1
    end
  end

  describe "to_map/1 includes sandbox_path" do
    test "converts state with sandbox_path to map" do
      sandbox_path = "/tmp/map-sandbox"
      state = State.new(:delegate) |> State.update(%{sandbox_path: sandbox_path})
      map = State.to_map(state)

      assert map.sandbox_path == sandbox_path
      assert map.mode == :delegate
      assert map.agent_status == :idle
      assert map.goals == []
      assert map.decision_tree == []
    end

    test "map includes sandbox_path when nil" do
      state = State.new(:delegate)
      map = State.to_map(state)

      assert map.sandbox_path == nil
    end

    test "map sandbox_path persists through multiple updates" do
      sandbox_path = "/tmp/persist-sandbox"
      state = State.new(:delegate)
      state = State.update(state, %{sandbox_path: sandbox_path})
      state = State.update(state, %{mode: :babysit})
      state = State.add_goal(state, %{id: "g1", description: "test", status: :active})
      state = State.add_decision(state, %{id: "d1", timestamp: ~N[2026-12-13 10:00:00], input: "i", action: "a", outcome: "o"})

      map = State.to_map(state)

      assert map.sandbox_path == sandbox_path
      assert map.mode == :babysit
      assert length(map.goals) == 1
      assert length(map.decision_tree) == 1
    end
  end
end
