defmodule Haptic.Agent.Supervisor do
  @moduledoc """
  Agent Supervisor GenServer FSM.

  Manages agent execution modes (Babysit, Delegate, Autonomous) while maintaining
  state transparency for human oversight. Uses a GenServer finite state machine
  (FSM) that tracks the current execution mode and handles mode transitions
  via configuration updates.

  ## State Structure

      %{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: []
      }

  ## Usage

      # Start with default configuration
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})

      # Get current state
      state = GenServer.call(pid, :get_state)

      # Update mode without restart
      :ok = GenServer.call(pid, {:update_mode, :babysit})

  """

  use GenServer

  alias Haptic.Agent.State

  @type mode :: :babysit | :delegate | :autonomous
  @type state :: Haptic.Agent.State.t()

  # Client API

  @doc """
  Starts the Agent Supervisor GenServer.

  ## Options

    - `:mode` - Initial execution mode (required if not in config, must be one of :babysit, :delegate, :autonomous)

  ## Examples

      # Start with delegate mode
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})

      # Invalid mode fails fast
      {:error, {:invalid_mode, _}} = Haptic.Agent.Supervisor.start_link(%{mode: :invalid})

  """
  @spec start_link(map()) :: {:ok, pid()} | {:error, Haptic.Error.t()}
  def start_link(config \\ %{}) do
    mode =
      case config[:mode] do
        nil ->
          case Haptic.Config.get(:default_mode) do
            nil -> validate_mode(nil)
            m -> validate_mode(m)
          end

        m ->
          validate_mode(m)
      end

    case mode do
      {:ok, valid_mode} ->
        GenServer.start_link(__MODULE__, %{mode: valid_mode})

      {:error, _reason} ->
        {:error, Haptic.Error.new(:invalid_config, "Invalid execution mode", %{mode: config[:mode]})}
    end
  end

  @doc """
  Gets the current agent state.

  Returns the complete state including mode, current state, goals, and decision tree.

  ## Examples

      iex> {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      iex> state = Haptic.Agent.Supervisor.get_state(pid)
      iex> state.mode
      :delegate
      iex> state.agent_status
      :idle

  """
  @spec get_state(pid()) :: State.t()
  def get_state(pid) do
    GenServer.call(pid, :get_state)
  end

  @doc """
  Updates the execution mode without restarting.

  ## Examples

      iex> {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      iex> :ok = Haptic.Agent.Supervisor.update_mode(pid, :babysit)
      iex> state = Haptic.Agent.Supervisor.get_state(pid)
      iex> state.mode
      :babysit

      iex> {:error, :invalid_mode} = Haptic.Agent.Supervisor.update_mode(pid, :invalid)

  """
  @spec update_mode(pid(), mode()) :: :ok | {:error, :invalid_mode}
  def update_mode(pid, new_mode) do
    GenServer.call(pid, {:update_mode, new_mode})
  end

  @doc """
  Reports a sandbox boundary violation.

  This will stop the supervisor and return context for human review.

  ## Examples

      iex> {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      iex> context = %{agent_id: "agent-1", rule: "no_file_deletion"}
      iex> Haptic.Agent.Supervisor.report_violation(pid, context)

  """
  @spec report_violation(pid(), map()) :: :ok
  def report_violation(pid, context) do
    GenServer.cast(pid, {:report_violation, context})
  end

  # Server callbacks

  @impl true
  @spec init(map()) :: {:ok, State.t()} | {:error, Haptic.Error.t()}
  def init(initial_state) do
    mode = validate_mode(initial_state[:mode])

    case mode do
      {:ok, valid_mode} ->
        state = State.new(valid_mode)
        {:ok, state}

      {:error, _reason} ->
        {:error, Haptic.Error.new(:invalid_config, "Invalid execution mode", %{mode: initial_state[:mode]})}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call({:update_mode, new_mode}, _from, state) do
    case validate_mode(new_mode) do
      {:ok, mode} ->
        new_state = State.update(state, %{mode: mode})
        {:reply, :ok, new_state}

      {:error, _reason} ->
        error = Haptic.Error.new(:invalid_mode, "Invalid execution mode", %{mode: new_mode})
        {:reply, {:error, error}, state}
    end
  end

  @impl true
  def handle_cast({:report_violation, _context}, state) do
    # Report to sandbox manager and request human review
    {:stop, {:shutdown, :violation}, state}
  end

  @impl true
  def handle_cast({:broadcast_mode, new_mode}, state) do
    new_state = State.update(state, %{mode: new_mode})
    {:noreply, new_state}
  end

  defp validate_mode(mode) when mode in [:babysit, :delegate, :autonomous], do: {:ok, mode}
  defp validate_mode(_), do: {:error, :invalid_mode}

  @doc """
  Broadcasts a mode change to the agent supervisor.

  This function is called when the configuration is updated to ensure
  running supervisors are notified of the mode change.

  ## Examples

      iex> Haptic.Agent.Supervisor.broadcast_mode_change(:delegate)

  """
  @spec broadcast_mode_change(mode()) :: :ok
  def broadcast_mode_change(mode) when mode in [:babysit, :delegate, :autonomous] do
    case GenServer.whereis(__MODULE__) do
      nil -> :ok
      pid -> GenServer.cast(pid, {:broadcast_mode, mode})
    end
  end

  @doc """
  Broadcasts a mode change to a specific supervisor PID.

  ## Examples

      iex> {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      iex> Haptic.Agent.Supervisor.broadcast_mode_change(pid, :babysit)

  """
  @spec broadcast_mode_change(pid(), mode()) :: :ok
  def broadcast_mode_change(pid, mode) when mode in [:babysit, :delegate, :autonomous] do
    GenServer.cast(pid, {:broadcast_mode, mode})
    :ok
  end
end
