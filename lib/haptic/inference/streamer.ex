defmodule Haptic.Inference.Streamer do
  @moduledoc """
  Streamer GenServer for token streaming with low latency.

  Each streamer instance handles one inference stream, broadcasting tokens
  to subscribed clients within 100ms per token.

  ## Configuration

    * `:stream_id` - Unique identifier for this stream (required)
    * `:buffer_size` - Maximum tokens to buffer (default: 100)
    * `:timeout` - GenServer call timeout in ms (default: 5000)

  ## Usage

      {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "agent-123")
      Haptic.Inference.Streamer.subscribe("agent-123", self())
      Haptic.Inference.Streamer.push_token("agent-123", "Hello")
      Haptic.Inference.Streamer.push_token("agent-123", " world")

  ## Message Format

  Subscribers receive messages in the format:

      %{token: String.t(), timestamp: integer(), stream_id: String.t()}

  ## Latency

  Target: <100ms per token from arrival to delivery.
  Actual latency depends on client message queue and process scheduling.

  """

  use GenServer

  @default_buffer_size 100
  @default_timeout 5000

  # Client API

  @doc """
  Starts a streamer process.

  ## Configuration

    * `:stream_id` - Unique identifier for this stream (required)
    * `:buffer_size` - Maximum tokens to buffer (default: 100)
    * `:timeout` - GenServer call timeout in ms (default: 5000)

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "agent-123")
      iex> Haptic.Inference.Streamer.get_stream_id(pid)
      {:ok, "agent-123"}

  """
  def start_link(opts) do
    stream_id = Keyword.fetch!(opts, :stream_id)
    buffer_size = Keyword.get(opts, :buffer_size, @default_buffer_size)
    timeout_ms = Keyword.get(opts, :timeout, @default_timeout)

    {:ok, pid} = GenServer.start_link(__MODULE__, {stream_id, buffer_size, timeout_ms})
    Haptic.Inference.StreamRegistry.register(stream_id, pid)
    {:ok, pid}
  end

  @doc """
  Subscribes a client to receive stream tokens.

  Client receives messages in format:
  `%{token: String.t(), timestamp: integer(), stream_id: String.t()}`

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "agent-123")
      iex> Haptic.Inference.Streamer.subscribe("agent-123", self())
      :ok

  """
  def subscribe(stream_id, client_pid) when is_binary(stream_id) and is_pid(client_pid) do
    with_streamer(stream_id, fn pid ->
      GenServer.call(pid, {:subscribe, client_pid})
    end)
  end

  @doc """
  Unsubscribes a client from receiving stream tokens.

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "agent-123")
      iex> Haptic.Inference.Streamer.unsubscribe("agent-123", self())
      :ok

  """
  def unsubscribe(stream_id, client_pid) when is_binary(stream_id) and is_pid(client_pid) do
    with_streamer(stream_id, fn pid ->
      GenServer.call(pid, {:unsubscribe, client_pid})
    end)
  end

  @doc """
  Pushes a token to the stream.

  Tokens are buffered and broadcast to all subscribers.

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "agent-123")
      iex> Haptic.Inference.Streamer.push_token("agent-123", "Hello")
      :ok

  """
  def push_token(stream_id, token) when is_binary(stream_id) and is_binary(token) do
    with_streamer(stream_id, fn pid ->
      GenServer.cast(pid, {:push_token, token})
    end)
  end

  @doc """
  Gets the stream_id for a streamer process.

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "agent-123")
      iex> Haptic.Inference.Streamer.get_stream_id(pid)
      {:ok, "agent-123"}

  """
  @spec get_stream_id(pid()) :: {:ok, String.t()}
  def get_stream_id(pid) when is_pid(pid) do
    GenServer.call(pid, :get_stream_id)
  end

  @doc """
  Gets statistics for a streamer process.

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "agent-123")
      iex> {:ok, stats} = Haptic.Inference.Streamer.stats("agent-123")
      iex> stats.total_tokens
      0

  """
  @spec stats(String.t()) :: {:ok, map()} | {:error, :stream_not_found}
  def stats(stream_id) when is_binary(stream_id) do
    with_streamer(stream_id, fn pid ->
      GenServer.call(pid, :stats)
    end)
  end

  @doc """
  Gets the number of subscribers for a stream.

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "agent-123")
      iex> Haptic.Inference.Streamer.subscriber_count("agent-123")
      0

  """
  @spec subscriber_count(String.t()) :: pos_integer() | {:error, :stream_not_found}
  def subscriber_count(stream_id) when is_binary(stream_id) do
    with_streamer(stream_id, fn pid ->
      GenServer.call(pid, :subscriber_count)
    end)
  end

  @doc """
  Stops a streamer process.

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "agent-123")
      iex> Haptic.Inference.Streamer.stop("agent-123")
      :ok

  """
  def stop(stream_id) when is_binary(stream_id) do
    case Haptic.Inference.StreamRegistry.whereis(stream_id) do
      {:ok, pid} ->
        Haptic.Inference.StreamRegistry.unregister(stream_id)
        try do
          GenServer.stop(pid, :normal, 5000)
        catch
          _, _ -> :ok
        end

      :error ->
        :ok
    end
  end

  # Internal helper for streamer lookup
  defp with_streamer(stream_id, fun) when is_binary(stream_id) and is_function(fun, 1) do
    case Haptic.Inference.StreamRegistry.whereis(stream_id) do
      {:ok, pid} -> fun.(pid)
      :error -> {:error, :stream_not_found}
    end
  end

  # Server Callbacks

  def init({stream_id, buffer_size, timeout_ms}) do
    state = %{
      stream_id: stream_id,
      buffer_size: buffer_size,
      timeout_ms: timeout_ms,
      subscribers: MapSet.new(),
      buffer: [],
      stats: %{
        total_tokens: 0,
        total_subscribers: 0,
        dropped_tokens: 0
      }
    }
    {:ok, state}
  end

  def handle_call({:subscribe, client_pid}, _from, state) do
    new_subscribers = MapSet.put(state.subscribers, client_pid)
    new_stats = Map.update(state.stats, :total_subscribers, 1, &(&1 + 1))
    
    {:reply, :ok, %{state | subscribers: new_subscribers, stats: new_stats}}
  end

  def handle_call({:unsubscribe, client_pid}, _from, state) do
    new_subscribers = MapSet.delete(state.subscribers, client_pid)
    
    {:reply, :ok, %{state | subscribers: new_subscribers}}
  end

  def handle_call(:get_stream_id, _from, state) do
    {:reply, {:ok, state.stream_id}, state}
  end

  def handle_call(:subscriber_count, _from, state) do
    {:reply, MapSet.size(state.subscribers), state}
  end

  def handle_call(:stats, _from, state) do
    {:reply, {:ok, state.stats}, state}
  end

  def push_tool_calls(stream_id, tool_calls) when is_binary(stream_id) do
    with_streamer(stream_id, fn pid ->
      GenServer.cast(pid, {:push_tool_calls, tool_calls})
    end)
  end

  def push_error(stream_id, reason) when is_binary(stream_id) do
    with_streamer(stream_id, fn pid ->
      GenServer.cast(pid, {:push_error, reason})
    end)
  end

  def handle_cast({:push_tool_calls, tool_calls}, state) do
    broadcast_to_subscribers(state.subscribers, %{tool_calls: tool_calls, stream_id: state.stream_id})
    {:noreply, state}
  end

  def handle_cast({:push_error, reason}, state) do
    broadcast_to_subscribers(state.subscribers, %{stream_error: reason, stream_id: state.stream_id})
    {:noreply, state}
  end

  def handle_cast({:push_token, token}, state) do
    timestamp = System.monotonic_time(:millisecond)
    message = %{token: token, timestamp: timestamp, stream_id: state.stream_id}
    
    new_buffer = add_to_buffer(state.buffer, message, state.buffer_size)
    
    broadcast_to_subscribers(state.subscribers, message)
    
    new_stats = Map.update(state.stats, :total_tokens, 1, &(&1 + 1))
    
    {:noreply, %{state | buffer: new_buffer, stats: new_stats}}
  end

  def handle_info({:DOWN, _ref, :process, client_pid, _reason}, state) do
    new_subscribers = MapSet.delete(state.subscribers, client_pid)
    {:noreply, %{state | subscribers: new_subscribers}}
  end

  # Internal helpers

  defp add_to_buffer(buffer, message, max_size) do
    [message | buffer] |> Enum.take(-max_size)
  end

  defp broadcast_to_subscribers(subscribers, message) do
    Enum.each(subscribers, fn pid ->
      send(pid, message)
    end)
  end
end
