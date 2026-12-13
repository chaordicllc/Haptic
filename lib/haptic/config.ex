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

  @doc """
  Sets a configuration value, persisting it to the config file and updating runtime env.

  ## Examples

      iex> Haptic.Config.put(:default_mode, :delegate)
      :ok

  """
  @spec put(atom(), any()) :: :ok | {:error, String.t()}
  def put(key, value) when key == :default_mode do
    case Haptic.Agent.Modes.validate(value) do
      {:ok, _} ->
        case persist_config(key, value) do
          :ok ->
            Application.put_env(:haptic, key, value)
            :ok

          {:error, reason} ->
            {:error, "Failed to persist config: #{reason}"}
        end

      {:error, :invalid_mode} ->
        {:error, "Invalid mode: #{inspect(value)}. Valid modes: #{inspect(Haptic.Agent.Modes.list())}"}
    end
  end

  def put(_key, _value), do: {:error, "Configuration key not supported"}

  defp persist_config(key, value) do
    config_path = Path.join(["config", "haptic.config.exs"])

    content =
      """
      # Haptic persistent configuration
      # This file is managed by mix haptic.config.mode task
      # Manual edits will be overwritten

      import Config

      config :haptic, #{inspect(key)}, #{inspect(value)}
      """

    case File.write(config_path, content) do
      :ok -> :ok
      {:error, reason} -> {:error, inspect(reason)}
    end
  end
end
