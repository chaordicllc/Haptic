defmodule Haptic.Inference.Cache do
  @table :inference_cache
  @cache_file "inference_cache"
  @default_ttl :timer.hours(1)

  def start_link(_opts \\ []) do
    ensure_table()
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

  def clear do
    ensure_table()
    true = :ets.delete_all_objects(@table)
    :ok
  end

  def cache_key(prompt) do
    :crypto.hash(:sha256, prompt) |> Base.hex_encode32(case: :lower)
  end

  defp ensure_table do
    case :ets.info(@table) do
      :undefined -> :ets.new(@table, [:named_table, :set, :protected])
      _ -> :ok
    end
  end

  defp expired?(timestamp, ttl) do
    now() - timestamp > ttl
  end

  defp now, do: System.system_time(:second)
end