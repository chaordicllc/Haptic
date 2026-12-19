defmodule Haptic.Sandbox.Lock do
  @moduledoc """
  File-system based lock manager with exponential backoff retry and stale-lock recovery.

  Lock files are stored at `{sandbox_path}/.lock/{agent_id}.lock` with JSON content:
  `%{agent_id, created_at, ttl_seconds}`. The lock is per-sandbox: any existing
  lock file (for any agent) prevents a new acquisition.

  ## Examples

      iex> Haptic.Sandbox.Lock.acquire("/tmp/sandbox", "agent-1")
      :ok

      iex> Haptic.Sandbox.Lock.release("/tmp/sandbox", "agent-1")
      :ok

  """

  @default_base_delay_ms 50
  @default_multiplier 2.0
  @default_max_retries 6
  @default_ttl_seconds 60

  @doc """
  Acquires a lock for the given agent on the sandbox path.

  Returns `:ok` on success, `{:error, :locked}` if another agent holds the lock,
  or `{:error, :timeout}` after exhausting retries.

  ## Options

    - `:base_delay_ms` - Initial delay in milliseconds (default: 50)
    - `:multiplier` - Backoff multiplier (default: 2.0)
    - `:max_retries` - Maximum number of retries (default: 6)
    - `:ttl_seconds` - Lock TTL in seconds (default: 60)

  """
  @spec acquire(String.t(), String.t() | integer(), keyword()) :: :ok | {:error, :locked} | {:error, :timeout}
  def acquire(sandbox_path, agent_id, opts \\ []) do
    base_delay_ms = opts[:base_delay_ms] || @default_base_delay_ms
    multiplier = opts[:multiplier] || @default_multiplier
    max_retries = opts[:max_retries] || @default_max_retries
    ttl_seconds = opts[:ttl_seconds] || @default_ttl_seconds

    try_acquire(sandbox_path, agent_id, ttl_seconds, base_delay_ms, multiplier, max_retries, 0)
  end

  @doc """
  Same as `acquire/3` but raises on failure.

  ## Examples

      iex> Haptic.Sandbox.Lock.acquire!("/tmp/sandbox", "agent-1")
      :ok

  """
  @spec acquire!(String.t(), String.t() | integer(), keyword()) :: :ok
  def acquire!(sandbox_path, agent_id, opts \\ []) do
    case acquire(sandbox_path, agent_id, opts) do
      :ok -> :ok
      {:error, reason} -> raise "Lock acquisition failed: #{reason}"
    end
  end

  @doc """
  Releases a lock held by the agent on the sandbox path.

  Idempotent — returns `:ok` even if the lock file does not exist.
  """
  @spec release(String.t(), String.t() | integer()) :: :ok
  def release(sandbox_path, agent_id) do
    lock_file = lock_path(sandbox_path, agent_id)
    File.rm(lock_file)
    :ok
  end

  # Private helpers

  defp lock_path(sandbox_path, agent_id) do
    Path.join([sandbox_path, ".lock", "#{agent_id}.lock"])
  end

  defp write_lock(sandbox_path, agent_id, ttl_seconds) do
    lock_file = lock_path(sandbox_path, agent_id)

    lock_data = %{
      agent_id: to_string(agent_id),
      created_at: System.os_time(:second),
      ttl_seconds: ttl_seconds
    }

    case Jason.encode(lock_data) do
      {:ok, json} ->
        File.mkdir_p!(Path.dirname(lock_file))
        File.write!(lock_file, json)
        :ok

      {:error, _} ->
        {:error, :locked}
    end
  end

  defp read_lock_data(path) do
    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> data
          {:error, _} -> nil
        end

      {:error, _} ->
        nil
    end
  end

  defp any_valid_lock?(lock_dir, now) do
    case File.ls(lock_dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".lock"))
        |> Enum.reduce(false, fn file, found_valid ->
           if found_valid do
             true
           else
             path = Path.join(lock_dir, file)

             case read_lock_data(path) do
               %{"created_at" => created_at, "ttl_seconds" => ttl}
                 when now - created_at < ttl ->
                 true

               _ ->
                 File.rm(path)
                 false
             end
           end
         end)

      {:error, _} ->
        false
    end
  end

  defp try_acquire(sandbox_path, agent_id, ttl, base_delay, multiplier, max_retries, attempt) do
    lock_dir = Path.join(sandbox_path, ".lock")
    File.mkdir_p!(lock_dir)
    our_lock_file = lock_path(sandbox_path, agent_id)
    now = System.os_time(:second)

    case read_lock_data(our_lock_file) do
      %{"created_at" => created_at, "ttl_seconds" => stored_ttl, "agent_id" => holder} ->
        if holder == to_string(agent_id) and now - created_at < stored_ttl do
          :ok
        else
          write_lock(sandbox_path, agent_id, ttl)
        end

      nil ->
        if any_valid_lock?(lock_dir, now) do
          if attempt < max_retries do
            delay = round(base_delay * :math.pow(multiplier, attempt))
            Process.sleep(delay)
            try_acquire(sandbox_path, agent_id, ttl, base_delay, multiplier, max_retries, attempt + 1)
          else
            if max_retries == 0 do
              {:error, :locked}
            else
              {:error, :timeout}
            end
          end
        else
          write_lock(sandbox_path, agent_id, ttl)
        end
    end
  end
end