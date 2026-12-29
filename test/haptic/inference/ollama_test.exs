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

  describe "process_ndjson_body/2 with chat format" do
    test "handles message with content key" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson_msg")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = ~s({"message":{"role":"assistant","content":"test"}}\n{"done":true})
      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson_msg")
    end

    test "handles done-only line" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson_done")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      assert Ollama.process_ndjson_body(~s({"done":true}), sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson_done")
    end
  end

  describe "get_model_info/1" do
    test "returns model info with context_length from num_ctx" do
      port = start_test_server(:model_show_num_ctx)
      {:ok, pid} = Ollama.start_link(name: :ollama_info_ctx, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:ok, info} = Ollama.get_model_info(pid)
      assert info.context_length == 8192

      GenServer.stop(pid)
    end

    test "returns model info with context_length from context_length" do
      port = start_test_server(:model_show_ctx_len)
      {:ok, pid} = Ollama.start_link(name: :ollama_info_ctx2, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:ok, info} = Ollama.get_model_info(pid)
      assert info.context_length == 16384

      GenServer.stop(pid)
    end

    test "returns nil context_length when no context setting in modelfile" do
      port = start_test_server(:model_show_no_ctx)
      {:ok, pid} = Ollama.start_link(name: :ollama_info_nctx, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:ok, info} = Ollama.get_model_info(pid)
      assert info.context_length == nil

      GenServer.stop(pid)
    end

    test "returns error on connection failure" do
      {:ok, pid} = Ollama.start_link(name: :ollama_info_conn, url: "http://localhost:1", model: "test-model", timeout: 200)

      assert {:error, %Haptic.Error{type: :inference}} = Ollama.get_model_info(pid)

      GenServer.stop(pid)
    end

    test "returns error on HTTP error" do
      port = start_test_server(:model_show_err)
      {:ok, pid} = Ollama.start_link(name: :ollama_info_http, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      assert {:error, %Haptic.Error{type: :inference}} = Ollama.get_model_info(pid)

      GenServer.stop(pid)
    end
  end

  describe "chat/2 with tool_calls in response" do
    test "includes tool_calls when present in message" do
      port = start_test_server(:chat_with_tools)
      {:ok, pid} = Ollama.start_link(name: :ollama_chat_tc, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      messages = [%{role: "user", content: "list files"}]
      assert {:ok, result} = Ollama.chat(messages, pid)
      assert result["response"] == ""
      assert result["tool_calls"] == [%{"function" => %{"name" => "bash", "arguments" => %{"command" => "ls"}}}]

      GenServer.stop(pid)
    end
  end

  describe "chat/2 error paths" do
    test "returns error on non-200 with readable body" do
      port = start_server(:chat_non200)
      {:ok, pid} = Ollama.start_link(name: :ollama_chat_200, url: "http://localhost:#{port}", model: "test-model", timeout: 500)
      messages = [%{role: "user", content: "test"}]

      assert {:error, %Haptic.Error{type: :inference}} = Ollama.chat(messages, pid)

      GenServer.stop(pid)
    end

    test "returns error on malformed JSON body" do
      port = start_server(:chat_body_bad_json)
      {:ok, pid} = Ollama.start_link(name: :ollama_chat_json_err, url: "http://localhost:#{port}", model: "test-model", timeout: 500)
      messages = [%{role: "user", content: "test"}]

      assert {:error, %Haptic.Error{type: :inference}} = Ollama.chat(messages, pid)

      GenServer.stop(pid)
    end

    test "handles non-standard JSON response gracefully" do
      port = start_server(:chat_non_json_response)
      {:ok, pid} = Ollama.start_link(name: :ollama_chat_nonstd, url: "http://localhost:#{port}", model: "test-model", timeout: 500)
      messages = [%{role: "user", content: "test"}]

      assert {:ok, result} = Ollama.chat(messages, pid)
      assert result["model"] == "test-model"

      GenServer.stop(pid)
    end
  end

  describe "stream_chat/2 connection error" do
    test "handles connection failure gracefully" do
      {:ok, _streamer} = Ollama.stream_chat([%{role: "user", content: "test"}], stream_id: "stream_fail")
      Process.sleep(50)
      stats = Haptic.Inference.Streamer.stats("stream_fail")
      assert match?({:ok, _}, stats)
      Haptic.Inference.Streamer.stop("stream_fail")
    end
  end

  describe "process_ndjson_body/2 with tool_calls" do
    test "extracts tool_calls without content" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson_tc_only")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = ~s({"message":{"role":"assistant","content":"","tool_calls":[{"function":{"name":"bash","arguments":{"command":"ls"}}}]}}\n{"done":true})

      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson_tc_only")
    end

    test "extracts tool_calls with content" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson_tc_with")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = ~s({"message":{"role":"assistant","content":"Running command","tool_calls":[{"function":{"name":"bash","arguments":{"command":"ls"}}}]}}\n{"done":true})

      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson_tc_with")
    end
  end

  describe "process_ndjson_body/2 with done-only" do
    test "handles only done marker" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson_done_only")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      assert Ollama.process_ndjson_body(~s({"done":true}), sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson_done_only")
    end
  end

  describe "stream_chat with test server" do
    test "sends streaming request and processes response" do
      port = start_test_server(:chat_stream)
      {:ok, pid} = Ollama.start_link(name: :ollama_stream_test, url: "http://localhost:#{port}", model: "test-model", timeout: 5000)

      {:ok, _streamer} = Ollama.stream_chat(pid, [%{role: "user", content: "test"}], stream_id: "stream_test")
      Haptic.Inference.Streamer.subscribe("stream_test", self())

      assert_receive %{token: "Hello", stream_id: "stream_test"}, 500
      assert_receive %{token: " world", stream_id: "stream_test"}, 500
      assert_receive %{token: "", stream_id: "stream_test"}, 500

      Haptic.Inference.Streamer.stop("stream_test")
      GenServer.stop(pid)
    end

    test "handles HTTP error from streaming endpoint" do
      port = start_test_server(:chat_error)
      {:ok, pid} = Ollama.start_link(name: :ollama_stream_err2, url: "http://localhost:#{port}", model: "test-model", timeout: 5000)

      {:ok, _streamer} = Ollama.stream_chat(pid, [%{role: "user", content: "test"}], stream_id: "stream_err2")
      Haptic.Inference.Streamer.subscribe("stream_err2", self())

      assert_receive %{stream_error: _, stream_id: "stream_err2"}, 500

      Haptic.Inference.Streamer.stop("stream_err2")
      GenServer.stop(pid)
    end
  end

  describe "chat/2 with unexpected JSON" do
    test "returns the parsed response with model injected" do
      port = start_server(:chat_bad_json)
      {:ok, pid} = Ollama.start_link(name: :ollama_chat_json, url: "http://localhost:#{port}", model: "test-model", timeout: 500)
      messages = [%{role: "user", content: "test"}]

      assert {:ok, result} = Ollama.chat(messages, pid)
      assert result["foo"] == "bar"
      assert result["model"] == "test-model"

      GenServer.stop(pid)
    end
  end

  describe "chat/2" do
    test "returns response on successful chat" do
      port = start_test_server(:chat)
      {:ok, pid} = Ollama.start_link(name: :ollama_chat_ok, url: "http://localhost:#{port}", model: "test-model", timeout: 500)

      messages = [%{role: "user", content: "hello"}]
      assert {:ok, result} = Ollama.chat(messages, pid)
      assert result["response"] == "Hello!"
      assert result["model"] == "test-model"

      GenServer.stop(pid)
    end

    test "returns error when Ollama unavailable" do
      {:ok, pid} = Ollama.start_link(name: :ollama_chat_c, url: "http://localhost:1", model: "test-model", timeout: 200)
      messages = [%{role: "user", content: "test"}]
      assert {:error, %Haptic.Error{type: :inference}} = Ollama.chat(messages, pid)
      GenServer.stop(pid)
    end

    test "returns error on non-200 response" do
      port = start_test_server(:chat_error)
      {:ok, pid} = Ollama.start_link(name: :ollama_chat_err, url: "http://localhost:#{port}", model: "test-model", timeout: 500)
      messages = [%{role: "user", content: "test"}]

      assert {:error, %Haptic.Error{type: :inference}} = Ollama.chat(messages, pid)

      GenServer.stop(pid)
    end
  end

  describe "stream_chat/2" do
    test "returns streamer pid" do
      {:ok, streamer} = Ollama.stream_chat([%{role: "user", content: "test"}], stream_id: "os1")
      assert is_pid(streamer)
      Haptic.Inference.Streamer.stop("os1")
    end

    test "registers streamer" do
      {:ok, streamer} = Ollama.stream_chat([%{role: "user", content: "test"}], stream_id: "os2")
      assert {:ok, ^streamer} = Haptic.Inference.StreamRegistry.whereis("os2")
      Haptic.Inference.Streamer.stop("os2")
    end

    test "handles buffer_size option" do
      {:ok, streamer} = Ollama.stream_chat([%{role: "user", content: "test"}], stream_id: "os3", buffer_size: 50)
      assert is_pid(streamer)
      Haptic.Inference.Streamer.stop("os3")
    end
  end

  describe "process_ndjson_body/2" do
    test "pushes tokens for each chat message content line" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson1")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = ~s({"message":{"role":"assistant","content":"Hello"}}\n{"message":{"role":"assistant","content":" world"}}\n{"done":true})

      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson1")
    end

    test "handles invalid JSON lines gracefully" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson2")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = "not json\n{\"message\":{\"role\":\"assistant\",\"content\":\"ok\"}}"
      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson2")
    end

    test "extracts tool_calls from message" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson_tc")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = ~s({"message":{"role":"assistant","content":"","tool_calls":[{"function":{"name":"bash","arguments":{"command":"ls"}}}]}}\n{"done":true})

      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson_tc")
    end

    test "pushes thinking content" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson_think")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = ~s({"message":{"role":"assistant","thinking":"I need to think about this..."}}\n{"done":true})

      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson_think")
    end

    test "ignores unknown json shapes" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson_unknown")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = ~s({"unexpected":"shape"}\n{"done":true})

      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson_unknown")
    end

    test "handles tool_calls alongside content" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson_tc2")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = ~s({"message":{"role":"assistant","content":"Let me check","tool_calls":[{"function":{"name":"bash","arguments":{"command":"pwd"}}}]}}\n{"done":true})

      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson_tc2")
    end

    test "skips empty content" do
      {:ok, streamer} = Haptic.Inference.Streamer.start_link(stream_id: "ndjson_empty")
      {:ok, sid} = Haptic.Inference.Streamer.get_stream_id(streamer)

      body = ~s({"message":{"role":"assistant","content":""}}\n{"done":true})

      assert Ollama.process_ndjson_body(body, sid) == :ok

      Haptic.Inference.Streamer.stop("ndjson_empty")
    end
  end

  # Helpers - each spawns a short-lived TCP server for one request

  defp start_server(type), do: start_test_server(type)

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

  defp response_body(:chat) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"message\":{\"role\":\"assistant\",\"content\":\"Hello!\"}}"
  end

  defp response_body(:chat_error) do
    "HTTP/1.0 500\r\nContent-Type: application/json\r\n\r\n{\"error\":\"internal error\"}"
  end

  defp response_body(:chat_non200) do
    "HTTP/1.0 400\r\nContent-Type: application/json\r\n\r\n{\"error\":\"bad request\"}"
  end

  defp response_body(:chat_bad_json) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"foo\":\"bar\"}"
  end

  defp response_body(:chat_with_tools) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"message\":{\"role\":\"assistant\",\"content\":\"\",\"tool_calls\":[{\"function\":{\"name\":\"bash\",\"arguments\":{\"command\":\"ls\"}}}]}}"
  end

  defp response_body(:model_show_num_ctx) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"modelfile\":\"FROM test-model\\nPARAMETER num_ctx 8192\",\"model\":\"test-model:latest\"}"
  end

  defp response_body(:model_show_ctx_len) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"modelfile\":\"FROM test-model\\nPARAMETER context_length 16384\",\"model\":\"test-model:latest\"}"
  end

  defp response_body(:model_show_no_ctx) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"modelfile\":\"FROM test-model\\nPARAMETER temperature 0.7\",\"model\":\"test-model:latest\"}"
  end

  defp response_body(:model_show_err) do
    "HTTP/1.0 500\r\nContent-Type: application/json\r\n\r\n{\"error\":\"model not found\"}"
  end

  defp response_body(:chat_body_bad_json) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{invalid json here}"
  end

  defp response_body(:chat_non_json_response) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"message\":\"no content key\"}"
  end

  defp response_body(:chat_stream) do
    "HTTP/1.0 200 OK\r\nContent-Type: application/x-ndjson\r\n\r\n{\"message\":{\"role\":\"assistant\",\"content\":\"Hello\"}}\n{\"message\":{\"role\":\"assistant\",\"content\":\" world\"}}\n{\"done\":true}\n"
  end
end