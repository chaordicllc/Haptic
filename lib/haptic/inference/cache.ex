defmodule Haptic.Inference.Cache do
  @table :inference_cache
  @cache_file "inference_cache"

  def start_link(_opts \\ []) do
    {:ok, @table}
  end

  def get(prompt) when is_binary(prompt) do
    key = cache_key(prompt)

    case :ets.lookup(@table, key) do
      [{^key, %{response: response, timestamp: ts, ttl: ttl}}] ->
        if expired?(ts, ttl) do
          :ets.delete(@table, key)
          :miss
        else
          {:ok, response, %{source: :cache, key: key}}
        end

      [] ->
        :miss
    end
  end

  def put(prompt, response) when is_binary(prompt) do
    key = cache_key(prompt)
    entry = %{response: response, timestamp: now(), ttl: @default_ttl}
    :ets.insert(@table, {key, entry})
    {:ok, key}
  end

  def delete(prompt) when is_binary(prompt) do
    key = cache_key(prompt)
    :ets.delete(@table, key)
    :ok
  end

  defp cache_key(prompt) do
    :crypto.hash(:sha256, prompt) |> Base.hex_encode32(case: :lower)
  end

  defp expired?(timestamp, ttl) do
    now() - timestamp > ttl
  end

  defp now, do: System.system_time(:second)
end