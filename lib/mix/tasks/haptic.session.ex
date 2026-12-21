defmodule Mix.Tasks.Haptic.Session do
  use Mix.Task

  @shortdoc "Starts an interactive agent CLI session"

  @moduledoc """
  Starts an interactive REPL session where you can converse with the agent.

  Delegates to `Haptic.CLI.Session` for all logic. This Mix task is one
  of several possible entry points — the same module works with Burrito
  binaries, IEx scripts, or test harnesses.

  ## Usage

      mix haptic.session
      mix haptic.session --model qwen3:latest --mode babysit
      mix haptic.session --mode autonomous --prompt "You are a helpful assistant"
  """

  @switches [model: :string, mode: :string, prompt: :string, system_prompt: :string]
  @aliases [m: :model, p: :prompt]

  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    model = Keyword.get(opts, :model, "mistral:7b")
    mode_str = Keyword.get(opts, :mode, "delegate")
    prompt = Keyword.get(opts, :prompt) || Keyword.get(opts, :system_prompt)
    mode =
      case mode_str do
        "babysit" -> :babysit
        "delegate" -> :delegate
        "autonomous" -> :autonomous
        _ -> :delegate
      end

    session = if prompt, do: Haptic.CLI.Session.start(model, mode, prompt), else: Haptic.CLI.Session.start(model, mode)

    Mix.shell().info("Haptic session started (mode: #{mode}, model: #{model})")
    Mix.shell().info("Type a prompt to chat, /mode <mode> to switch, /exit to quit")
    Mix.shell().info("")

    session = repl_loop(session)

    Mix.shell().info("Goodbye")
    session
  end

  defp repl_loop(session) do
    case IO.gets("> ") do
      nil ->
        session

      :eof ->
        session

      line ->
        input = String.trim(line)

        case Haptic.CLI.Session.turn(session, input, &IO.write/1, fn msg -> Mix.shell().info(msg) end) do
          {:exit, _session} ->
            session

          {:continue, session} ->
            Mix.shell().info("")
            repl_loop(session)
        end
    end
  end
end