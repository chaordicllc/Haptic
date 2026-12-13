defmodule Mix.Tasks.Haptic.Config.Mode do
  use Mix.Task

  @shortdoc "Sets the default execution mode for Haptic agent"

  @moduledoc """
  Sets the default execution mode for Haptic agent.

  ## Usage

      mix haptic.config.mode <mode>

  Where `<mode>` is one of: babysit, delegate, autonomous

  ## Examples

      mix haptic.config.mode delegate
      mix haptic.config.mode babysit
      mix haptic.config.mode autonomous

  ## Options

  None

  ## Valid modes

    - `babysit` - Full human approval for all tool usage and file updates
    - `delegate` - PR-style review of changeset (primary v1 mode)
    - `autonomous` - Only human review on sandbox boundary violations

  """

  @switches []
  @aliases []

  def run(args) do
    {_opts, parsed_args, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    case parsed_args do
      [mode] ->
        do_set_mode(mode)

      [] ->
        Mix.shell().error("Error: Missing mode argument")
        Mix.shell().info("Usage: mix haptic.config.mode <mode>")
        Mix.shell().info("Valid modes: #{Enum.join(Haptic.Agent.Modes.list(), ", ")}")
        exit({:shutdown, 1})

      _ ->
        Mix.shell().error("Error: Too many arguments")
        Mix.shell().info("Usage: mix haptic.config.mode <mode>")
        Mix.shell().info("Valid modes: #{Enum.join(Haptic.Agent.Modes.list(), ", ")}")
        exit({:shutdown, 1})
    end
  end

  defp do_set_mode(mode) do
    mode_atom = String.to_atom(mode)
    case Haptic.Config.put(:default_mode, mode_atom) do
      :ok ->
        Mix.shell().info("✓ Execution mode set to #{inspect(mode_atom)}")
        Mix.shell().info("  Config persisted to config/haptic.config.exs")
        Mix.shell().info("  Runtime environment updated")
        Mix.shell().info("  Live process state updated via broadcast")

      {:error, reason} ->
        Mix.shell().error("Error: #{reason}")
        exit({:shutdown, 1})
    end
  end
end
