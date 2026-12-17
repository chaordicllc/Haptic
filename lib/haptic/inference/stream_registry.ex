defmodule Haptic.Inference.StreamRegistry do
  @moduledoc """
  Registry for stream processes.

  Manages registration and lookup of stream processes by stream_id.
  Used by `Haptic.Inference.Streamer` to enable named process access.

  ## Usage

      iex> {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "agent-123")
      iex> Haptic.Inference.Streamer.start_link(stream_id: "agent-456")
      iex> Haptic.Inference.StreamRegistry.whereis("agent-123")
      {:ok, #PID<0.123.0>}

  """

  @doc """
  Starts the stream registry process.

  ## Examples

      iex> {:ok, _} = Haptic.Inference.StreamRegistry.start_link([])

  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts) do
    registry_opts = [
      name: __MODULE__,
      keys: :unique,
      documents: __MODULE__
    ]
    Registry.start_link(registry_opts ++ opts)
  end

  @doc """
  Looks up a stream process by stream_id.

  Returns `{:ok, pid}` if found, `:error` otherwise.

  ## Examples

      iex> Haptic.Inference.StreamRegistry.whereis("agent-123")
      {:ok, #PID<0.123.0>}

      iex> Haptic.Inference.StreamRegistry.whereis("nonexistent")
      :error

  """
  def whereis(stream_id) do
    case Registry.lookup(__MODULE__, stream_id) do
      [{_caller_pid, streamer_pid}] -> {:ok, streamer_pid}
      [] -> :error
    end
  end

  @doc """
  Registers a stream process.

  ## Examples

      iex> Haptic.Inference.StreamRegistry.register("agent-123", self())
      :ok

  """
  def register(stream_id, pid) when is_binary(stream_id) and is_pid(pid) do
    Registry.register(__MODULE__, stream_id, pid)
  end

  @doc """
  Unregisters a stream process.

  ## Examples

      iex> Haptic.Inference.StreamRegistry.unregister("agent-123")
      :ok

  """
  def unregister(stream_id) when is_binary(stream_id) do
    Registry.unregister(__MODULE__, stream_id)
  end
end
