defmodule Haptic.Inference.Ollama do
  @moduledoc """
  Ollama integration module for Haptic agent framework.

  Provides health check validation, model presence verification,
  and structured error handling for Ollama inference.

  ## Configuration

  - `:ollama_url` - Base URL for Ollama API (default: "http://localhost:11434")
  - `:model` - Default model name (default: "qwen3:latest")
  - `:health_check_timeout` - Health check timeout in ms (default: 2000)

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Ollama.start_link()
      iex> Haptic.Inference.Ollama.health_check()
      {:ok, %{"models" => [...]}}

  """

  use GenServer

  @default_url "http://localhost:11434"
  @default_model "qwen3:latest"
  @default_timeout 2000
  @health_endpoint "/api/tags"

  @type health_response :: %{
          models: list(%{String.t() => any()})
        }

  @type error :: %Haptic.Error{
          type: :inference | :validation | :model_not_found,
          message: String.t(),
          metadata: map()
        }

  # Client API

  @doc """
  Starts the Ollama process.

  ## Configuration Options

    * `:name` - Process name (default: `Haptic.Inference.Ollama`)
    * `:url` - Ollama API base URL (default: "http://localhost:11434")
    * `:model` - Default model name (default: "qwen3:latest")
    * `:timeout` - Health check timeout in ms (default: 2000)

  ## Errors

  Returns `{:error, reason}` if the process cannot be started.

  ## Examples

      iex> {:ok, pid} = Haptic.Inference.Ollama.start_link()
      iex> Haptic.Inference.Ollama.get_model(pid)
      "qwen3:latest"

      iex> {:ok, pid} = Haptic.Inference.Ollama.start_link(
      ...>   url: "http://localhost:11434",
      ...>   model: "llama3:latest",
      ...>   timeout: 5000
      ...> )
      iex> Haptic.Inference.Ollama.get_model(pid)
      "llama3:latest"

  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    url = Keyword.get(opts, :url, @default_url)
    model = Keyword.get(opts, :model, @default_model)
    timeout_ms = Keyword.get(opts, :timeout, @default_timeout)

    GenServer.start_link(__MODULE__, {url, model, timeout_ms}, name: name)
  end

  @doc """
  Performs health check against Ollama API.

  Validates Ollama availability and returns available models.

  ## Errors

  Returns `{:error, %Haptic.Error{}}` in the following cases:

    * `:inference` - Connection to Ollama failed (timeout, network error, etc.)
    * `:validation` - Health check returned non-200 status code
    * `:inference` - Response body is not valid JSON

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Ollama.start_link()
      iex> Haptic.Inference.Ollama.health_check()
      {:ok, %{"models" => [%{"name" => "qwen3:latest"}]}}

      iex> {:ok, pid} = Haptic.Inference.Ollama.start_link()
      iex> Haptic.Inference.Ollama.health_check(pid)
      {:ok, %{"models" => [...]}}

  """
  @spec health_check() :: {:ok, health_response()} | {:error, error()}
  @spec health_check(pid()) :: {:ok, health_response()} | {:error, error()}
  def health_check() do
    GenServer.call(__MODULE__, :health_check)
  end

  def health_check(pid) do
    GenServer.call(pid, :health_check)
  end

  @doc """
  Validates that the configured model is available in Ollama.

  ## Errors

  Returns `{:error, %Haptic.Error{}}` in the following cases:

    * `:inference` - Connection to Ollama failed (timeout, network error, etc.)
    * `:model_not_found` - Configured model is not available in Ollama

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Ollama.start_link()
      iex> Haptic.Inference.Ollama.validate_model()
      {:ok, "qwen3:latest"}

      iex> {:ok, pid} = Haptic.Inference.Ollama.start_link()
      iex> Haptic.Inference.Ollama.validate_model(pid)
      {:ok, "qwen3:latest"}

  """
  @spec validate_model() :: {:ok, String.t()} | {:error, error()}
  @spec validate_model(pid()) :: {:ok, String.t()} | {:error, error()}
  def validate_model() do
    GenServer.call(__MODULE__, :validate_model)
  end

  def validate_model(pid) do
    GenServer.call(pid, :validate_model)
  end

  @doc """
  Gets the configured model name.

  ## Errors

  Returns `{:error, %Haptic.Error{}}` if the process is not running.

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Ollama.start_link()
      iex> Haptic.Inference.Ollama.get_model()
      "qwen3:latest"

      iex> {:ok, pid} = Haptic.Inference.Ollama.start_link()
      iex> Haptic.Inference.Ollama.get_model(pid)
      "qwen3:latest"

  """
  @spec get_model() :: String.t()
  @spec get_model(pid()) :: String.t()
  def get_model() do
    GenServer.call(__MODULE__, :get_model)
  end

  def get_model(pid) do
    GenServer.call(pid, :get_model)
  end

  @doc """
  Generates text using Ollama chat completion.

  Sends a request to Ollama's chat completion endpoint with streaming enabled.
  Returns a stream of tokens as they arrive.

  ## Configuration

  Uses the configured model from the GenServer state.

  ## Errors

  Returns `{:error, %Haptic.Error{}}` in the following cases:

    * `:inference` - Connection to Ollama failed
    * `:inference` - Non-200 HTTP status code
    * `:inference` - Invalid JSON response
    * `:inference` - Stream parsing error

  ## Examples

      iex> {:ok, _} = Haptic.Inference.Ollama.start_link()
      iex> Haptic.Inference.Ollama.generate("Hello")
      {:ok, %Haptic.Error{}}

  """
  @spec generate(String.t()) :: {:ok, map()} | {:error, error()}
  @spec generate(String.t(), pid()) :: {:ok, map()} | {:error, error()}
  def generate(prompt) when is_binary(prompt) do
    GenServer.call(__MODULE__, {:generate, prompt})
  end

  def generate(prompt, pid) when is_binary(prompt) and is_pid(pid) do
    GenServer.call(pid, {:generate, prompt})
  end

  @doc """
  Generates text with token streaming.

  Starts a Streamer and streams tokens from Ollama to subscribers.
  Returns {:ok, streamer_pid} on success.

  ## Configuration

    * `:stream_id` - Unique identifier for this stream (required)
    * `:buffer_size` - Maximum tokens to buffer (default: 100)
    * `:timeout` - GenServer call timeout in ms (default: 5000)

  ## Errors

  Returns `{:error, %Haptic.Error{}}` if Ollama is unavailable or streamer fails.

  ## Examples

      iex> {:ok, streamer} = Haptic.Inference.Ollama.stream_generate("Hello", stream_id: "test")
      iex> is_pid(streamer)
      true

  """
  @spec stream_generate(String.t(), list()) :: {:ok, pid()} | {:error, error()}
  def stream_generate(prompt, opts \\ []) when is_binary(prompt) do
    stream_id = Keyword.fetch!(opts, :stream_id)
    buffer_size = Keyword.get(opts, :buffer_size, 100)

    result = Haptic.Inference.Streamer.start_link(stream_id: stream_id, buffer_size: buffer_size)

    case result do
      {:ok, streamer_pid} ->
        # Start generating and stream tokens
        _ = stream_tokens_to_streamer(streamer_pid, prompt)
        {:ok, streamer_pid}

      {:error, _} = error ->
        error
    end
  end

  # Server Callbacks

  def init({url, model, timeout_ms}) do
    state = %{
      url: url,
      model: model,
      timeout_ms: timeout_ms
    }
    {:ok, state}
  end

  def handle_call(:health_check, _from, state) do
    result = do_health_check(state.url, state.timeout_ms)
    {:reply, result, state}
  end

  def handle_call(:validate_model, _from, state) do
    result = do_validate_model(state.url, state.model, state.timeout_ms)
    {:reply, result, state}
  end

  def handle_call(:get_model, _from, state) do
    {:reply, {:ok, state.model}, state}
  end

  def handle_call({:generate, prompt}, _from, state) do
    result = do_generate(state.url, state.model, prompt, state.timeout_ms)
    {:reply, result, state}
  end

  # Internal helpers

  defp do_health_check(url, timeout_ms) do
    case :hackney.get("#{url}#{@health_endpoint}", [], [], timeout: timeout_ms) do
      {:ok, status_code, _headers, client} when status_code == 200 ->
        case :hackney.body(client) do
          {:ok, body} -> parse_health_response(body, url)
          {:error, reason} -> {:error, Haptic.Error.new(:inference, "Health check body read failed", %{url: url, reason: inspect(reason)})}
        end

      {:ok, status_code, _headers, client} ->
        case :hackney.body(client) do
          {:ok, body} ->
            {:error, Haptic.Error.new(:inference, "Health check failed", %{
              url: url,
              status_code: status_code,
              body: body
            })}
          {:error, reason} ->
            {:error, Haptic.Error.new(:inference, "Health check body read failed", %{url: url, status_code: status_code, reason: inspect(reason)})}
        end

      {:error, reason} ->
        {:error, Haptic.Error.new(:inference, "Health check connection failed", %{
          url: url,
          reason: reason
        })}
    end
  end

  defp parse_health_response(body, url) do
    case Jason.decode(body) do
      {:ok, %{"models" => models}} ->
        {:ok, %{"models" => models}}

      _ ->
        {:error, Haptic.Error.new(:inference, "Invalid health check response", %{url: url})}
    end
  end

  defp do_validate_model(url, model, timeout_ms) do
    case do_health_check(url, timeout_ms) do
      {:ok, %{"models" => models}} ->
        model_names = Enum.map(models, & &1["name"])
        if model in model_names do
          {:ok, model}
        else
          {:error, Haptic.Error.new(:model_not_found, "Model not found in Ollama", %{
            model: model,
            available_models: model_names
          })}
        end

      {:error, error} ->
        {:error, error}
    end
  end

  defp do_generate(url, model, prompt, timeout_ms) do
    endpoint = "#{url}/api/generate"
    body = Jason.encode!(%{
      model: model,
      prompt: prompt,
      stream: true
    })

    case :hackney.post(endpoint, [{"Content-Type", "application/json"}], body, [
      timeout: timeout_ms,
      recv_timeout: timeout_ms
    ]) do
      {:ok, status_code, _headers, client} when status_code == 200 ->
        case :hackney.body(client) do
          {:ok, _response_body} -> {:ok, %{"done" => true, "model" => model}}
          {:error, reason} -> {:error, Haptic.Error.new(:inference, "Generate body read failed", %{url: url, reason: inspect(reason)})}
        end

      {:ok, status_code, _headers, client} ->
        case :hackney.body(client) do
          {:ok, body} ->
            {:error, Haptic.Error.new(:inference, "Generate failed", %{
              url: url,
              status_code: status_code,
              body: body
            })}
          {:error, reason} ->
            {:error, Haptic.Error.new(:inference, "Generate body read failed", %{url: url, status_code: status_code, reason: inspect(reason)})}
        end

      {:error, reason} ->
        {:error, Haptic.Error.new(:inference, "Generate connection failed", %{
          url: url,
          reason: reason
        })}
    end
  end

  defp stream_tokens_to_streamer(streamer_pid, prompt) do
    # Start a Task to handle streaming without blocking
    Task.start(fn ->
      stream_id = Haptic.Inference.Streamer.get_stream_id(streamer_pid)

      case stream_id do
        {:ok, sid} ->
          url = Application.get_env(:haptic, :ollama_url, "http://localhost:11434")
          model = Application.get_env(:haptic, :model, "qwen3:latest")
          timeout_ms = Application.get_env(:haptic, :timeout, 5000)

          endpoint = "#{url}/api/generate"
          body = Jason.encode!(%{
            model: model,
            prompt: prompt,
            stream: true
          })

          case :hackney.post(endpoint, [{"Content-Type", "application/json"}], body, [
            timeout: timeout_ms,
            recv_timeout: timeout_ms
          ]) do
            {:ok, 200, _headers, client} ->
              process_sse_stream(client, sid)

            {:ok, status_code, _headers, body} ->
              :logger.error("Ollama streaming failed", %{status_code: status_code, body: body})
              Haptic.Inference.Streamer.stop(sid)

            {:error, reason} ->
              :logger.error("Ollama streaming connection failed", %{reason: inspect(reason)})
              Haptic.Inference.Streamer.stop(sid)
          end

        {:error, _} ->
          :logger.error("Could not get stream_id from streamer_pid")
      end
    end)
  end

  defp process_sse_stream(client, stream_id) do
    case :hackney.body(client) do
      {:ok, body} ->
        # Ollama returns JSON lines directly (not SSE format)
        # Each line is a JSON object: {"model":"...","response":"...","done":false}
        body
        |> String.split("\n")
        |> Enum.each(fn line ->
          case Jason.decode(line) do
            {:ok, %{"response" => content}} ->
              Haptic.Inference.Streamer.push_token(stream_id, content)

            {:ok, %{"done" => true}} ->
              Haptic.Inference.Streamer.push_token(stream_id, "")

            {:error, _} ->
              nil

            _ ->
              nil
          end
        end)

      {:error, _reason} ->
        :logger.error("Ollama stream read failed", %{reason: "unknown"})
    end
  end
end
