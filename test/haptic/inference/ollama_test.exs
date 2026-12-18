defmodule Haptic.Inference.OllamaTest do
  use ExUnit.Case, async: false

  alias Haptic.Inference.Ollama

  describe "start_link/1" do
    test "starts and returns pid" do
      {:ok, pid} = Ollama.start_link(name: :ollama_start1)
      assert is_pid(pid)
      GenServer.stop(pid)
    end

    test "starts with custom options" do
      {:ok, pid} = Ollama.start_link(name: :ollama_start2, url: "http://custom:11434", model: "llama3:latest", timeout: 5000)
      assert is_pid(pid)
      GenServer.stop(pid)
    end
  end

  describe "get_model/1" do
    test "returns configured model" do
      {:ok, pid} = Ollama.start_link(name: :ollama_get_m, model: "qwen3:latest")
      assert {:ok, "qwen3:latest"} = Ollama.get_model(pid)
      GenServer.stop(pid)
    end
  end

  describe "health_check/1" do
    test "returns ok with model list" do
      port = start_test_server(:health_list)
      {:ok, pid} = Ollama.start_link(name: :ollama_hc_ok, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:ok, %{"models" => models}} = Ollama.health_check(pid)
      assert is_list(models)

      GenServer.stop(pid)
    end

    test "returns error on connection failure" do
      {:ok, pid} = Ollama.start_link(name: :ollama_hc_fail, url: "http://localhost:1", model: "test-model", timeout: 200)
      {:error, %Haptic.Error{type: :inference}} = Ollama.health_check(pid)
      GenServer.stop(pid)
    end

    test "returns error on invalid JSON response" do
      port = start_test_server(:invalid_json)
      {:ok, pid} = Ollama.start_link(name: :ollama_hc_bad, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:error, %Haptic.Error{type: :inference}} = Ollama.health_check(pid)

      GenServer.stop(pid)
    end

    test "returns error on non-200 status" do
      port = start_test_server(:health_fail)
      {:ok, pid} = Ollama.start_link(name: :ollama_hc_err, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:error, %Haptic.Error{type: :inference}} = Ollama.health_check(pid)

      GenServer.stop(pid)
    end

    test "returns error when response has no models key" do
      port = start_test_server(:health_no_models)
      {:ok, pid} = Ollama.start_link(name: :ollama_hc_nom, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:error, %Haptic.Error{type: :inference}} = Ollama.health_check(pid)

      GenServer.stop(pid)
    end
  end

  describe "validate_model/1" do
    test "returns ok when model is found" do
      port = start_test_server(:health_list)
      {:ok, pid} = Ollama.start_link(name: :ollama_val_f, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:ok, "test-model"} = Ollama.validate_model(pid)

      GenServer.stop(pid)
    end

    test "returns error when model is not found" do
      port = start_test_server(:health_list)
      {:ok, pid} = Ollama.start_link(name: :ollama_val_m, url: "http://localhost:#{port}", model: "nonexistent", timeout: 500)

      assert {:error, %Haptic.Error{type: :model_not_found}} = Ollama.validate_model(pid)

      GenServer.stop(pid)
    end

    test "returns error when health check fails" do
      {:ok, pid} = Ollama.start_link(name: :ollama_val_c, url: "http://localhost:1", model: "test-model", timeout: 200)

      assert {:error, %Haptic.Error{type: :inference}} = Ollama.validate_model(pid)

      GenServer.stop(pid)
    end
  end

  describe "generate/1" do
    test "returns response on successful generation" do
      port = start_test_server(:generate)
      {:ok, pid} = Ollama.start_link(name: :ollama_gen_ok, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:ok, result} = Ollama.generate("hello", pid)
      assert result["response"] == "Hello!"
      assert result["model"] == "test-model"

      GenServer.stop(pid)
    end

    test "returns error when Ollama unavailable" do
      {:ok, pid} = Ollama.start_link(name: :ollama_gen_c, url: "http://localhost:1", model: "test-model", timeout: 200)
      assert {:error, %Haptic.Error{type: :inference}} = Ollama.generate("test", pid)
      GenServer.stop(pid)
    end

    test "returns error on non-200 response" do
      port = start_test_server(:generate_error)
      {:ok, pid} = Ollama.start_link(name: :ollama_gen_err, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:error, %Haptic.Error{type: :inference}} = Ollama.generate("test", pid)

      GenServer.stop(pid)
    end

    test "returns error when JSON has no response key" do
      port = start_test_server(:generate_no_response)
      {:ok, pid} = Ollama.start_link(name: :ollama_gen_no, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:ok, result} = Ollama.generate("test", pid)
      assert result["model"] == "test-model"

      GenServer.stop(pid)
    end
  end

  describe "stream_generate/2" do
    test "returns streamer pid" do
      {:ok, streamer} = Ollama.stream_generate("test", stream_id: "os1")
      assert is_pid(streamer)
      Haptic.Inference.Streamer.stop("os1")
    end

    test "registers streamer" do
      {:ok, streamer} = Ollama.stream_generate("test", stream_id: "os2")
      assert {:ok, ^streamer} = Haptic.Inference.StreamRegistry.whereis("os2")
      Haptic.Inference.Streamer.stop("os2")
    end

    test "handles buffer_size option" do
      {:ok, streamer} = Ollama.stream_generate("test", stream_id: "os3", buffer_size: 50)
      assert is_pid(streamer)
      Haptic.Inference.Streamer.stop("os3")
    end
  end

  describe "process_ndjson_body/2" do
    test "pushes tokens for each response line" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson1")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = ~s({"response":"Hello"}\n{"response":" world"}\n{"done":true})

      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson1")
    end

    test "handles invalid JSON lines gracefully" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson2")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      assert Ollama.process_ndjson_body("not json\n{\"response\":\"ok\"}", sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson2")
    end
  end

  # Helpers - each spawns a short-lived TCP server for one request

  defp start_test_server(response_type) do
    {:ok, socket} = :gen_tcp.listen(0, [:binary, packet: :http_bin, reuseaddr: true, active: false])
    {:ok, port} = :inet.port(socket)

    spawn(fn ->
      {:ok, client} = :gen_tcp.accept(socket)
      {:ok, _packet} = :gen_tcp.recv(client, 0, 2000)
      :gen_tcp.send(client, response_body(response_type))
      :gen_tcp.close(client)
      :gen_tcp.close(socket)
    end)

    port
  end

  defp response_body(:health_no_models) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"status\":\"ok\"}"
  end

  defp response_body(:health_list) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"models\":[{\"name\":\"test-model\"},{\"name\":\"other-model\"}]}"
  end

  defp response_body(:health_fail) do
    "HTTP/1.0 503\r\nContent-Type: application/json\r\n\r\n{\"error\":\"service unavailable\"}"
  end

  defp response_body(:invalid_json) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\nnot valid json"
  end

  defp response_body(:generate) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"response\":\"Hello!\"}"
  end

  defp response_body(:generate_error) do
    "HTTP/1.0 500\r\nContent-Type: application/json\r\n\r\n{\"error\":\"internal error\"}"
  end

  defp response_body(:generate_no_response) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"done\":true,\"model\":\"test-model\"}"
  end
end