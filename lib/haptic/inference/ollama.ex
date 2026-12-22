defmodule Haptic.Inference.Ollama do
  use GenServer
  require Logger

  @default_url "http://localhost:11434"
  @default_timeout 120_000
  @health_endpoint "/api/tags"
  @show_endpoint "/api/show"

  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    url = Keyword.get(opts, :url, @default_url)
    default_model = Haptic.Config.get(:default_model, "mistral:7b")
    model = Keyword.get(opts, :model, default_model)
    timeout_ms = Keyword.get(opts, :timeout, @default_timeout)

    GenServer.start_link(__MODULE__, {url, model, timeout_ms}, name: name)
  end

  def health_check() do
    GenServer.call(__MODULE__, :health_check)
  end

  def health_check(pid) do
    GenServer.call(pid, :health_check)
  end

  def validate_model() do
    GenServer.call(__MODULE__, :validate_model)
  end

  def validate_model(pid) do
    GenServer.call(pid, :validate_model)
  end

  def get_model() do
    GenServer.call(__MODULE__, :get_model)
  end

  def get_model(pid) do
    GenServer.call(pid, :get_model)
  end

  def get_model_info() do
    GenServer.call(__MODULE__, :get_model_info)
  end

  def get_model_info(pid) do
    GenServer.call(pid, :get_model_info)
  end

  def chat(messages) when is_list(messages) do
    GenServer.call(__MODULE__, {:chat, messages})
  end

  def chat(messages, pid) when is_list(messages) and is_pid(pid) do
    GenServer.call(pid, {:chat, messages})
  end

  def stream_chat(messages, opts \\ []) when is_list(messages) do
    stream_id = Keyword.fetch!(opts, :stream_id)
    buffer_size = Keyword.get(opts, :buffer_size, 100)

    {:ok, streamer_pid} = Haptic.Inference.Streamer.start_link(stream_id: stream_id, buffer_size: buffer_size)

    GenServer.cast(__MODULE__, {:stream_chat, streamer_pid, messages})
    {:ok, streamer_pid}
  end

  def stream_chat(pid, messages, opts) when is_pid(pid) and is_list(messages) do
    stream_id = Keyword.fetch!(opts, :stream_id)
    buffer_size = Keyword.get(opts, :buffer_size, 100)

    {:ok, streamer_pid} = Haptic.Inference.Streamer.start_link(stream_id: stream_id, buffer_size: buffer_size)

    GenServer.cast(pid, {:stream_chat, streamer_pid, messages})
    {:ok, streamer_pid}
  end

  def init({url, model, timeout_ms}) do
    state = %{url: url, model: model, timeout_ms: timeout_ms}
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

  def handle_call(:get_model_info, _from, state) do
    result = do_show_model(state.url, state.model, state.timeout_ms)
    {:reply, result, state}
  end

  def handle_call({:chat, messages}, _from, state) do
    result = do_chat(state.url, state.model, messages, state.timeout_ms)
    {:reply, Haptic.Inference.Fallback.run(inspect(messages), result), state}
  end

  def handle_cast({:stream_chat, streamer_pid, messages}, state) do
    stream_chat_to_streamer(streamer_pid, messages, state)
    {:noreply, state}
  end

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
            {:error, Haptic.Error.new(:inference, "Health check failed", %{url: url, status_code: status_code, body: body})}
          {:error, reason} ->
            {:error, Haptic.Error.new(:inference, "Health check body read failed", %{url: url, status_code: status_code, reason: inspect(reason)})}
        end

      {:error, reason} ->
        {:error, Haptic.Error.new(:inference, "Health check connection failed", %{url: url, reason: reason})}
    end
  end

  defp parse_health_response(body, url) do
    case Jason.decode(body) do
      {:ok, %{"models" => models}} -> {:ok, %{"models" => models}}
      _ -> {:error, Haptic.Error.new(:inference, "Invalid health check response", %{url: url})}
    end
  end

  defp do_validate_model(url, model, timeout_ms) do
    case do_health_check(url, timeout_ms) do
      {:ok, %{"models" => models}} ->
        model_names = Enum.map(models, & &1["name"])
        if model in model_names do
          {:ok, model}
        else
          {:error, Haptic.Error.new(:model_not_found, "Model not found in Ollama", %{model: model, available_models: model_names})}
        end

      {:error, error} -> {:error, error}
    end
  end

  defp do_show_model(url, model, timeout_ms) do
    endpoint = "#{url}#{@show_endpoint}"
    body = Jason.encode!(%{model: model})

    case :hackney.post(endpoint, [{"Content-Type", "application/json"}], body, [timeout: timeout_ms, recv_timeout: timeout_ms]) do
      {:ok, status_code, _headers, client} when status_code == 200 ->
        case :hackney.body(client) do
          {:ok, response_body} ->
            case Jason.decode(response_body) do
              {:ok, data} ->
                info = extract_model_info(data)
                {:ok, info}

              {:error, _} ->
                {:error, Haptic.Error.new(:inference, "Failed to parse model info response", %{url: url})}
            end

          {:error, reason} ->
            {:error, Haptic.Error.new(:inference, "Model info body read failed", %{url: url, reason: inspect(reason)})}
        end

      {:ok, status_code, _headers, _} ->
        {:error, Haptic.Error.new(:inference, "Model info request failed", %{url: url, status_code: status_code})}

      {:error, reason} ->
        {:error, Haptic.Error.new(:inference, "Model info connection failed", %{url: url, reason: reason})}
    end
  end

  defp extract_model_info(data) do
    context_length =
      case data do
        %{"modelfile" => modelfile} ->
          case Regex.run(~r/num_ctx\s+(\d+)/, modelfile, capture: :all_but_first) do
            [num] -> String.to_integer(num)
            nil ->
              case Regex.run(~r/context_length\s+(\d+)/, modelfile, capture: :all_but_first) do
                [num] -> String.to_integer(num)
                nil -> nil
              end
          end

        _ -> nil
      end

    %{
      model: data["model"] || data["modelfile"] && "unknown",
      context_length: context_length,
      parameters: data["parameters"]
    }
  end

  defp chat_options do
    %{
      temperature: Application.get_env(:haptic, :temperature, 0.1),
      top_p: Application.get_env(:haptic, :top_p, 0.9),
      top_k: Application.get_env(:haptic, :top_k, 20),
      stop: ["\n[/bash]", "\n[/ask]", "\n[/done]", "[/tool]", "[/ask]", "[/done]"]
    }
  end

  defp do_chat(url, model, messages, timeout_ms) do
    endpoint = "#{url}/api/chat"
    body = Jason.encode!(%{model: model, messages: messages, stream: false, options: chat_options()})

    case :hackney.post(endpoint, [{"Content-Type", "application/json"}], body, [timeout: timeout_ms, recv_timeout: timeout_ms]) do
      {:ok, status_code, _headers, client} when status_code == 200 ->
        case :hackney.body(client) do
          {:ok, response_body} ->
            case Jason.decode(response_body) do
              {:ok, %{"message" => %{"content" => text}}} -> {:ok, %{"done" => true, "model" => model, "response" => text}}
              {:ok, other} -> {:ok, Map.put(other, "model", model)}
              {:error, _} -> {:error, Haptic.Error.new(:inference, "Failed to parse /api/chat response", %{url: url})}
            end
          {:error, reason} -> {:error, Haptic.Error.new(:inference, "Chat body read failed", %{url: url, reason: inspect(reason)})}
        end

      {:ok, status_code, _headers, client} ->
        case :hackney.body(client) do
          {:ok, body} -> {:error, Haptic.Error.new(:inference, "Chat failed", %{url: url, status_code: status_code, body: body})}
          {:error, reason} -> {:error, Haptic.Error.new(:inference, "Chat body read failed", %{url: url, status_code: status_code, reason: inspect(reason)})}
        end

      {:error, reason} ->
        {:error, Haptic.Error.new(:inference, "Chat connection failed", %{url: url, reason: reason})}
    end
  end

  defp stream_chat_to_streamer(streamer_pid, messages, state) do
    Task.start(fn ->
      stream_id = Haptic.Inference.Streamer.get_stream_id(streamer_pid)

      case stream_id do
        {:ok, sid} ->
          endpoint = "#{state.url}/api/chat"
          body = Jason.encode!(%{model: state.model, messages: messages, stream: true, options: chat_options()})

          case :hackney.post(endpoint, [{"Content-Type", "application/json"}], body, [timeout: state.timeout_ms, recv_timeout: state.timeout_ms]) do
            {:ok, status_code, _headers, client} when status_code == 200 ->
              case :hackney.body(client) do
                {:ok, response_body} -> process_ndjson_body(response_body, sid)
                {:error, reason} ->
                  Logger.error("Ollama streaming body read failed", %{reason: inspect(reason)})
                  Haptic.Inference.Streamer.stop(sid)
              end

            {:ok, status_code, _headers, _client} ->
              Logger.error("Ollama streaming request failed", %{status_code: status_code})
              Haptic.Inference.Streamer.push_error(sid, "HTTP #{status_code}")
              Haptic.Inference.Streamer.stop(sid)

            {:error, reason} ->
              Logger.error("Ollama streaming connection failed", %{reason: inspect(reason)})
              Haptic.Inference.Streamer.push_error(sid, "connection failed: #{inspect(reason)}")
              Haptic.Inference.Streamer.stop(sid)
          end

        {:error, _} ->
          Logger.error("Could not get stream_id from streamer_pid")
      end
    end)
  end

  @doc false
  def process_ndjson_body(response_body, stream_id) do
    response_body
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(&1 != ""))
    |> Enum.each(fn line ->
      case Jason.decode(line) do
        {:ok, %{"message" => %{"content" => content}}} ->
          Haptic.Inference.Streamer.push_token(stream_id, content)

        {:ok, %{"done" => true}} ->
          Haptic.Inference.Streamer.push_token(stream_id, "")

        {:error, _} ->
          :ok
      end
    end)
  end
end