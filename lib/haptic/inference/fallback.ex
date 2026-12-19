defmodule Haptic.Inference.Fallback do
  @moduledoc """
  4-tier fallback chain: cache -> simpler model -> template -> escalation.
  """

  def run(prompt, primary_result) do
    config = Application.get_env(:haptic, :inference, [])

    if Keyword.get(config, :fallback_enabled, false) do
      do_run(prompt, primary_result, config)
    else
      primary_result
    end
  end

  defp do_run(prompt, _primary_result, config) do
    prompt
    |> try_cache()
    |> case do
      {:ok, _response, _meta} = hit -> hit
      _miss -> prompt |> try_fallback_model(config) |> maybe_template(config)
    end
  end

  defp try_cache(prompt) do
    case Haptic.Inference.Cache.get(prompt) do
      {:ok, response, meta} ->
        :logger.info("Fallback cache hit", %{prompt_hash: cache_key_short(prompt)})
        {:ok, response, Map.put(meta, :fallback_step, :cache)}

      :miss ->
        :miss
    end
  end

  defp try_fallback_model(prompt, config) do
    fallback_model = Keyword.get(config, :fallback_model)

    if fallback_model do
      url = Keyword.get(config, :fallback_url, "http://localhost:11434")
      timeout = Keyword.get(config, :fallback_timeout, 2000)

      case call_fallback_model(url, fallback_model, prompt, timeout) do
        {:ok, response} ->
          :logger.info("Fallback model used", %{model: fallback_model})
          {:ok, response, %{source: :fallback_model, fallback_step: :model, model: fallback_model}}

        {:error, reason} ->
          :logger.warning("Fallback model failed", %{model: fallback_model, reason: inspect(reason)})
          :miss
      end
    else
      :miss
    end
  end

  defp call_fallback_model(url, model, prompt, timeout) do
    endpoint = "#{url}/api/generate"
    body = Jason.encode!(%{model: model, prompt: prompt, stream: false})

    case :hackney.post(endpoint, [{"Content-Type", "application/json"}], body, [
           timeout: timeout,
           recv_timeout: timeout
         ]) do
      {:ok, status_code, _headers, client} when status_code == 200 ->
        case :hackney.body(client) do
          {:ok, response_body} ->
            case Jason.decode(response_body) do
              {:ok, %{"response" => text}} -> {:ok, text}
              _ -> {:error, :parse_failed}
            end

          {:error, reason} ->
            {:error, reason}
        end

      {:ok, status_code, _headers, client} ->
        {:ok, body} = :hackney.body(client)
        {:error, %{status_code: status_code, body: body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp maybe_template(:miss, config) do
    config
    |> Keyword.get(:template_enabled, true)
    |> if do
      do_template()
    else
      do_escalation()
    end
  end

  defp maybe_template({:ok, _resp, _meta} = ok, _config), do: ok

  defp do_template do
    response = "I cannot answer this right now. This has been logged for review."
    :logger.info("Fallback template used")
    {:ok, response, %{source: :template, fallback_step: :template}}
  end

  defp do_escalation do
    payload = %{
      prompt: nil,
      failed_attempts: [],
      suggestions: [
        "Try rephrasing the prompt",
        "Check model configuration"
      ]
    }

    :logger.warning("Fallback escalation triggered")
    {:review, payload, %{source: :escalation, fallback_step: :escalation}}
  end

  defp cache_key_short(prompt) do
    (:crypto.hash(:sha256, prompt) |> Base.hex_encode32(case: :lower))
    |> String.slice(0, 8)
  end
end