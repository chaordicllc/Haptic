defmodule Haptic.Config do
  @moduledoc """
  Configuration management for Haptic.

  ## Configuration Keys

  The following keys are used in the `:haptic` application environment:

    - `:default_mode` - Default execution mode for new agents (:babysit, :delegate, :autonomous)
    - `:sandbox_base_dir` - Base directory for sandbox worktrees (default: temp dir)
    - `:sandbox_rules` - Sandbox rule thresholds (max_commits_per_pr, max_changeset_size_mb, max_file_count, max_age_minutes, file_patterns_to_include, file_patterns_to_skip, tool_categories_requiring_pr)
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
  Gets a configuration value with a default.

  ## Examples

      iex> Haptic.Config.get(:some_key, "default")

  """
  @spec get(atom(), any()) :: any()
  def get(key, default), do: Application.get_env(:haptic, key, default)

  @doc """
  Sets a configuration value, persisting it to the config file and updating runtime env.

  ## Examples

      iex> Haptic.Config.put(:default_mode, :delegate)
      :ok

  """
  @spec put(atom(), any()) :: :ok | {:error, String.t()}
  def put(key, value)
  def put(:default_mode, value) do
    case Haptic.Agent.Modes.validate(value) do
      {:ok, _} ->
        case persist_default_mode(value) do
          :ok ->
            Application.put_env(:haptic, :default_mode, value)
            :ok

          {:error, reason} ->
            {:error, "Failed to persist config: #{reason}"}
        end

      {:error, :invalid_mode} ->
        {:error, "Invalid mode: #{inspect(value)}. Valid modes: #{inspect(Haptic.Agent.Modes.list())}"}
    end
  end

  def put(:sandbox_base_dir, value) when is_binary(value) do
    case persist_sandbox_base_dir(value) do
      :ok ->
        Application.put_env(:haptic, :sandbox_base_dir, value)
        :ok

      {:error, reason} ->
        {:error, "Failed to persist config: #{reason}"}
    end
  end

  def put(:default_model, value) when is_binary(value) do
    Application.put_env(:haptic, :default_model, value)
    :ok
  end

  def put(:context_limit, value) when is_integer(value) and value > 0 do
    Application.put_env(:haptic, :context_limit, value)
    :ok
  end

  def put(:system_prompt, value) when is_binary(value) do
    case persist_system_prompt(value) do
      :ok ->
        Application.put_env(:haptic, :system_prompt, value)
        :ok

      {:error, reason} ->
        {:error, "Failed to persist config: #{reason}"}
    end
  end

  def put(:sandbox_rules, value) when is_list(value) do
    case persist_sandbox_rules(value) do
      :ok ->
        Application.put_env(:haptic, :sandbox_rules, value)
        :ok

      {:error, reason} ->
        {:error, "Failed to persist config: #{reason}"}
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

  @doc false
  def persist_default_mode(value) do
    config_path = Path.join(["config", "haptic.config.exs"])

    existing_content =
      case File.read(config_path) do
        {:ok, content} -> content
        {:error, _} -> ""
      end

    other_entries = parse_existing_config(existing_content)

    filtered_entries =
      Enum.reject(other_entries, fn
        {:default_mode, _} -> true
        {:sandbox_base_dir, _} -> true
        _ -> false
      end)

    content =
      """
      # Haptic persistent configuration
      # This file is managed by mix haptic.config.mode task
      # Only the :default_mode and :sandbox_base_dir entries will be updated; other configuration entries are preserved

      import Config

      config :haptic, :default_mode, #{inspect(value)}
      """ <> format_other_entries(filtered_entries)

    case File.write(config_path, content) do
      :ok -> :ok
      {:error, reason} -> {:error, inspect(reason)}
    end
  end

  @doc false
  def persist_sandbox_base_dir(value) do
    config_path = Path.join(["config", "haptic.config.exs"])

    existing_content =
      case File.read(config_path) do
        {:ok, content} -> content
        {:error, _} -> ""
      end

    other_entries = parse_existing_config(existing_content)

    filtered_entries =
      Enum.reject(other_entries, fn
        {:default_mode, _} -> true
        {:sandbox_base_dir, _} -> true
        _ -> false
      end)

    content =
      """
      # Haptic persistent configuration
      # This file is managed by mix haptic.config.mode task
      # Only the :default_mode and :sandbox_base_dir entries will be updated; other configuration entries are preserved

      import Config

      config :haptic, :sandbox_base_dir, "#{value}"
      """ <> format_other_entries(filtered_entries)

    case File.write(config_path, content) do
      :ok -> :ok
      {:error, reason} -> {:error, inspect(reason)}
    end
  end

  @doc false
  def persist_sandbox_rules(value) when is_list(value) do
    config_path = Path.join(["config", "haptic.config.exs"])

    existing_content =
      case File.read(config_path) do
        {:ok, content} -> content
        {:error, _} -> ""
      end

    other_entries = parse_existing_config(existing_content)

    filtered_entries =
      Enum.reject(other_entries, fn
        {:default_mode, _} -> true
        {:sandbox_rules, _} -> true
        _ -> false
      end)

    default_mode =
      case Keyword.get(other_entries, :default_mode) do
        nil -> :delegate
        val -> val
      end

    content =
      """
      # Haptic persistent configuration
      # Managed by mix haptic.config.* tasks
      # Only the :default_mode and :sandbox_rules entries will be updated; other configuration entries are preserved

      import Config

      config :haptic, :default_mode, #{inspect(default_mode)}
      """ <>
      format_other_entries(filtered_entries) <>
      "\nconfig :haptic, :sandbox_rules, #{inspect(value)}"

    case File.write(config_path, content) do
      :ok -> :ok
      {:error, reason} -> {:error, inspect(reason)}
    end
  end

  @doc false
  def persist_system_prompt(value) when is_binary(value) do
    config_path = Path.join(["config", "haptic.config.exs"])

    existing_content =
      case File.read(config_path) do
        {:ok, content} -> content
        {:error, _} -> ""
      end

    other_entries = parse_existing_config(existing_content)

    filtered_entries =
      Enum.reject(other_entries, fn
        {:system_prompt, _} -> true
        _ -> false
      end)

    content =
      """
      # Haptic persistent configuration
      # Managed by mix haptic.config.* tasks

      import Config

      config :haptic, :system_prompt, #{inspect(value)}
      """ <> format_other_entries(filtered_entries)

    case File.write(config_path, content) do
      :ok -> :ok
      {:error, reason} -> {:error, inspect(reason)}
    end
  end

  @doc false
  def parse_existing_config(content) when is_binary(content) do
    with {:ok, quoted} <- Code.string_to_quoted(content) do
      extract_config_entries(quoted)
    else
      _ -> []
    end
  end

  @doc false
  def extract_config_entries({:__block__, _, entries}) when is_list(entries) do
    Enum.reduce(entries, [], fn entry, acc ->
      case entry do
        {:config, _, [:haptic, key, value]} -> [{key, value} | acc]
        _ -> acc
      end
    end)
  end

  @doc false
  def extract_config_entries({:config, _, [:haptic, key, value]}) do
    [{key, value}]
  end

  @doc false
  def extract_config_entries(_) do
    []
  end

  @doc false
  def format_other_entries(entries) when is_list(entries) do
    Enum.map(entries, fn {k, v} ->
      "\nconfig :haptic, #{inspect(k)}, #{inspect(v)}"
    end)
    |> Enum.join("\n")
  end
end
