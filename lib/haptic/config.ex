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

  @doc """
  Broadcasts a mode change to the agent supervisor.

  This function is called when the configuration is updated to ensure
  running supervisors are notified of the mode change.

  ## Examples

      iex> Haptic.Config.broadcast_mode_change(:delegate)

  """
  @spec broadcast_mode_change(Haptic.Agent.Modes.mode()) :: :ok
  def broadcast_mode_change(mode) do
    Haptic.Agent.Supervisor.broadcast_mode_change(mode)
  end

  defp persist_config(key, value) do
    config_path = Path.join(["config", "haptic.config.exs"])

    existing_content =
      case File.read(config_path) do
        {:ok, content} -> content
        {:error, _} -> ""
      end

    # Parse the existing config file to extract other entries
    other_entries = parse_existing_config(existing_content)

    filtered_entries =
      Enum.reject(other_entries, fn
        {:default_mode, _} -> true
        _ -> false
      end)

    content =
      """
      # Haptic persistent configuration
      # This file is managed by mix haptic.config.mode task
      # Only the :default_mode entry will be updated; other configuration entries are preserved

      import Config

      config :haptic, #{inspect(key)}, #{inspect(value)}
      """ <> format_other_entries(filtered_entries)

    case File.write(config_path, content) do
      :ok -> :ok
      {:error, reason} -> {:error, inspect(reason)}
    end
  end

  defp parse_existing_config(content) when is_binary(content) do
    with {:ok, quoted} <- Code.string_to_quoted(content) do
      extract_config_entries(quoted)
    else
      _ -> []
    end
  end

  defp extract_config_entries({:__block__, _, entries}) when is_list(entries) do
    Enum.reduce(entries, [], fn entry, acc ->
      case entry do
        {:config, _, [:haptic, key, value]} -> [{key, value} | acc]
        _ -> acc
      end
    end)
  end

  defp extract_config_entries({:config, _, [:haptic, key, value]}) do
    [{key, value}]
  end

  defp extract_config_entries(_) do
    []
  end

  defp format_other_entries(entries) when is_list(entries) do
    Enum.map(entries, fn {k, v} ->
      "\nconfig :haptic, #{inspect(k)}, #{inspect(v)}"
    end)
    |> Enum.join("\n")
  end
end
