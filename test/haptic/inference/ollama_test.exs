defmodule Haptic.Inference.OllamaTest do
  use ExUnit.Case, async: false

  alias Haptic.Inference.Ollama

  test "start_link/1 starts and returns pid" do
    {:ok, pid} = Ollama.start_link(name: TestOllama)
    assert is_pid(pid)
    GenServer.stop(TestOllama)
  end

  test "start_link/1 starts with custom options" do
    {:ok, pid} = Ollama.start_link(
      name: TestOllama2,
      url: "http://custom:11434",
      model: "llama3:latest",
      timeout: 5000
    )
    assert is_pid(pid)
    GenServer.stop(TestOllama2)
  end

  test "get_model/1 returns configured model" do
    {:ok, pid} = Ollama.start_link(name: TestOllamaModel, model: "qwen3:latest")
    assert {:ok, "qwen3:latest"} = Ollama.get_model(pid)
    GenServer.stop(TestOllamaModel)
  end

  test "generate/1 returns error when Ollama unavailable" do
    {:ok, pid} = Ollama.start_link(name: TestOllamaGen, url: "http://localhost:11434", model: "qwen3:latest")
    
    # Ollama is not running, so generate should fail
    result = Ollama.generate("test", pid)
    assert {:error, %Haptic.Error{type: :inference}} = result
    
    GenServer.stop(TestOllamaGen)
  end

  test "generate/1 returns error when Ollama not available" do
    {:ok, pid} = Ollama.start_link(name: TestOllamaGen2, url: "http://localhost:11434", model: "qwen3:latest")
    
    # Ollama is not running at localhost:11434, so generate should fail
    result = Ollama.generate("test", pid)
    assert {:error, %Haptic.Error{type: :inference}} = result
    
    GenServer.stop(TestOllamaGen2)
  end

  test "stream_generate/2 returns streamer pid" do
    {:ok, streamer} = Ollama.stream_generate("test", stream_id: "test-stream-1")
    assert is_pid(streamer)
    Haptic.Inference.Streamer.stop("test-stream-1")
  end

  test "stream_generate/2 registers streamer" do
    {:ok, streamer} = Ollama.stream_generate("test", stream_id: "test-stream-2")
    
    # Streamer should be registered
    assert {:ok, ^streamer} = Haptic.Inference.StreamRegistry.whereis("test-stream-2")
    
    Haptic.Inference.Streamer.stop("test-stream-2")
  end

  test "stream_generate/2 handles buffer_size option" do
    {:ok, streamer} = Ollama.stream_generate("test", stream_id: "test-stream-3", buffer_size: 50)
    assert is_pid(streamer)
    
    # Buffer size is stored internally, not exposed in stats
    # Just verify streamer started successfully with custom buffer size
    Haptic.Inference.Streamer.stop("test-stream-3")
  end

  test "handle_call :get_model returns configured model" do
    {:ok, pid} = Ollama.start_link(name: TestOllamaGetModel, model: "qwen3:latest")
    assert {:ok, "qwen3:latest"} = Haptic.Inference.Ollama.get_model(pid)
    GenServer.stop(TestOllamaGetModel)
  end

  test "handle_call {:generate, prompt} returns error when Ollama unavailable" do
    {:ok, pid} = Ollama.start_link(name: TestOllamaGenerate, url: "http://localhost:11434", model: "qwen3:latest")
    
    result = GenServer.call(pid, {:generate, "test"})
    assert {:error, %Haptic.Error{type: :inference}} = result
    
    GenServer.stop(TestOllamaGenerate)
  end
end
