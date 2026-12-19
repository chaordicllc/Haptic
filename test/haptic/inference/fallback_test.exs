defmodule Haptic.Inference.FallbackTest do
  use ExUnit.Case

  alias Haptic.Inference.{Cache, Fallback}

  setup do
    Cache.clear()
    Application.put_env(:haptic, :inference, fallback_enabled: true, fallback_model: nil, template_enabled: true)
    on_exit(fn -> Application.delete_env(:haptic, :inference) end)
    :ok
  end

  describe "run/2 with fallback disabled" do
    setup do
      Application.put_env(:haptic, :inference, fallback_enabled: false)
      :ok
    end

    test "returns primary result unchanged" do
      assert Fallback.run("prompt", :ok) == :ok
    end
  end

  describe "run/2 — cache tier" do
    test "returns hit when cache has a response" do
      Cache.put("hello", "cached response")
      {:ok, response, meta} = Fallback.run("hello", {:error, :test_failure})
      assert response == "cached response"
      assert meta.fallback_step == :cache
    end

    test "falls through to template when cache misses" do
      {:ok, response, meta} = Fallback.run("unknown", {:error, :test_failure})
      assert meta.fallback_step == :template
      assert String.contains?(response, "cannot answer")
    end
  end

  describe "run/2 — fallback model tier" do
    test "falls through to template when no fallback model configured" do
      {:ok, _response, meta} = Fallback.run("prompt", {:error, :test_failure})
      assert meta.fallback_step == :template
    end

    test "attempts fallback model and falls through on connection error" do
      Application.put_env(:haptic, :inference,
        fallback_enabled: true,
        fallback_model: "test-model",
        fallback_url: "http://localhost:1",
        template_enabled: true
      )

      {:ok, response, meta} = Fallback.run("prompt", {:error, :test_failure})
      assert meta.fallback_step == :template
      assert String.contains?(response, "cannot answer")
    end

    end

  describe "run/2 — escalation tier" do
    test "falls through to template by default when template_enabled not set" do
      Application.put_env(:haptic, :inference,
        fallback_enabled: true,
        fallback_model: "test-model",
        fallback_url: "http://localhost:1"
      )

      {:ok, response, meta} = Fallback.run("prompt", {:error, :test_failure})
      assert meta.fallback_step == :template
      assert String.contains?(response, "cannot answer")
    end

    test "returns review when template is disabled" do
      Application.put_env(:haptic, :inference,
        fallback_enabled: true,
        fallback_model: nil,
        template_enabled: false
      )

      {:review, payload, meta} = Fallback.run("prompt", {:error, :test_failure})
      assert meta.fallback_step == :escalation
      assert payload.suggestions != []
    end
  end
end