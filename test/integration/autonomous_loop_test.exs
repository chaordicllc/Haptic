defmodule Haptic.Integration.AutonomousLoopTest do
  use ExUnit.Case, async: false
  @moduletag :integration

  alias Haptic.CLI.Session

  @host "127.0.0.1"

  defp start_mock do
    {:ok, server} = :gen_tcp.listen(0, [:binary, packet: :http_bin, reuseaddr: true, active: false, ip: {127, 0, 0, 1}])
    {:ok, port} = :inet.port(server)

    spawn(fn ->
      for _ <- 1..10 do
        case :gen_tcp.accept(server) do
          {:ok, client} ->
            spawn(fn ->
              {:ok, _} = :gen_tcp.recv(client, 0, 10_000)
              :gen_tcp.send(client,
                "HTTP/1.0 200 OK\r\nContent-Type: application/x-ndjson\r\n\r\n" <>
                ~s'{"message":{"role":"assistant","content":"[tool: bash] echo hello\\n[/tool]"}}\n' <>
                ~s'{"done":true}'
              )
              :gen_tcp.close(client)
            end)
          {:error, _} -> :ok
        end
      end
      Process.sleep(10_000)
      :gen_tcp.close(server)
    end)

    {:ok, _} = Application.ensure_all_started(:haptic)
    Process.sleep(100)
    port
  end

  describe "autonomous loop via Session.turn" do
    @tag timeout: 20000
    test "bash tool is executed end-to-end through autonomous loop" do
      port = start_mock()

      {:ok, _ollama} = Haptic.Inference.Ollama.start_link(
        url: "http://#{@host}:#{port}", model: "test", timeout: 5000
      )

      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{
        mode: :autonomous,
        sandbox_path: System.tmp_dir()
      })

      session = %Session{
        ollama_pid: Process.whereis(Haptic.Inference.Ollama),
        supervisor_pid: sp,
        model: "test",
        history: [],
        system_prompt: "You are a coding agent. Use [tool: bash]"
      }

      log_fn = fn msg -> send(self(), {:log, msg}) end

      result = Session.turn(session, "run ls", fn _ -> :ok end, log_fn)

      assert {:continue, updated} = result
      history_assistant_msgs = Enum.filter(updated.history, &(&1.role == :assistant))
      assert length(history_assistant_msgs) >= 1
      assert hd(history_assistant_msgs).content =~ "[tool: bash]"

      assert_receive {:log, "\n→ Running 1 tool(s)..."}, 500
      assert_receive {:log, "  bash echo hello"}, 500
    end
  end

  describe "autonomous supervisor with mock Ollama" do
    @tag timeout: 15000
    test "supervisor handles autonomous mode transitions" do
      {:ok, sp} = Haptic.Agent.Supervisor.start_link(%{mode: :autonomous, sandbox_path: System.tmp_dir()})
      assert Haptic.Agent.Supervisor.get_mode(sp) == :autonomous
      :ok = Haptic.Agent.Supervisor.update_mode(sp, :delegate)
      assert Haptic.Agent.Supervisor.get_mode(sp) == :delegate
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