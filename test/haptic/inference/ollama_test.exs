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
end
