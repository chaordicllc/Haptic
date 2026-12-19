defmodule Haptic.Agent.State do
  @moduledoc """
  Agent state struct and manipulation functions.

  The state struct contains:
  - `mode` - Current execution mode (:babysit, :delegate, :autonomous)
  - `agent_status` - Current agent status (:idle, :running, :pending_approval)
  - `goals` - List of goals the agent is working on
  - `decision_tree` - List of decisions, actions, and outcomes

  ## Agent Status Values

  The `agent_status` field tracks the agent's current state:

    - `:idle` - Agent is waiting for work
    - `:running` - Agent is actively processing a task
    - `:pending_approval` - Agent requires human approval before proceeding

  """

  @type goal :: %{id: String.t(), description: String.t(), status: atom()}
  @type decision_node :: %{
          id: String.t(),
          timestamp: NaiveDateTime.t(),
          input: String.t(),
          action: String.t(),
          outcome: String.t()
        }

  @type t :: %__MODULE__{
          mode: Haptic.Agent.Modes.mode(),
          agent_status: atom(),
          goals: [goal()],
          decision_tree: [decision_node()],
          sandbox_path: String.t() | nil,
          visual_state: boolean(),
          agent_id: String.t()
        }

  defstruct [:mode, :agent_status, :goals, :decision_tree, :sandbox_path, :visual_state, :agent_id]

  @doc """
  Creates a new agent state with the given mode.

  ## Examples

      iex> Haptic.Agent.State.new(:delegate)
      %Haptic.Agent.State{mode: :delegate, agent_status: :idle, goals: [], decision_tree: [], sandbox_path: nil, visual_state: false}

  """
  @spec new(Haptic.Agent.Modes.mode()) :: t()
  def new(mode, agent_id \\ nil) do
    %__MODULE__{
      mode: mode,
      agent_status: :idle,
      goals: [],
      decision_tree: [],
      sandbox_path: nil,
      visual_state: false,
      agent_id: agent_id
    }
  end

  @doc """
  Updates the state with new values.

  ## Examples

      iex> state = Haptic.Agent.State.new(:delegate)
      iex> Haptic.Agent.State.update(state, %{mode: :babysit})
      %Haptic.Agent.State{mode: :babysit, agent_status: :idle, goals: [], decision_tree: [], sandbox_path: nil, visual_state: false}

  """
  @spec update(t(), map()) :: t()
  def update(state, updates) when is_map(updates) do
    mode = Map.get(updates, :mode, state.mode)
    agent_status = Map.get(updates, :agent_status, state.agent_status)
    goals = Map.get(updates, :goals, state.goals)
    decision_tree = Map.get(updates, :decision_tree, state.decision_tree)
    sandbox_path = Map.get(updates, :sandbox_path, state.sandbox_path)
    visual_state = Map.get(updates, :visual_state, state.visual_state)
    agent_id = Map.get(updates, :agent_id, state.agent_id)
    %__MODULE__{
      mode: mode,
      agent_status: agent_status,
      goals: goals,
      decision_tree: decision_tree,
      sandbox_path: sandbox_path,
      visual_state: visual_state,
      agent_id: agent_id
    }
  end

  @doc """
  Adds a goal to the state.

  ## Examples

      iex> state = Haptic.Agent.State.new(:delegate)
      iex> state = Haptic.Agent.State.add_goal(state, %{id: "goal-1", description: "Implement feature", status: :active})
      iex> length(state.goals)
      1

  """
  @spec add_goal(t(), goal()) :: t()
  def add_goal(state, goal) do
    update(state, %{goals: state.goals ++ [goal]})
  end

  @doc """
  Adds a decision node to the decision tree.

  ## Examples

      iex> state = Haptic.Agent.State.new(:delegate)
      iex> decision = %{
      ...>   id: "dec-1",
      ...>   timestamp: ~N[2026-12-13 10:00:00],
      ...>   input: "user request",
      ...>   action: "tool_call",
      ...>   outcome: "success"
      ...> }
      iex> state = Haptic.Agent.State.add_decision(state, decision)
      iex> length(state.decision_tree)
      1

  """
  @spec add_decision(t(), decision_node()) :: t()
  def add_decision(state, decision) do
    update(state, %{decision_tree: state.decision_tree ++ [decision]})
  end

  @doc """
  Gets the current mode from state.

  ## Examples

      iex> state = Haptic.Agent.State.new(:delegate)
      iex> Haptic.Agent.State.get_mode(state)
      :delegate

  """
  @spec get_mode(t()) :: Haptic.Agent.Modes.mode()
  def get_mode(%__MODULE__{mode: mode}), do: mode

  @doc """
  Gets the current agent status from state.

  ## Examples

      iex> state = Haptic.Agent.State.new(:delegate)
      iex> Haptic.Agent.State.get_status(state)
      :idle

  """
  @spec get_status(t()) :: atom()
  def get_status(%__MODULE__{agent_status: status}), do: status

  @doc """
  Converts state to map for serialization.

  ## Examples

      iex> state = Haptic.Agent.State.new(:delegate)
      iex> Haptic.Agent.State.to_map(state)
      %{mode: :delegate, agent_status: :idle, goals: [], decision_tree: [], sandbox_path: nil, visual_state: false}

  """
  @spec to_map(t()) :: %{mode: Haptic.Agent.Modes.mode(), agent_status: atom(), goals: [goal()], decision_tree: [decision_node()], sandbox_path: String.t() | nil, visual_state: boolean()}
  def to_map(state) do
    %{
      mode: state.mode,
      agent_status: state.agent_status,
      goals: state.goals,
      decision_tree: state.decision_tree,
      sandbox_path: state.sandbox_path,
      visual_state: state.visual_state
    }
  end
end
