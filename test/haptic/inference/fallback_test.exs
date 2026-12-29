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

  describe "run/2 — fallback model HTTP error paths" do
    test "handles non-200 response from fallback model server" do
      port = start_fallback_server(:non_200)
      Application.put_env(:haptic, :inference,
        fallback_enabled: true,
        fallback_model: "test-model",
        fallback_url: "http://localhost:#{port}",
        fallback_timeout: 500,
        template_enabled: true
      )

      {:ok, _response, meta} = Fallback.run("prompt", {:error, :test_failure})
      assert meta.fallback_step == :template
    end

    test "handles non-JSON response from fallback model server" do
      port = start_fallback_server(:bad_json)

      Application.put_env(:haptic, :inference,
        fallback_enabled: true,
        fallback_model: "test-model",
        fallback_url: "http://localhost:#{port}",
        fallback_timeout: 500,
        template_enabled: true
      )

      {:ok, _response, meta} = Fallback.run("prompt", {:error, :test_failure})
      assert meta.fallback_step == :template
    end
  end

  # Helper: spawn a short-lived TCP server for fallback HTTP responses
  defp start_fallback_server(response_type) do
    {:ok, socket} = :gen_tcp.listen(0, [:binary, packet: :http_bin, reuseaddr: true, active: false])
    {:ok, port} = :inet.port(socket)

    spawn(fn ->
      {:ok, client} = :gen_tcp.accept(socket)
      {:ok, _packet} = :gen_tcp.recv(client, 0, 2000)
      :gen_tcp.send(client, fallback_response_body(response_type))
      :gen_tcp.close(client)
      :gen_tcp.close(socket)
    end)

    port
  end

  defp fallback_response_body(:non_200) do
    "HTTP/1.0 503\r\nContent-Type: application/json\r\n\r\n{\"error\":\"model busy\"}"
  end

  defp fallback_response_body(:bad_json) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"message\":{\"role\":\"assistant\"}}"
  end
end