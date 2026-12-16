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

  # Internal helpers

  defp do_health_check(url, timeout_ms) do
    case :hackney.get("#{url}#{@health_endpoint}", [], [], timeout: timeout_ms) do
      {:ok, status_code, _headers, body} when status_code == 200 ->
        parse_health_response(body, url)

      {:ok, status_code, _headers, body} ->
        {:error, Haptic.Error.new(:inference, "Health check failed", %{
          url: url,
          status_code: status_code,
          body: body
        })}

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
end
