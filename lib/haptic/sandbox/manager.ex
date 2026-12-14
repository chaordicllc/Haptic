defmodule Haptic.Sandbox.Manager do
  @moduledoc """
  Sandbox management using git worktrees.

  Each agent gets an isolated sandbox workspace created with `git worktree add`.
  This provides:

    - Complete filesystem isolation per agent
    - Separate git branch per sandbox (`haptic/agent-{agent_id}-{timestamp}`)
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

  @doc """
  Creates a sandbox workspace for an agent using git worktree.

  The `repo_path` must be a valid git repository (containing a `.git` directory).

  ## Examples

      iex> Haptic.Sandbox.Manager.create("agent-123", "/path/to/local/repo")
      {:ok, "/tmp/haptic-sandbox/agent-123-1734105600"}

      iex> Haptic.Sandbox.Manager.create("agent-123", "/path/to/repo")
      {:error, "git worktree add failed: ..."}

  """
  @spec create(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def create(agent_id, repo_path) do
      sandbox_base = Path.expand(Application.get_env(:haptic, :sandbox_base_dir, System.tmp_dir() <> "/haptic-sandbox"))
      repo_path = Path.expand(repo_path)
      timestamp = System.os_time(:second)
    sandbox_path = Path.join([sandbox_base, "agent-#{agent_id}-#{timestamp}"])
    branch = "haptic/agent-#{agent_id}-#{timestamp}"

    case System.cmd("git", ["-C", repo_path, "worktree", "add", sandbox_path, "-b", branch]) do
      {_, 0} ->
        {:ok, sandbox_path}

      {err, code} ->
        {:error, "git worktree add failed: #{err} (exit: #{code})"}
    end
  rescue
    _ -> {:error, "Failed to execute git worktree add"}
  end

  @doc """
  Gets the sandbox path for an agent.

  ## Examples

      iex> Haptic.Sandbox.Manager.get_path("agent-123")
      "/tmp/haptic-sandbox/agent-123-1734105600"

  """
  @spec get_path(String.t()) :: String.t()
  def get_path(agent_id) do
    sandbox_base = Path.expand(Application.get_env(:haptic, :sandbox_base_dir, System.tmp_dir() <> "/haptic-sandbox"))
    pattern = Path.join([sandbox_base, "agent-#{agent_id}-*"])

    case Path.wildcard(pattern) do
      [path | _] -> path
      [] -> raise("No sandbox found for agent: #{agent_id}")
    end
  rescue
    _ -> raise("No sandbox found for agent: #{agent_id}")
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
    sandbox_base = Path.expand(Application.get_env(:haptic, :sandbox_base_dir, System.tmp_dir() <> "/haptic-sandbox"))
    sandbox_path = Path.join([sandbox_base, "agent-#{agent_id}-*"])

    case Path.wildcard(sandbox_path) do
      [] ->
        {:error, "No sandbox found for agent: #{agent_id}"}

      [path | _] ->
        case System.cmd("git", ["worktree", "prune"]) do
          {_, 0} ->
            case System.cmd("git", ["worktree", "remove", path]) do
              {_, 0} -> :ok
              {err, _} -> {:error, "git worktree remove failed: #{err}"}
            end

          {err, _} ->
            {:error, "git worktree prune failed: #{err}"}
        end
    end
  rescue
    _ -> {:error, "Failed to execute git worktree remove"}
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

  defp symlink_outside?(path, sandbox_path) do
    case :file.read_link(path) do
      {:ok, target} ->
        absolute_target = if :erlang.is_list(target) and hd(target) == ?/ do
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
