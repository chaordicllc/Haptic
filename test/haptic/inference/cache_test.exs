defmodule Haptic.Inference.CacheTest do
  use ExUnit.Case

  alias Haptic.Inference.Cache

  setup do
    Cache.clear()
    :ok
  end

  describe "start_link/1" do
    test "returns {:ok, table}" do
      assert {:ok, :inference_cache} = Cache.start_link()
    end
  end

  describe "put/2" do
    test "stores a response by prompt" do
      assert {:ok, key} = Cache.put("hello", "world")
      assert is_binary(key)
    end

    test "returns the same key for the same prompt" do
      {:ok, key1} = Cache.put("hello", "world")
      {:ok, key2} = Cache.put("hello", "again")
      assert key1 == key2
    end
  end

  describe "get/1" do
    test "returns :miss for uncached prompt" do
      assert Cache.get("unknown") == :miss
    end

    test "returns cached response" do
      Cache.put("hello", "world")
      assert {:ok, "world", meta} = Cache.get("hello")
      assert meta.source == :cache
      assert is_binary(meta.key)
    end

    test "returns :miss for expired entries" do
      Cache.put("hello", "world")
      :ets.insert(:inference_cache, {Cache.cache_key("hello"), %{response: "old", timestamp: 0, ttl: 60}})
      assert Cache.get("hello") == :miss
    end
  end

  describe "delete/1" do
    test "removes a cached entry" do
      Cache.put("hello", "world")
      assert :ok = Cache.delete("hello")
      assert Cache.get("hello") == :miss
    end

    test "is idempotent" do
      assert :ok = Cache.delete("never-existed")
    end
  end
end