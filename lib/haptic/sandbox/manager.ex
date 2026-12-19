defmodule Haptic.Sandbox.Manager do
  @moduledoc """
  Sandbox management using git worktrees.

  Each agent gets an isolated sandbox workspace created with `git worktree add`.
  This provides:

    - Complete filesystem isolation per agent
    - Separate git branch per sandbox (`haptic/agent-{agent_id}--{timestamp}`)
    - Easy cleanup with `git worktree remove`
    - Atomic sandbox lifecycle management

  ## Examples

      # Create a sandbox for agent
      {:ok, path} = Haptic.Sandbox.Manager.create("agent-1", "/path/to/local/repo")

      # Get sandbox path
      path = Haptic.Sandbox.Manager.get_path("agent-1")

      # Delete sandbox
      :ok = Haptic.Sandbox.Manager.delete("agent-1")

  """

  use GenServer
  require Logger

  @type sandbox_info :: %{
          path: String.t(),
          branch: String.t(),
          repo: String.t(),
          created_at: non_neg_integer(),
          rules: map()
        }

  @type state :: %{sandboxes: %{String.t() => sandbox_info()}}

  # Client API

  @doc """
  Starts the Sandbox Manager GenServer.

  ## Examples

      {:ok, pid} = Haptic.Sandbox.Manager.start_link([])

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, [], name: name)
  end

  @doc """
  Creates a sandbox workspace for an agent using git worktree.

  The `repo_path` must be a valid git repository (containing a `.git` directory).

  ## Examples

      iex> Haptic.Sandbox.Manager.create("agent-123", "/path/to/local/repo")
      {:ok, "/tmp/haptic-sandbox/agent-123--1734105600"}

      iex> Haptic.Sandbox.Manager.create("agent-123", "/path/to/repo")
      {:error, "git worktree add failed: ..."}

  """
  @spec create(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def create(agent_id, repo_path) do
    GenServer.call(__MODULE__, {:create, agent_id, repo_path}, :infinity)
  end

  @doc """
  Gets the sandbox path for an agent.

  ## Examples

      iex> Haptic.Sandbox.Manager.get_path("agent-123")
      "/tmp/haptic-sandbox/agent-123--1734105600"

  """
  @spec get_path(String.t()) :: String.t() | {:error, String.t()}
  def get_path(agent_id) do
    GenServer.call(__MODULE__, {:get_path, agent_id})
  end

  @doc """
  Gets the full sandbox info for an agent, including metadata.

  ## Examples

      iex> Haptic.Sandbox.Manager.get_sandbox_info("agent-123")
      {:ok, %{agent_id: "agent-123", path: "/tmp/...", branch: "...", created_at: 123, rules: %{}}}

  """
  @spec get_sandbox_info(String.t()) :: {:ok, map()} | {:error, String.t()}
  def get_sandbox_info(agent_id) do
    GenServer.call(__MODULE__, {:get_sandbox_info, agent_id})
  end

  @doc """
  Deletes a sandbox workspace.

  ## Examples

      iex> Haptic.Sandbox.Manager.delete("agent-123")
      :ok

      iex> Haptic.Sandbox.Manager.delete("agent-123")
      {:error, "git worktree remove failed: ..."}

  """
  @spec delete(String.t()) :: :ok | {:error, String.t()}
  def delete(agent_id) do
    GenServer.call(__MODULE__, {:delete, agent_id})
  end

  @doc """
  Lists all active sandboxes.

  ## Examples

      iex> Haptic.Sandbox.Manager.list()
      [%{agent_id: "agent-123", path: "/tmp/haptic-sandbox/agent-123--1734105600", branch: "haptic/agent-123--1734105600"}]

  """
  @spec list() :: [map()]
  def list do
    GenServer.call(__MODULE__, :list)
  end

  @doc """
  Validates that a path is within the sandbox workspace.

  ## Examples

      iex> Haptic.Sandbox.Manager.valid_path?("/sandbox/agent/file.txt", "/sandbox/agent")
      true

      iex> Haptic.Sandbox.Manager.valid_path?("/outside/file.txt", "/sandbox/agent")
      false

      iex> Haptic.Sandbox.Manager.valid_path?("", "/sandbox/agent")
      false

      iex> Haptic.Sandbox.Manager.valid_path?(nil, "/sandbox/agent")
      false

  """
  @spec valid_path?(String.t(), String.t()) :: boolean()
  def valid_path?(path, _sandbox_path) when not is_binary(path), do: false

  def valid_path?(path, "") when is_binary(path), do: false

  def valid_path?(path, _sandbox_path) when path == "", do: false

  def valid_path?(path, sandbox_path) do
    sandbox_path = String.trim_trailing(sandbox_path, "/")

    with true <- String.starts_with?(path, sandbox_path <> "/") or path == sandbox_path,
         false <- String.contains?(path, ~w(../)),
         expanded = Path.expand(path, "/"),
         true <- not symlink_outside?(expanded, sandbox_path),
         true <- String.starts_with?(expanded, sandbox_path <> "/") or expanded == sandbox_path do
      true
    else
      _ -> false
    end
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    {:ok, %{sandboxes: %{}}}
  end

  @impl true
  def handle_call({:create, agent_id, repo_path}, _from, state) do
    case do_create(agent_id, repo_path) do
      {:ok, sandbox_path, branch, timestamp, rules} ->
        info = %{
          path: sandbox_path,
          branch: branch,
          repo: repo_path,
          created_at: timestamp,
          rules: rules
        }
        new_sandboxes = Map.put(state.sandboxes, agent_id, info)
        {:reply, {:ok, sandbox_path}, %{state | sandboxes: new_sandboxes}}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get_path, agent_id}, _from, state) do
    case state.sandboxes[agent_id] do
      nil ->
        case find_sandbox_on_disk(agent_id) do
          {:ok, path, branch, timestamp} ->
            info = %{path: path, branch: branch, repo: "unknown", created_at: timestamp, rules: Haptic.Sandbox.Rules.new() |> Map.from_struct()}
            new_sandboxes = Map.put(state.sandboxes, agent_id, info)
            {:reply, path, %{state | sandboxes: new_sandboxes}}

          {:error, _} ->
            {:reply, {:error, "No sandbox found for agent: #{agent_id}"}, state}
        end

      info ->
        {:reply, info.path, state}
    end
  end

  @impl true
  def handle_call({:delete, agent_id}, _from, state) do
    case state.sandboxes[agent_id] do
      nil ->
        case find_sandbox_on_disk(agent_id) do
          {:ok, path, _branch, _timestamp} ->
            case do_delete(path) do
              :ok -> {:reply, :ok, state}
              error -> {:reply, error, state}
            end

          {:error, _} ->
            {:reply, {:error, "No sandbox found for agent: #{agent_id}"}, state}
        end

      info ->
        case do_delete(info.path) do
          :ok ->
            new_sandboxes = Map.delete(state.sandboxes, agent_id)
            {:reply, :ok, %{state | sandboxes: new_sandboxes}}

          error ->
            {:reply, error, state}
        end
    end
  end

  @impl true
  def handle_call(:list, _from, state) do
    entries =
      Enum.map(state.sandboxes, fn {agent_id, info} ->
        Map.merge(%{agent_id: agent_id}, info)
      end)

    {:reply, entries, state}
  end

  @impl true
  def handle_call({:get_sandbox_info, agent_id}, _from, state) do
    case state.sandboxes[agent_id] do
      nil -> {:reply, {:error, "No sandbox found for agent: #{agent_id}"}, state}
      info -> {:reply, {:ok, Map.put(info, :agent_id, agent_id)}, state}
    end
  end

  # Private helpers

  defp do_create(agent_id, repo_path) do
    sandbox_base =
      Path.expand(
        Application.get_env(:haptic, :sandbox_base_dir, System.tmp_dir() <> "/haptic-sandbox")
      )

    timestamp = System.os_time(:second)
    safe_id = sanitize_agent_id(agent_id)
    sandbox_path = Path.join([sandbox_base, "agent-#{safe_id}--#{timestamp}"])
    branch = "haptic/agent-#{safe_id}--#{timestamp}"

    case resolve_repo_path(repo_path, agent_id, sandbox_base) do
      {:ok, actual_repo} ->
        case System.cmd("git", ["-C", actual_repo, "worktree", "add", sandbox_path, "-b", branch]) do
          {_, 0} ->
            rules =
              Application.get_env(:haptic, :sandbox_rules, [])
              |> Haptic.Sandbox.Rules.new()
              |> Map.from_struct()

            {:ok, sandbox_path, branch, timestamp, rules}

          {err, code} ->
            cleanup_partial(sandbox_path, actual_repo)
            {:error, "git worktree add failed: #{err} (exit: #{code})"}
        end

      {:error, msg} ->
        {:error, msg}
    end
  rescue
    e -> {:error, "Failed to create sandbox: #{inspect(e)}"}
  end

  defp resolve_repo_path(repo_url, agent_id, sandbox_base) do
    cond do
      String.starts_with?(repo_url, "git@") or String.starts_with?(repo_url, "https://") ->
        bare_path = Path.join([sandbox_base, "remotes", sanitize_agent_id(agent_id)])

        case System.cmd("git", ["clone", "--bare", repo_url, bare_path]) do
          {_, 0} ->
            {:ok, bare_path}

          {err, code} ->
            {:error, "git clone --bare failed: #{err} (exit: #{code})"}
        end

      true ->
        {:ok, Path.expand(repo_url)}
    end
  end

  defp cleanup_partial(sandbox_path, repo_path) do
    cleanup_bare(repo_path)

    if File.dir?(sandbox_path) do
      Logger.warning("Removing partial worktree after failed creation: #{sandbox_path}")

      case File.rm_rf(sandbox_path) do
        :ok -> :ok
        {:error, reason} -> Logger.warning("Failed to remove partial worktree: #{reason}")
      end
    end
  end

  defp cleanup_bare(bare_path) do
    if bare_path && String.contains?(bare_path, "remotes") && File.dir?(bare_path) do
      File.rm_rf!(bare_path)
    end
  end

  defp do_delete(sandbox_path) do
    case System.cmd("git", ["worktree", "remove", sandbox_path]) do
      {_, 0} ->
        System.cmd("git", ["worktree", "prune"])
        :ok

      {err, _} ->
        {:error, "git worktree remove failed: #{err}"}
    end
  rescue
    _ -> {:error, "Failed to execute git worktree remove"}
  end

  defp find_sandbox_on_disk(agent_id) do
    sandbox_base =
      Path.expand(
        Application.get_env(:haptic, :sandbox_base_dir, System.tmp_dir() <> "/haptic-sandbox")
      )

    safe_id = sanitize_agent_id(agent_id)
    pattern = Path.join([sandbox_base, "agent-#{safe_id}--*"])

    case Path.wildcard(pattern) do
      [path | _] ->
        timestamp = extract_timestamp(path)
        branch = "haptic/agent-#{safe_id}--#{timestamp}"
        {:ok, path, branch, timestamp}

      [] ->
        {:error, :not_found}
    end
  end

  defp sanitize_agent_id(id) do
    String.replace(id, ~r/[^a-zA-Z0-9_.-]/, "_")
  end

  defp extract_timestamp(path) do
    parts = String.split(path, "--")
    ts = List.last(parts)

    case Integer.parse(ts) do
      {num, _} -> num
      :error -> 0
    end
  end

  defp symlink_outside?(path, sandbox_path) do
    case :file.read_link(path) do
      {:ok, target} ->
        absolute_target =
          if :erlang.is_list(target) and hd(target) == ?/ do
            target
          else
            Path.join(Path.dirname(path), target)
          end

        expanded = Path.expand(absolute_target)
        not String.starts_with?(expanded, sandbox_path <> "/") and expanded != sandbox_path

      {:error, :einval} ->
        false

      _ ->
        false
    end
  end
end