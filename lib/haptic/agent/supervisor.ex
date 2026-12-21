defmodule Haptic.Agent.Supervisor do
  @moduledoc """
  Agent Supervisor GenServer FSM.

  Manages agent execution modes (Babysit, Delegate, Autonomous) while maintaining
  state transparency for human oversight. Uses a GenServer finite state machine
  (FSM) that tracks the current execution mode and handles mode transitions
  via configuration updates.

  ## State Structure

  ```
  %{
    mode: :delegate,
    agent_status: :idle,
    goals: [],
    decision_tree: []
  }
  ```

  ## Usage

  ```
  # Start with default configuration
  {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})

  # Get current state
  state = GenServer.call(pid, :get_state)

  # Update mode without restart
  :ok = GenServer.call(pid, {:update_mode, :babysit})
  ```

  """

  use GenServer

  @type mode :: :babysit | :delegate | :autonomous
  @type state :: Haptic.Agent.State.t()
  @type operation_type :: :read | :write | :execute

  alias Haptic.Agent.State
  alias Haptic.Inference.Ollama
  alias Haptic.Sandbox.Lock
  alias Haptic.Sandbox.PathValidator

  require Logger

  # Timer constants for babysit mode
  @babysit_warn_23h_ms 23 * 60 * 60 * 1000
  @babysit_warn_23_5h_ms 23 * 60 * 60 * 1000 + 30 * 60 * 1000
  @babysit_escalate_ms 24 * 60 * 60 * 1000

  # Client API

  @doc """
  Starts the Agent Supervisor GenServer.

  ## Options

    - `:mode` - Initial execution mode (required if not in config, must be one of :babysit, :delegate, :autonomous)
    - `:sandbox_path` - Path to sandbox workspace (optional, will be created if not provided)
    - `:visual_state` - Enable visual state endpoint (optional, default: false)

  ## Startup Validation

  When started, the supervisor automatically validates:
    - Ollama availability (health check)
    - Configured model presence in Ollama

  If validation fails, logs the error and continues (fallback chain handled at inference time).

  ## Examples

      # Start with delegate mode
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})

      # Start with visual state enabled
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, visual_state: true})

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
        {agent_id, sandbox_path} =
          case config[:sandbox_path] do
            nil ->
              if valid_mode == :autonomous do
                {nil, File.cwd!()}
              else
                agent_id = :erlang.unique_integer([:positive])
                sandbox_base = Application.get_env(:haptic, :sandbox_base_dir, System.tmp_dir() <> "/haptic-sandbox")

                case config[:repo_url] do
                  nil ->
                    {agent_id, Path.join(sandbox_base, "agent-#{agent_id}")}

                  repo_url ->
                    case Haptic.Sandbox.Manager.create("#{agent_id}", repo_url) do
                      {:ok, path} ->
                        try_acquire_lock(path, agent_id)
                        {agent_id, path}

                      {:error, _} -> {agent_id, Path.join(sandbox_base, "agent-#{agent_id}")}
                    end
                end
              end

            path ->
              agent_id = config[:agent_id]
              try_acquire_lock(path, agent_id)
              {agent_id, path}
          end

        visual_state = Map.get(config, :visual_state, false)
        final_agent_id = agent_id || "unknown"

        GenServer.start_link(__MODULE__, %{mode: valid_mode, sandbox_path: sandbox_path, visual_state: visual_state, agent_id: final_agent_id})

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
  Gets the current execution mode without returning the full state.

  ## Examples

      iex> {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      iex> Haptic.Agent.Supervisor.get_mode(pid)
      :delegate

  """
  @spec get_mode(pid()) :: mode()
  def get_mode(pid) do
    GenServer.call(pid, :get_mode)
  end

  @doc """
  Gets the current agent state formatted for visual display.

  Returns state with visual_state flag information.

  ## Examples

      iex> {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, visual_state: true})
      iex> state = Haptic.Agent.Supervisor.get_state(pid)
      iex> state.visual_state
      true

  """
  @spec get_state_with_visual(pid()) :: State.t()
  def get_state_with_visual(pid) do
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
  @spec init(map()) ::
          {:ok,
           %State{
             mode: mode(),
             agent_status: atom(),
             goals: [State.goal()],
             decision_tree: [State.decision_node()],
             sandbox_path: String.t() | nil,
             visual_state: boolean()
           }}
          | {:error, Haptic.Error.t()}
  def init(initial_state) do
    mode = validate_mode(initial_state[:mode])

    case mode do
      {:ok, valid_mode} ->
        _ = validate_ollama_at_startup()

        state = State.new(valid_mode, initial_state[:agent_id])
        state_with_sandbox =
          case initial_state[:sandbox_path] do
            nil -> state
            path -> State.update(state, %{sandbox_path: path})
          end
        state_with_visual =
          case initial_state[:visual_state] do
            nil -> state_with_sandbox
            visual -> State.update(state_with_sandbox, %{visual_state: visual})
          end

        if valid_mode == :babysit do
          schedule_babysit_timers()
        end

        {:ok, state_with_visual}

      {:error, _reason} ->
        {:error, Haptic.Error.new(:invalid_config, "Invalid execution mode", %{mode: initial_state[:mode]})}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, state, state}
  end

  @impl true
  def handle_call(:get_mode, _from, state) do
    {:reply, state.mode, state}
  end

  @impl true
  def handle_call({:update_mode, new_mode}, _from, state) do
    case validate_mode(new_mode) do
      {:ok, mode} ->
        if mode == :babysit and state.mode != :babysit do
          schedule_babysit_timers()
        end

        if state.mode == :babysit and mode != :babysit do
          cancel_babysit_timers()
        end

        new_state = State.update(state, %{mode: mode})
        {:reply, :ok, new_state}

      {:error, _reason} ->
        error = Haptic.Error.new(:invalid_mode, "Invalid execution mode", %{mode: new_mode})
        {:reply, {:error, error}, state}
    end
  end

  @impl true
  def handle_call({:read_file, path}, _from, state) do
    case PathValidator.valid_within_sandbox?(path, state.sandbox_path) do
      true ->
        case File.read(path) do
          {:ok, content} -> {:reply, {:ok, content}, state}
          {:error, reason} -> {:reply, {:error, reason}, state}
        end
        false ->
          handle_violation(state, path, :read)
    end
  end

  @impl true
  def handle_call({:write_file, path, content}, _from, state) do
    case PathValidator.valid_within_sandbox?(path, state.sandbox_path) do
      true ->
        case File.write(path, content) do
          :ok -> {:reply, :ok, state}
          {:error, reason} -> {:reply, {:error, reason}, state}
        end
        false ->
          handle_violation(state, path, :write)
    end
  end

  @impl true
  def handle_call({:validate_path, path}, _from, state) when not is_nil(state.sandbox_path) do
    case PathValidator.valid_within_sandbox?(path, state.sandbox_path) do
      true -> {:reply, {:ok, path}, state}
      false -> {:reply, {:error, :sandbox_violation}, state}
    end
  end

  @impl true
  def handle_call({:validate_path, _path}, _from, state) do
    {:reply, {:error, :no_sandbox}, state}
  end

  @impl true
  def handle_call({:validate_prompt, _prompt}, _from, %{mode: mode} = state)
      when mode in [:delegate, :babysit] do
    state = Haptic.Agent.State.add_goal(state, "processing prompt")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:validate_prompt, _prompt}, _from, state) do
    if state.sandbox_path do
      new_state = Haptic.Agent.State.add_goal(state, "processing prompt")
      {:reply, :ok, new_state}
    else
      {:reply, {:error, :no_sandbox}, state}
    end
  end

  @impl true
  def handle_call({:execute_tool, {:glob, pattern}}, _from, state) do
    state = Haptic.Agent.State.add_decision(state, "glob #{pattern}")
    result = Path.wildcard(pattern)
    {:reply, {:ok, Enum.join(result, "\n")}, state}
  end

  def handle_call({:execute_tool, {:grep, pattern}}, _from, state) do
    state = Haptic.Agent.State.add_decision(state, "grep #{pattern}")
    {output, _exit_code} = System.cmd("grep", ["-rn", pattern, "."], stderr_to_stdout: true)
    {:reply, {:ok, output}, state}
  end

  def handle_call({:execute_tool, {:bash, command}}, _from, state) do
    timeout_ms = Application.get_env(:haptic, :bash_timeout, 30_000)
    state = Haptic.Agent.State.add_decision(state, "running bash: #{String.slice(command, 0, 80)}")

    task = Task.async(fn ->
      System.cmd("sh", ["-c", command], stderr_to_stdout: true, parallelism: true)
    end)

    result = Task.yield(task, timeout_ms) || Task.shutdown(task, :brutal_kill)

    case result do
      {:ok, {output, 0}} -> {:reply, {:ok, output}, state}
      {:ok, {output, exit_code}} -> {:reply, {:ok, "(exit #{exit_code}) #{output}"}, state}
      nil -> {:reply, {:error, "Command timed out"}, state}
    end
  end

  @impl true
  def handle_call({:execute_tool, {:read, path}}, _from, state) do
    case Haptic.Sandbox.PathValidator.valid_within_sandbox?(path, state.sandbox_path) do
      true ->
        state = Haptic.Agent.State.add_decision(state, "reading #{path}")
        case File.read(path) do
          {:ok, content} -> {:reply, {:ok, content}, state}
          {:error, reason} -> {:reply, {:error, reason}, state}
        end
      false ->
        {:reply, {:error, :sandbox_violation}, state}
    end
  end

  @impl true
  def handle_call({:execute_tool, {:write, path, content}}, _from, state) do
    case Haptic.Sandbox.PathValidator.valid_within_sandbox?(path, state.sandbox_path) do
      true ->
        state = Haptic.Agent.State.add_decision(state, "writing #{path}")
        case File.write(path, content) do
          :ok -> {:reply, {:ok, "wrote #{String.length(content)} bytes to #{path}"}, state}
          {:error, reason} -> {:reply, {:error, reason}, state}
        end
      false ->
        {:reply, {:error, :sandbox_violation}, state}
    end
  end

  @impl true
  def handle_call(:evaluate_rules, _from, state) do
    if is_nil(state.sandbox_path) do
      {:reply, {:error, :no_sandbox}, state}
    else
      case acquire_lock_safe(state.sandbox_path, state.agent_id) do
        :ok ->
          result = do_evaluate_rules(state)
          Lock.release(state.sandbox_path, state.agent_id)
          {:reply, result, state}

        {:error, reason} ->
          {:reply, {:error, reason}, state}
      end
    end
  end

  @impl true
  def handle_cast({:report_violation, context}, state) do
    timestamp = NaiveDateTime.utc_now()
    violation_context = Map.put(context, :timestamp, timestamp)
    
    Logger.warning(
      "Sandbox boundary violation reported to supervisor",
      Map.merge(violation_context, %{
        human_review_required: true,
        recommendations: [
          "Review the operation path for malicious intent",
          "Verify agent authorization for this operation",
          "Check for path traversal attempts",
          "Assess potential security impact"
        ]
      })
    )
    
    case state.mode do
      :autonomous ->
        Logger.critical(
          "Sandbox boundary violation in autonomous mode - stopping supervisor",
          violation_context
        )
        {:stop, {:shutdown, :violation}, state}
      
      _ ->
        {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:broadcast_mode, new_mode}, state) do
    new_state = State.update(state, %{mode: new_mode})
    {:noreply, new_state}
  end

  @impl true
  def terminate(_reason, state) do
    cancel_babysit_timers()

    if state.sandbox_path && state.agent_id && state.agent_id != "unknown" do
      Lock.release(state.sandbox_path, state.agent_id)
    end

    :ok
  end

  @impl true
  def handle_info({:babysit_timeout, :warn_23h}, %{mode: :babysit} = state) do
    Logger.warning("Babysit mode: 23 hours elapsed — human review recommended",
      agent_id: state.agent_id
    )
    {:noreply, state}
  end

  def handle_info({:babysit_timeout, :warn_23h}, state) do
    {:noreply, state}
  end

  @impl true
  def handle_info({:babysit_timeout, :warn_23_5h}, %{mode: :babysit} = state) do
    Logger.warning("Babysit mode: 23.5 hours elapsed — final warning, escalation imminent",
      agent_id: state.agent_id
    )
    {:noreply, state}
  end

  def handle_info({:babysit_timeout, :warn_23_5h}, state) do
    {:noreply, state}
  end

  @impl true
  def handle_info({:babysit_timeout, :escalate}, %{mode: :babysit} = state) do
    {:stop, {:babysit_timeout, state.agent_id}, state}
  end

  def handle_info({:babysit_timeout, :escalate}, state) do
    {:noreply, state}
  end

  defp validate_mode(mode) when mode in [:babysit, :delegate, :autonomous], do: {:ok, mode}
  defp validate_mode(_), do: {:error, :invalid_mode}

  defp handle_violation(state, path, operation) do
    violation_context = %{
      path: path,
      operation: operation,
      agent_id: state.agent_id,
      mode: state.mode
    }
    
    _ = Haptic.Agent.SandboxBridge.report_violation(violation_context)
    
    case state.mode do
      :autonomous ->
        Logger.critical(
          "Sandbox boundary violation in autonomous mode - stopping supervisor",
          violation_context
        )
        {:stop, {:shutdown, :violation}, state}
      
      _ ->
        {:reply, {:error, :sandbox_violation}, state}
    end
  end

  @doc """
  Validates that a path is within the sandbox boundary.

  Returns `{:ok, path}` if valid, `{:error, :sandbox_violation}` if path escapes sandbox.

  ## Examples

      iex> {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      iex> Haptic.Agent.Supervisor.validate_path(pid, "/tmp/sandbox/file.txt")
      {:ok, "/tmp/sandbox/file.txt"}

      iex> Haptic.Agent.Supervisor.validate_path(pid, "/outside/file.txt")
      {:error, :sandbox_violation}

  """
  @spec validate_path(pid(), String.t()) :: {:ok, String.t()} | {:error, :sandbox_violation}
  def validate_path(pid, path) do
    case GenServer.call(pid, {:validate_path, path}) do
      {:ok, _} = result -> result
      {:error, _} = result -> result
    end
  end

  @doc """
  Reads a file within the sandbox.

  Validates that the path is within the sandbox boundary before reading.

  Returns `{:ok, content}` if valid and file exists, `{:error, :sandbox_violation}` if path escapes sandbox,
  or `{:error, reason}` for file read errors.

  In autonomous mode, the supervisor stops on sandbox violations.

  ## Examples

      iex> {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      iex> Haptic.Agent.Supervisor.read_file(pid, "/tmp/sandbox/file.txt")
      {:ok, "...file content..."}

  """
  @spec validate_prompt(pid(), String.t()) :: :ok | {:error, term()}
  def validate_prompt(pid, prompt) do
    GenServer.call(pid, {:validate_prompt, prompt})
  end

  @doc """
  Executes a tool operation within the sandbox.

  Supported tools: `{:read, path}` and `{:write, path, content}`.
  Returns `{:ok, result}` or `{:error, reason}`.
  """
  def execute_tool(pid, tool_call) do
    GenServer.call(pid, {:execute_tool, tool_call})
  end

  @doc """
  Reads a file from the sandbox, validating the path against the sandbox boundary.

  ## Examples

      iex> {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      iex> Haptic.Agent.Supervisor.read_file(pid, "/tmp/sandbox/file.txt")
      {:ok, "...file content..."}

  """
  @spec read_file(pid(), String.t()) :: {:ok, String.t()} | {:error, :sandbox_violation} | {:error, atom()}
  def read_file(pid, path) do
    result =
      try do
        GenServer.call(pid, {:read_file, path})
      catch
        :exit, _ -> {:error, :sandbox_violation}
      end

    case result do
      {:ok, _} -> result
      {:error, _} -> result
    end
  end

  @doc """
  Writes content to a file within the sandbox.

  Validates that the path is within the sandbox boundary before writing.

  Returns `:ok` if valid and write succeeds, `{:error, :sandbox_violation}` if path escapes sandbox,
  or `{:error, reason}` for file write errors.

  In autonomous mode, the supervisor stops on sandbox violations.

  ## Examples

      iex> {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, sandbox_path: "/tmp/sandbox"})
      iex> Haptic.Agent.Supervisor.write_file(pid, "/tmp/sandbox/file.txt", "content")
      :ok

  """
  @spec write_file(pid(), String.t(), String.t()) :: :ok | {:error, :sandbox_violation} | {:error, atom()}
  def write_file(pid, path, content) do
    result =
      try do
        GenServer.call(pid, {:write_file, path, content})
      catch
        :exit, _ -> {:error, :sandbox_violation}
      end

    case result do
      :ok -> result
      {:error, _} -> result
    end
  end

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

  defp do_evaluate_rules(state) do
    rules = Application.get_env(:haptic, :sandbox_rules, []) |> Haptic.Sandbox.Rules.new()

    created_at =
      if state.agent_id && state.agent_id != "unknown" do
        case Haptic.Sandbox.Manager.get_sandbox_info(state.agent_id) do
          {:ok, info} -> info.created_at
          _ -> System.os_time(:second)
        end
      else
        System.os_time(:second)
      end

    sandbox_info = %{
      agent_id: state.agent_id,
      path: state.sandbox_path,
      branch: "haptic/agent-#{state.agent_id}",
      created_at: created_at
    }

    result = Haptic.Sandbox.RuleEvaluator.evaluate(state.sandbox_path, created_at, rules)

    case result do
      {:pr_needed, details} ->
        sandbox_info_with_details = Map.merge(sandbox_info, %{
          files: Map.get(details, :files, []),
          diff_summary: Map.get(details, :diff_text, "")
        })
        {:pr_needed, Haptic.Sandbox.PRCreator.build_payload(sandbox_info_with_details, {:pr_needed, details}, rules)}

      :ok ->
        :ok

      {:error, _} = error ->
        error
    end
  end

  defp try_acquire_lock(path, agent_id) do
    case acquire_lock_safe(path, agent_id) do
      :ok -> :ok
      {:error, reason} -> Logger.warning("Failed to acquire lock for sandbox #{path}: #{reason}")
    end
  end

  defp acquire_lock_safe(sandbox_path, agent_id) do
    try do
      Lock.acquire(sandbox_path, agent_id,
        base_delay_ms: 50,
        multiplier: 2.0,
        max_retries: 6
      )
    rescue
      _ -> {:error, :locked}
    end
  end

  # Babysit timeout timer management

  defp schedule_babysit_timers() do
    warn_23h = Process.send_after(self(), {:babysit_timeout, :warn_23h}, @babysit_warn_23h_ms)
    warn_23_5h = Process.send_after(self(), {:babysit_timeout, :warn_23_5h}, @babysit_warn_23_5h_ms)
    escalate = Process.send_after(self(), {:babysit_timeout, :escalate}, @babysit_escalate_ms)
    Process.put(:babysit_timers, %{warn_23h: warn_23h, warn_23_5h: warn_23_5h, escalate: escalate})
  end

  defp cancel_babysit_timers() do
    case Process.delete(:babysit_timers) do
      nil -> :ok
      timers ->
        Enum.each(timers, fn {_key, ref} ->
          Process.cancel_timer(ref)
        end)
    end
  end

  # Internal helpers (E03-S01: Startup validation)

  defp validate_ollama_at_startup() do
    # Ollama is optional at startup - inference will use fallback if Ollama unavailable
    try do
      case Ollama.validate_model() do
        {:ok, model} ->
          Logger.info("Ollama validation successful", %{model: model})

        {:error, %Haptic.Error{type: :inference, message: message, metadata: metadata}} ->
          Logger.error("Ollama health check failed at startup", Map.put(metadata, :message, message))
          Logger.info("Continuing without Ollama - inference will use fallback chain")

        {:error, %Haptic.Error{type: :model_not_found, message: message, metadata: metadata}} ->
          Logger.error("Configured model not found in Ollama", Map.put(metadata, :message, message))
          Logger.info("Continuing without Ollama - inference will use fallback chain")

        {:error, error} ->
          Logger.error("Unexpected Ollama validation error", %{error: inspect(error)})
          Logger.info("Continuing without Ollama - inference will use fallback chain")
      end
    catch
      :exit, {:noproc, _} ->
        Logger.warning("Ollama process not running at startup - inference will use fallback chain")
      _, _ ->
        Logger.warning("Ollama not available at startup - inference will use fallback chain")
    end
  end
end
