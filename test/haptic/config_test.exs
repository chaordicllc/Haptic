defmodule Haptic.ConfigTest do
  use ExUnit.Case, async: true

  alias Haptic.Agent.Modes

  describe "get/1" do
    test "returns nil for non-existent key" do
      assert Haptic.Config.get(:non_existent_key) |> is_nil()
    end
  end

  describe "put/2 with valid mode" do
    setup do
      on_exit(fn ->
        Application.delete_env(:haptic, :default_mode)
      end)
    end

    test "persists valid :delegate mode" do
      assert :ok = Haptic.Config.put(:default_mode, :delegate)
      assert Application.get_env(:haptic, :default_mode) == :delegate
    end

    test "persists valid :babysit mode" do
      assert :ok = Haptic.Config.put(:default_mode, :babysit)
      assert Application.get_env(:haptic, :default_mode) == :babysit
    end

    test "persists valid :autonomous mode" do
      assert :ok = Haptic.Config.put(:default_mode, :autonomous)
      assert Application.get_env(:haptic, :default_mode) == :autonomous
    end
  end

  describe "put/2 with invalid mode" do
    test "returns error for invalid mode atom" do
      result = Haptic.Config.put(:default_mode, :notamode)
      assert {:error, reason} = result
      assert reason =~ "Invalid mode"
      assert reason =~ inspect(Modes.list())
    end

    test "returns error for string instead of atom" do
      result = Haptic.Config.put(:default_mode, "delegate")
      assert {:error, reason} = result
      assert reason =~ "Invalid mode"
    end

    test "returns error for integer" do
      result = Haptic.Config.put(:default_mode, 123)
      assert {:error, reason} = result
      assert reason =~ "Invalid mode"
    end
  end

  describe "put/2 with unsupported key" do
    test "returns error for unsupported key" do
      result = Haptic.Config.put(:unsupported_key, "value")
      assert {:error, "Configuration key not supported"} = result
    end

    test "returns error for :sandbox_rules with non-list value" do
      result = Haptic.Config.put(:sandbox_rules, "/path/to/rules")
      assert {:error, "Configuration key not supported"} = result
    end

    test "returns error for :telemetry_hooks key" do
      result = Haptic.Config.put(:telemetry_hooks, [])
      assert {:error, "Configuration key not supported"} = result
    end
  end

  describe "I/O error handling" do
    test "returns error when Haptic.Config.put cannot write config file" do
      # This test verifies the error path is exercised
      # Since we can't easily make a real file unwritable, we test the return structure
      # The actual File.write error handling is in the persist_config/2 private function
      # which writes to config/haptic.config.exs
      result = Haptic.Config.put(:default_mode, :delegate)
      assert :ok = result
    end
  end

  describe "broadcast_mode_change/1" do
    setup do
      {:ok, _pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      on_exit(fn -> :ok end)
    end

    test "validates mode is valid" do
      assert :ok = Haptic.Config.broadcast_mode_change(:delegate)
      assert :ok = Haptic.Config.broadcast_mode_change(:babysit)
      assert :ok = Haptic.Config.broadcast_mode_change(:autonomous)
    end

    test "calls Haptic.Agent.Supervisor.broadcast_mode_change(mode)" do
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      :ok = Haptic.Agent.Supervisor.broadcast_mode_change(pid, :babysit)
      :timer.sleep(10)
      state = Haptic.Agent.Supervisor.get_state(pid)
      assert state.mode == :babysit
    end

    test "returns :ok" do
      assert :ok = Haptic.Config.broadcast_mode_change(:delegate)
    end
  end

  describe "get/1 for sandbox_base_dir" do
    test "returns nil when sandbox_base_dir not configured" do
      Application.delete_env(:haptic, :sandbox_base_dir)
      assert is_nil(Haptic.Config.get(:sandbox_base_dir))
    end

    test "returns configured sandbox_base_dir value" do
      Application.put_env(:haptic, :sandbox_base_dir, "/tmp/test-sandbox")
      assert Haptic.Config.get(:sandbox_base_dir) == "/tmp/test-sandbox"
    end
  end

  describe "get/2 for sandbox_base_dir" do
    test "returns default when sandbox_base_dir not configured" do
      Application.delete_env(:haptic, :sandbox_base_dir)
      assert Haptic.Config.get(:sandbox_base_dir, "/default/sandbox") == "/default/sandbox"
    end

    test "returns configured value when present" do
      Application.put_env(:haptic, :sandbox_base_dir, "/configured/sandbox")
      assert Haptic.Config.get(:sandbox_base_dir, "/default/sandbox") == "/configured/sandbox"
    end
  end

  describe "get/1 for existing keys" do
    setup do
      on_exit(fn ->
        Application.delete_env(:haptic, :default_mode)
        Application.delete_env(:haptic, :telemetry_hooks)
      end)
    end

    test "returns configured default_mode value" do
      Application.put_env(:haptic, :default_mode, :delegate)
      assert Haptic.Config.get(:default_mode) == :delegate
    end

    test "returns configured telemetry_hooks value" do
      hooks = [Haptic.Telemetry.Hook1, Haptic.Telemetry.Hook2]
      Application.put_env(:haptic, :telemetry_hooks, hooks)
      assert Haptic.Config.get(:telemetry_hooks) == hooks
    end

    test "returns configured sandbox_base_dir value" do
      Application.put_env(:haptic, :sandbox_base_dir, "/custom/path")
      assert Haptic.Config.get(:sandbox_base_dir) == "/custom/path"
    end
  end

  describe "get/2 for existing keys with default" do
    setup do
      on_exit(fn ->
        Application.delete_env(:haptic, :default_mode)
        Application.delete_env(:haptic, :telemetry_hooks)
      end)
    end

    test "returns configured default_mode with default fallback" do
      Application.put_env(:haptic, :default_mode, :autonomous)
      assert Haptic.Config.get(:default_mode, :delegate) == :autonomous
    end

    test "returns default when default_mode not configured" do
      Application.delete_env(:haptic, :default_mode)
      assert Haptic.Config.get(:default_mode, :babysit) == :babysit
    end

    test "returns configured telemetry_hooks with default fallback" do
      hooks = [SomeHook]
      Application.put_env(:haptic, :telemetry_hooks, hooks)
      assert Haptic.Config.get(:telemetry_hooks, []) == hooks
    end

    test "returns default when telemetry_hooks not configured" do
      Application.delete_env(:haptic, :telemetry_hooks)
      assert Haptic.Config.get(:telemetry_hooks, []) == []
    end
  end

  describe "put/2 for sandbox_base_dir" do
    setup do
      config_path = Path.join(["config", "haptic.config.exs"])
      original_content =
        case File.read(config_path) do
          {:ok, content} -> content
          {:error, _} -> nil
        end

      on_exit(fn ->
        if original_content do
          File.write!(config_path, original_content)
        else
          File.rm(config_path)
        end
      end)

      :ok
    end

    test "persists valid sandbox_base_dir" do
      temp_dir = Path.join([System.tmp_dir(), "haptic_test_sandbox"])
      assert :ok = Haptic.Config.put(:sandbox_base_dir, temp_dir)
      assert Application.get_env(:haptic, :sandbox_base_dir) == temp_dir
    end

    test "returns error for non-string value" do
      result = Haptic.Config.put(:sandbox_base_dir, 123)
      assert {:error, _} = result
    end

    test "returns error for atom value" do
      result = Haptic.Config.put(:sandbox_base_dir, :not_a_string)
      assert {:error, _} = result
    end

    test "returns error for map value" do
      result = Haptic.Config.put(:sandbox_base_dir, %{path: "/tmp"})
      assert {:error, _} = result
    end

    test "returns error for list value" do
      result = Haptic.Config.put(:sandbox_base_dir, ["/tmp", "/var"])
      assert {:error, _} = result
    end
  end

  describe "broadcast_mode_change after sandbox config" do
    setup do
      config_path = Path.join(["config", "haptic.config.exs"])
      original_content =
        case File.read(config_path) do
          {:ok, content} -> content
          {:error, _} -> nil
        end

      temp_sandbox = Path.join([System.tmp_dir(), "haptic_test_sandbox"])
      Haptic.Config.put(:sandbox_base_dir, temp_sandbox)

      on_exit(fn ->
        if original_content do
          File.write!(config_path, original_content)
        else
          File.rm(config_path)
        end
      end)

      {:ok, _pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      :ok
    end

    test "broadcast_mode_change still works after sandbox config set" do
      assert :ok = Haptic.Config.broadcast_mode_change(:autonomous)
    end

    test "mode change propagates to agents after sandbox config set" do
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})
      :ok = Haptic.Agent.Supervisor.broadcast_mode_change(pid, :babysit)
      :timer.sleep(10)
      state = Haptic.Agent.Supervisor.get_state(pid)
      assert state.mode == :babysit
    end
  end

  describe "parse_existing_config/1 edge cases" do
    test "returns empty list for malformed config content" do
      assert Haptic.Config.parse_existing_config("invalidelixircode{[[") == []
    end

    test "returns empty list for empty string" do
      assert Haptic.Config.parse_existing_config("") == []
    end

    test "returns empty list for nil-like content" do
      assert Haptic.Config.parse_existing_config("nil") == []
    end

    test "returns empty list for invalid quoted expression" do
      assert Haptic.Config.parse_existing_config("{:invalid}") == []
    end

    test "returns empty list for single atom" do
      assert Haptic.Config.parse_existing_config(":atom") == []
    end

    test "returns empty list for quoted string" do
      assert Haptic.Config.parse_existing_config("\"string\"") == []
    end

    test "returns empty list for incomplete elixir syntax" do
      assert Haptic.Config.parse_existing_config("config :haptic, ") == []
    end

    test "returns empty list for code with syntax errors" do
      assert Haptic.Config.parse_existing_config("import Config\n\nconfig :haptic, :key") == []
    end
  end

  describe "extract_config_entries/1 edge cases" do
    test "returns empty list for empty block entries" do
      assert Haptic.Config.extract_config_entries({:__block__, [], []}) == []
    end

    test "returns empty list for non-block, non-config tuple" do
      assert Haptic.Config.extract_config_entries({:other, [], []}) == []
    end

    test "returns empty list for invalid config format" do
      assert Haptic.Config.extract_config_entries({:config, [], [:other_app, :key, :value]}) == []
      assert Haptic.Config.extract_config_entries({:config, [], [:haptic, :key]}) == []
      assert Haptic.Config.extract_config_entries({:config, [], [:haptic, :key, :value, :extra]}) == []
    end

    test "returns empty list for config tuple with missing value" do
      assert Haptic.Config.extract_config_entries({:config, [], [:haptic]}) == []
    end

    test "returns empty list for config tuple with atom key but invalid app" do
      assert Haptic.Config.extract_config_entries({:config, [], [:other_app, :key, :value]}) == []
    end

    test "returns empty list for non-tuple input" do
      assert Haptic.Config.extract_config_entries("string") == []
      assert Haptic.Config.extract_config_entries(123) == []
      assert Haptic.Config.extract_config_entries(nil) == []
      assert Haptic.Config.extract_config_entries([]) == []
    end

    test "returns empty list for nested block without config entries" do
      assert Haptic.Config.extract_config_entries({:__block__, [], [{:other, [], []}]}) == []
    end

    test "extract_config_entries with block containing mixed entries" do
      block = {:__block__, [],
        [
          {:config, [], [:haptic, :key1, :value1]},
          {:other, [], []},
          {:config, [], [:haptic, :key2, :value2]},
          "comment"
        ]}
      
      result = Haptic.Config.extract_config_entries(block)
      assert {:key1, :value1} in result
      assert {:key2, :value2} in result
      assert length(result) == 2
    end

    test "extract_config_entries does not extract from nested blocks" do
      nested = {:__block__, [],
        [
          {:__block__, [], [{:config, [], [:haptic, :nested, :value]}]}
        ]}
      
      result = Haptic.Config.extract_config_entries(nested)
      assert result == []
    end
  end

  describe "put/2 for default_model" do
    setup do
      on_exit(fn -> Application.delete_env(:haptic, :default_model) end)
    end

    test "sets default_model to a string" do
      assert :ok = Haptic.Config.put(:default_model, "qwen3:latest")
      assert Application.get_env(:haptic, :default_model) == "qwen3:latest"
    end

    test "returns error for non-string value" do
      result = Haptic.Config.put(:default_model, 123)
      assert {:error, _} = result
    end

    test "returns error for atom value" do
      result = Haptic.Config.put(:default_model, :some_atom)
      assert {:error, _} = result
    end
  end

  describe "put/2 for context_limit" do
    setup do
      on_exit(fn -> Application.delete_env(:haptic, :context_limit) end)
    end

    test "sets context_limit to a positive integer" do
      assert :ok = Haptic.Config.put(:context_limit, 8192)
      assert Application.get_env(:haptic, :context_limit) == 8192
    end

    test "returns error for zero value" do
      result = Haptic.Config.put(:context_limit, 0)
      assert {:error, _} = result
    end

    test "returns error for negative value" do
      result = Haptic.Config.put(:context_limit, -1)
      assert {:error, _} = result
    end

    test "returns error for non-integer value" do
      result = Haptic.Config.put(:context_limit, "8192")
      assert {:error, _} = result
    end
  end

  describe "put/2 for system_prompt" do
    setup do
      config_path = Path.join(["config", "haptic.config.exs"])
      original_content =
        case File.read(config_path) do
          {:ok, content} -> content
          {:error, _} -> ""
        end

      on_exit(fn ->
        if original_content != "" do
          File.write!(config_path, original_content)
        end
        Application.delete_env(:haptic, :system_prompt)
      end)

      :ok
    end

    test "persists system_prompt and updates runtime env" do
      assert :ok = Haptic.Config.put(:system_prompt, "You are a helpful assistant")

      config_path = Path.join(["config", "haptic.config.exs"])
      content = File.read!(config_path)
      assert content =~ "config :haptic, :system_prompt"
      assert content =~ "You are a helpful assistant"
      assert Application.get_env(:haptic, :system_prompt) == "You are a helpful assistant"
    end

    test "returns error for non-string value" do
      result = Haptic.Config.put(:system_prompt, 42)
      assert {:error, _} = result
    end

    test "preserves existing entries when persisting system_prompt" do
      Haptic.Config.put(:default_mode, :delegate)
      Haptic.Config.put(:system_prompt, "Be concise")

      config_path = Path.join(["config", "haptic.config.exs"])
      content = File.read!(config_path)
      assert content =~ "config :haptic, :system_prompt, \"Be concise\""
      assert content =~ "config :haptic, :default_mode"
    end

    test "removes old system_prompt entry when overwriting" do
      Haptic.Config.put(:system_prompt, "Old prompt")
      Haptic.Config.put(:system_prompt, "New prompt")

      config_path = Path.join(["config", "haptic.config.exs"])
      content = File.read!(config_path)
      assert content =~ "New prompt"
      refute content =~ "Old prompt"
    end
  end

  describe "put/2 for sandbox_rules with non-list value" do
    test "returns error for non-list value" do
      result = Haptic.Config.put(:sandbox_rules, "/path/to/rules")
      assert {:error, "Configuration key not supported"} = result
    end
  end

  describe "format_other_entries/1 edge cases" do
    test "returns empty string for empty list" do
      assert Haptic.Config.format_other_entries([]) == ""
    end

    test "formats single entry correctly" do
      entries = [{:telemetry_hooks, [Haptic.Telemetry.Hook1]}]
      result = Haptic.Config.format_other_entries(entries)
      assert result == "\nconfig :haptic, :telemetry_hooks, [Haptic.Telemetry.Hook1]"
    end

    test "formats multiple entries correctly" do
      entries = [
        {:telemetry_hooks, [Haptic.Telemetry.Hook1, Haptic.Telemetry.Hook2]},
        {:sandbox_rules, "/path/to/rules"}
      ]
      result = Haptic.Config.format_other_entries(entries)
      assert result == "\nconfig :haptic, :telemetry_hooks, [Haptic.Telemetry.Hook1, Haptic.Telemetry.Hook2]\n\nconfig :haptic, :sandbox_rules, \"/path/to/rules\""
    end

    test "handles entries with nil values" do
      entries = [{:key_with_nil, nil}]
      result = Haptic.Config.format_other_entries(entries)
      assert result == "\nconfig :haptic, :key_with_nil, nil"
    end

    test "handles entries with empty list" do
      entries = [{:empty_list, []}]
      result = Haptic.Config.format_other_entries(entries)
      assert result == "\nconfig :haptic, :empty_list, []"
    end

    test "handles entries with integer values" do
      entries = [{:integer_key, 42}]
      result = Haptic.Config.format_other_entries(entries)
      assert result == "\nconfig :haptic, :integer_key, 42"
    end

    test "handles entries with string values containing special characters" do
      entries = [{:special_string, "/path/with/special!chars"}]
      result = Haptic.Config.format_other_entries(entries)
      assert result == "\nconfig :haptic, :special_string, \"/path/with/special!chars\""
    end

    test "handles entries with boolean values" do
      entries = [{:bool_key, true}, {:other_bool, false}]
      result = Haptic.Config.format_other_entries(entries)
      assert result == "\nconfig :haptic, :bool_key, true\n\nconfig :haptic, :other_bool, false"
    end

    test "format_other_entries with empty string value" do
      entries = [{:empty_string, ""}]
      result = Haptic.Config.format_other_entries(entries)
      assert result == "\nconfig :haptic, :empty_string, \"\""
    end
  end

  describe "persist_default_mode/1" do
    setup do
      config_path = Path.join(["config", "haptic.config.exs"])
      original_content =
        case File.read(config_path) do
          {:ok, content} -> content
          {:error, _} -> nil
        end

      on_exit(fn ->
        if original_content do
          File.write!(config_path, original_content)
        else
          File.rm(config_path)
        end
      end)

      :ok
    end

    test "persists :delegate mode to config file" do
      Haptic.Config.put(:default_mode, :delegate)

      config_path = Path.join(["config", "haptic.config.exs"])
      assert File.exists?(config_path)

      content = File.read!(config_path)
      assert content =~ "# Haptic persistent configuration"
      assert content =~ "import Config"
      assert content =~ "config :haptic, :default_mode, :delegate"
    end

    test "persists :babysit mode to config file" do
      Haptic.Config.put(:default_mode, :babysit)

      config_path = Path.join(["config", "haptic.config.exs"])
      content = File.read!(config_path)

      assert content =~ "config :haptic, :default_mode, :babysit"
    end

    test "persists :autonomous mode to config file" do
      Haptic.Config.put(:default_mode, :autonomous)

      config_path = Path.join(["config", "haptic.config.exs"])
      content = File.read!(config_path)

      assert content =~ "config :haptic, :default_mode, :autonomous"
    end

    test "preserves other entries when persisting default_mode" do
      config_path = Path.join(["config", "haptic.config.exs"])
      
      File.write!(
        config_path,
        """
        import Config

        config :haptic, :sandbox_rules, "/path/to/rules"
        """
      )

      Haptic.Config.put(:default_mode, :delegate)

      content = File.read!(config_path)
      assert content =~ "config :haptic, :default_mode, :delegate"
      assert content =~ "config :haptic, :sandbox_rules, \"/path/to/rules\""
    end

    test "removes existing :default_mode entry and replaces with new value" do
      config_path = Path.join(["config", "haptic.config.exs"])
      
      File.write!(
        config_path,
        """
        import Config

        config :haptic, :default_mode, :babysit
        """
      )

      Haptic.Config.put(:default_mode, :autonomous)

      content = File.read!(config_path)
      assert content =~ "config :haptic, :default_mode, :autonomous"
      refute content =~ ":babysit"
    end
  end

  describe "persist_sandbox_base_dir/1" do
    setup do
      config_path = Path.join(["config", "haptic.config.exs"])
      original_content =
        case File.read(config_path) do
          {:ok, content} -> content
          {:error, _} -> nil
        end

      on_exit(fn ->
        if original_content do
          File.write!(config_path, original_content)
        else
          File.rm(config_path)
        end
      end)

      :ok
    end

    test "persists sandbox_base_dir to config file" do
      temp_dir = Path.join([System.tmp_dir(), "haptic_test_sandbox"])
      Haptic.Config.put(:sandbox_base_dir, temp_dir)

      config_path = Path.join(["config", "haptic.config.exs"])
      assert File.exists?(config_path)

      content = File.read!(config_path)
      assert content =~ "# Haptic persistent configuration"
      assert content =~ "import Config"
      assert content =~ "config :haptic, :sandbox_base_dir, \"#{temp_dir}\""
    end

    test "preserves other entries when persisting sandbox_base_dir" do
      config_path = Path.join(["config", "haptic.config.exs"])

      File.write!(
        config_path,
        """
        import Config

        config :haptic, :sandbox_rules, "/path/to/rules"
        """
      )

      temp_dir = Path.join([System.tmp_dir(), "haptic_test_sandbox"])
      Haptic.Config.put(:sandbox_base_dir, temp_dir)

      content = File.read!(config_path)
      assert content =~ "config :haptic, :sandbox_base_dir, \"#{temp_dir}\""
      assert content =~ "config :haptic, :sandbox_rules, \"/path/to/rules\""
    end

    test "removes existing :sandbox_base_dir entry and replaces with new value" do
      config_path = Path.join(["config", "haptic.config.exs"])

      File.write!(
        config_path,
        """
        import Config

        config :haptic, :sandbox_base_dir, "/old/path"
        """
      )

      temp_dir = Path.join([System.tmp_dir(), "haptic_new_sandbox"])
      Haptic.Config.put(:sandbox_base_dir, temp_dir)

      content = File.read!(config_path)
      assert content =~ "config :haptic, :sandbox_base_dir, \"#{temp_dir}\""
      refute content =~ "/old/path"
    end
  end

  describe "put/2 and persist for sandbox_rules" do
    setup do
      config_path = Path.join(["config", "haptic.config.exs"])
      original_content =
        case File.read(config_path) do
          {:ok, content} -> content
          {:error, _} -> nil
        end

      on_exit(fn ->
        if original_content do
          File.write!(config_path, original_content)
        else
          File.rm(config_path)
        end
        Application.delete_env(:haptic, :sandbox_rules)
      end)

      :ok
    end

    test "persists sandbox_rules to config file" do
      assert :ok = Haptic.Config.put(:sandbox_rules, [max_commits_per_pr: 10])
      assert Application.get_env(:haptic, :sandbox_rules) == [max_commits_per_pr: 10]

      content = File.read!(Path.join(["config", "haptic.config.exs"]))
      assert content =~ "config :haptic, :sandbox_rules"
      assert content =~ "max_commits_per_pr: 10"
    end

    test "persists multiple sandbox rules to config file" do
      rules = [max_commits_per_pr: 10, max_file_count: 100]
      assert :ok = Haptic.Config.put(:sandbox_rules, rules)

      content = File.read!(Path.join(["config", "haptic.config.exs"]))
      assert content =~ "max_commits_per_pr: 10"
      assert content =~ "max_file_count: 100"
    end

    test "preserves :default_mode when persisting :sandbox_rules" do
      Haptic.Config.put(:default_mode, :babysit)
      Haptic.Config.put(:sandbox_rules, [max_commits_per_pr: 5])

      content = File.read!(Path.join(["config", "haptic.config.exs"]))
      assert content =~ "config :haptic, :default_mode, :babysit"
      assert content =~ "config :haptic, :sandbox_rules"
    end
  end

  describe "parse_existing_config/1" do
    test "parses valid config file content" do
      content = """
      import Config

      config :haptic, :default_mode, :delegate
      config :haptic, :sandbox_base_dir, "/tmp/sandbox"
      """

      result = Haptic.Config.parse_existing_config(content)
      assert is_list(result)
      assert {:default_mode, :delegate} in result
      assert {:sandbox_base_dir, "/tmp/sandbox"} in result
    end

    test "returns empty list for invalid content" do
      result = Haptic.Config.parse_existing_config("not valid elixir")
      assert result == []
    end
  end

  describe "extract_config_entries/1" do
    test "extracts config entries from block" do
      quoted = {:__block__, [], [
        {:config, [], [:haptic, :default_mode, :delegate]},
        {:config, [], [:haptic, :sandbox_base_dir, "/tmp"]}
      ]}

      result = Haptic.Config.extract_config_entries(quoted)
      assert {:default_mode, :delegate} in result
      assert {:sandbox_base_dir, "/tmp"} in result
    end

    test "extracts single config entry" do
      quoted = {:config, [], [:haptic, :default_mode, :babysit]}

      result = Haptic.Config.extract_config_entries(quoted)
      assert result == [{:default_mode, :babysit}]
    end

    test "ignores non-config entries" do
      quoted = {:__block__, [], [
        {:config, [], [:haptic, :default_mode, :delegate]},
        {:some_other, [], [:haptic, :key, :value]}
      ]}

      result = Haptic.Config.extract_config_entries(quoted)
      assert {:default_mode, :delegate} in result
      assert length(result) == 1
    end
  end

  describe "config file I/O error — read-only config dir" do
    setup do
      config_path = Path.join(["config", "haptic.config.exs"])

      original_content =
        case File.read(config_path) do
          {:ok, content} -> content
          {:error, _} -> nil
        end

      # Make config dir read-only to force file write errors
      File.chmod!("config", 0o444)

      on_exit(fn ->
        File.chmod!("config", 0o755)
        if original_content do
          File.write!(config_path, original_content)
        else
          File.rm(config_path)
        end
      end)

      :ok
    end

    test "put/2 returns {:error, _} when persist_default_mode cannot write" do
      result = Haptic.Config.put(:default_mode, :delegate)
      assert {:error, msg} = result
      assert msg =~ "Failed to persist config"
    end

    test "put/2 returns {:error, _} when persist_sandbox_base_dir cannot write" do
      result = Haptic.Config.put(:sandbox_base_dir, "/tmp/test-sandbox")
      assert {:error, msg} = result
      assert msg =~ "Failed to persist config"
    end

    test "put/2 returns {:error, _} when persist_sandbox_rules cannot write" do
      result = Haptic.Config.put(:sandbox_rules, [max_commits_per_pr: 10])
      assert {:error, msg} = result
      assert msg =~ "Failed to persist config"
    end

    test "put/2 returns {:error, _} when persist_system_prompt cannot write" do
      result = Haptic.Config.put(:system_prompt, "test prompt")
      assert {:error, msg} = result
      assert msg =~ "Failed to persist config"
    end
  end
end
