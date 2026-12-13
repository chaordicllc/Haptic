defmodule Haptic.Config do
  @moduledoc """
  Configuration management for Haptic.

  ## Configuration Keys

  The following keys are used in the `:haptic` application environment:

    - `:default_mode` - Default execution mode for new agents (:babysit, :delegate, :autonomous)
    - `:sandbox_rules` - Path to sandbox rule definitions (E02-S03)
    - `:telemetry_hooks` - List of telemetry hook modules (E07-S01)

  ## Examples

      # Get default mode
      Haptic.Config.get(:default_mode)

      # Check if telemetry hooks are configured
      Haptic.Config.get(:telemetry_hooks)

  """

  @doc """
  Gets a configuration value.

  ## Examples

      iex> Haptic.Config.get(:some_key)

  """
  @spec get(atom()) :: any()
  def get(key), do: Application.get_env(:haptic, key)
end
