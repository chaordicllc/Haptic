defmodule Haptic.Integration.AutonomousLoopTest do
  use ExUnit.Case, async: false
  @moduletag :integration

  describe "autonomous supervisor with mock Ollama" do
    @tag timeout: 15000
    test "supervisor handles autonomous mode transitions" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :autonomous, sandbox_path: System.tmp_dir()})
      assert Haptic.Agent.Supervisor.get_mode(sp) == :autonomous
      :ok = Haptic.Agent.Supervisor.update_mode(sp, :delegate)
      assert Haptic.Agent.Supervisor.get_mode(sp) == :delegate
    end
  end

  describe "Ollama chat with mock server" do
    @tag timeout: 10000
    test "non-streaming chat returns response from mock server" do
      {:ok, server} = :gen_tcp.listen(0, [:binary, packet: :http_bin, reuseaddr: true, active: false, ip: {127, 0, 0, 1}])
      {:ok, port} = :inet.port(server)

      spawn(fn ->
        {:ok, client} = :gen_tcp.accept(server)
        {:ok, _} = :gen_tcp.recv(client, 0, 5000)
        :gen_tcp.send(client, "HTTP/1.0 200 OK\r\nContent-Type: application/json\r\n\r\n{\"message\":{\"role\":\"assistant\",\"content\":\"Hello!\"}}")
        :gen_tcp.close(client)
        :gen_tcp.close(server)
      end)

      Process.sleep(200)
      {:ok, ollama_pid} = Haptic.Inference.Ollama.start_link(url: "http://127.0.0.1:#{port}", model: "test", timeout: 5000)

      messages = [%{role: "user", content: "hi"}]
      assert {:ok, result} = Haptic.Inference.Ollama.chat(messages, ollama_pid)
      assert result["response"] == "Hello!"

      GenServer.stop(ollama_pid)
    end
  end

  describe "Ollama streaming with mock server" do
    @tag timeout: 10000
    test "streaming chat pushes tokens via streamer" do
      {:ok, server} = :gen_tcp.listen(0, [:binary, packet: :http_bin, reuseaddr: true, active: false, ip: {127, 0, 0, 1}])
      {:ok, port} = :inet.port(server)

      spawn(fn ->
        {:ok, client} = :gen_tcp.accept(server)
        {:ok, _} = :gen_tcp.recv(client, 0, 5000)
        :gen_tcp.send(client, "HTTP/1.0 200 OK\r\nContent-Type: application/x-ndjson\r\n\r\n{\"message\":{\"role\":\"assistant\",\"content\":\"token1\"}}\n{\"done\":true}")
        :gen_tcp.close(client)
        :gen_tcp.close(server)
      end)

      Process.sleep(200)
      {:ok, ollama_pid} = Haptic.Inference.Ollama.start_link(url: "http://127.0.0.1:#{port}", model: "test", timeout: 5000)

      {:ok, _} = Haptic.Inference.Streamer.start_link(stream_id: "int_str")
      :ok = Haptic.Inference.Streamer.subscribe("int_str", self())

      {:ok, _} = Haptic.Inference.Ollama.stream_chat([%{role: "user", content: "hi"}], stream_id: "int_str")

      receive do
        %{token: tok, stream_id: "int_str"} -> assert tok == "token1"
      after
        5000 -> flunk("no token received")
      end

      Haptic.Inference.Streamer.stop("int_str")
      GenServer.stop(ollama_pid)
    end
  end
end