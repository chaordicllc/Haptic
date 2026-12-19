defmodule Haptic.Inference.Cache do
  @table :inference_cache
  @cache_dir "priv"
  @cache_file "inference_cache"
  @default_ttl :timer.hours(1)

  def start_link(_opts \\ []) do
    table =
      if :ets.info(@table) == :undefined do
        load_or_create_table()
      else
        @table
      end

    {:ok, table}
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
    persist_async()
    {:ok, key}
  end

  def delete(prompt) when is_binary(prompt) do
    key = cache_key(prompt)
    :ets.delete(@table, key)
    persist_async()
    :ok
  end

  def child_spec(opts) do
    %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent
    }
  end

  defp cache_key(prompt) do
    :crypto.hash(:sha256, prompt) |> Base.hex_encode32(case: :lower)
  end

  defp expired?(timestamp, ttl) do
    now() - timestamp > ttl
  end

  defp now, do: System.system_time(:second)

  defp load_or_create_table do
    path = Path.join(@cache_dir, @cache_file)

    if File.exists?(path) do
      try do
        :ets.file2tab(String.to_charlist(path))
      rescue
        _ -> :ets.new(@table, [:named_table, :set, :protected, :public])
      end
    else
      :ets.new(@table, [:named_table, :set, :protected, :public])
    end
  end

  defp persist_async do
    Task.start(fn ->
      path = Path.join(@cache_dir, @cache_file)
      :ets.tab2file(@table, String.to_charlist(path))
    end)
  end
end