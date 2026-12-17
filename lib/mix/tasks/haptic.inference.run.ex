defmodule Mix.Tasks.Haptic.Inference.Run do
  use Mix.Task

  @shortdoc "Runs inference using Ollama with token streaming"

  @moduledoc """
  Runs inference using Ollama with token streaming.

  ## Usage

      mix haptic.inference.run "<prompt>"

  ## Examples

      mix haptic.inference.run "Hello, how are you?"
      mix haptic.inference.run "What is Elixir?"
      mix haptic.inference.run "Write a function that squares a number"

  ## Options

    * `--model MODEL` - Ollama model to use (default: qwen3:latest)
    * `--stream-id ID` - Stream ID for the inference (default: auto-generated)
    * `--timeout MS` - Request timeout in ms (default: 5000)

  ## Output

  Tokens are streamed to stdout as they arrive from Ollama.

  ## Examples with options

      mix haptic.inference.run "Hello!" --model mistral:7b
      mix haptic.inference.run "Test" --stream-id my-stream --timeout 10000

  """

  @switches [model: :string, stream_id: :string, timeout: :integer]
  @aliases [m: :model, s: :stream_id, t: :timeout]

  def run(args) do
    {_opts, parsed_args, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    case parsed_args do
      [prompt] ->
        do_run(prompt, _opts)

      [] ->
        Mix.shell().error("Error: Missing prompt argument")
        Mix.shell().info("Usage: mix haptic.inference.run \"<prompt>\"")
        exit({:shutdown, 1})

      _ ->
        Mix.shell().error("Error: Too many arguments")
        Mix.shell().info("Usage: mix haptic.inference.run \"<prompt>\"")
        exit({:shutdown, 1})
    end
  end

  defp do_run(prompt, _opts) do
    model = "qwen3:latest"
    stream_id = "inference-#{System.unique_integer([:positive])}"
    timeout_ms = 5000

    # Start the application
    {:ok, _} = Application.ensure_all_started(:haptic)

    # Start Ollama client
    {:ok, _} = Haptic.Inference.Ollama.start_link(model: model, timeout: timeout_ms)

    # Start streaming
    {:ok, streamer_pid} = Haptic.Inference.Ollama.stream_generate(prompt, stream_id: stream_id)

    # Subscribe to receive tokens
    :ok = Haptic.Inference.Streamer.subscribe(stream_id, self())

    # Print tokens as they arrive
    print_tokens(stream_id, 0)

    # Cleanup
    Haptic.Inference.Streamer.stop(stream_id)
  end

  defp print_tokens(stream_id, count) do
    receive do
      %{token: token, stream_id: ^stream_id} ->
        if token != "" do
          Mix.shell().info(token, false)  # false = no newline
        else
          Mix.shell().info("")  # Final newline
        end
        print_tokens(stream_id, count + 1)
    after
      10000 ->
        Mix.shell().info("\n[Timeout waiting for tokens - stream may still be processing]")
    end
  end
end
