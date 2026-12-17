defmodule Haptic.Sandbox.RemoteAuthTest do
  use ExUnit.Case, async: true

  alias Haptic.Sandbox.RemoteAuth

  describe "remote_url?/1" do
    test "returns true for HTTPS URLs" do
      assert RemoteAuth.remote_url?("https://github.com/user/repo.git")
      assert RemoteAuth.remote_url?("https://gitlab.com/user/repo.git")
    end

    test "returns true for SSH URLs" do
      assert RemoteAuth.remote_url?("git@github.com:user/repo.git")
      assert RemoteAuth.remote_url?("ssh://git@github.com/user/repo.git")
    end

    test "returns false for local paths" do
      refute RemoteAuth.remote_url?("/local/path/to/repo")
      refute RemoteAuth.remote_url?("./relative/path")
      refute RemoteAuth.remote_url?("just-a-name")
    end

    test "returns false for empty string" do
      refute RemoteAuth.remote_url?("")
    end
  end

  describe "host_from_url/1" do
    test "extracts host from HTTPS URL" do
      assert RemoteAuth.host_from_url("https://github.com/user/repo.git") == "github.com"
      assert RemoteAuth.host_from_url("https://gitlab.com/user/repo.git") == "gitlab.com"
    end

    test "extracts host from SSH URL" do
      assert RemoteAuth.host_from_url("git@github.com:user/repo.git") == "github.com"
      assert RemoteAuth.host_from_url("git@gitlab.com:user/repo.git") == "gitlab.com"
    end

    test "extracts host from SSH:// URL" do
      assert RemoteAuth.host_from_url("ssh://git@github.com/user/repo.git") == "github.com"
    end

    test "returns nil for local paths" do
      assert RemoteAuth.host_from_url("/local/path") == nil
    end

    test "returns nil for malformed SSH URL with multiple @" do
      assert RemoteAuth.host_from_url("git@foo@bar:repo.git") == nil
    end

    test "returns nil for invalid URL" do
      assert RemoteAuth.host_from_url("") == nil
    end
  end

  describe "discover_ssh_keys/0" do
    test "returns list of discovered SSH keys" do
      keys = RemoteAuth.discover_ssh_keys()

      assert is_list(keys)
      Enum.each(keys, fn {name, path} ->
        assert is_binary(name)
        assert is_binary(path)
        assert String.starts_with?(name, "id_")
        assert File.exists?(path)
      end)
    end
  end

  describe "git_ssh_command/1" do
    test "returns nil when no SSH keys exist" do
      # Should return a binary if keys exist, nil otherwise
      result = RemoteAuth.git_ssh_command("github.com")
      assert result == nil or String.starts_with?(result, "ssh")
    end

    test "uses configured SSH key for host" do
      Application.put_env(:haptic, :ssh_keys, %{"github.com" => "~/.ssh/id_ed25519"})

      result = RemoteAuth.git_ssh_command("github.com")

      if File.exists?(Path.expand("~/.ssh/id_ed25519")) do
        assert String.starts_with?(result, "ssh -i")
        assert String.contains?(result, "id_ed25519")
      else
        assert result == nil
      end

      Application.delete_env(:haptic, :ssh_keys)
    end

    test "uses discovered SSH keys when none configured for host" do
      Application.put_env(:haptic, :ssh_keys, %{})
      result = RemoteAuth.git_ssh_command("github.com")

      discovered = RemoteAuth.discover_ssh_keys()
      if discovered != [] do
        assert String.starts_with?(result, "ssh -i")
      else
        assert result == nil
      end

      Application.delete_env(:haptic, :ssh_keys)
    end

    test "returns nil when configured key does not exist" do
      Application.put_env(:haptic, :ssh_keys, %{"github.com" => "~/.ssh/nonexistent_key_file_xyz"})
      assert RemoteAuth.git_ssh_command("github.com") == nil
      Application.delete_env(:haptic, :ssh_keys)
    end
  end

  describe "authenticated_url/1" do
    test "returns URL unchanged when no PAT configured" do
      url = "https://github.com/user/repo.git"
      assert RemoteAuth.authenticated_url(url) == url
    end

    test "adds PAT to HTTPS URL" do
      Application.put_env(:haptic, :pat_tokens, %{"github.com" => "ghp_test123"})

      result = RemoteAuth.authenticated_url("https://github.com/user/repo.git")
      assert result == "https://ghp_test123@github.com/user/repo.git"

      Application.delete_env(:haptic, :pat_tokens)
    end

    test "returns URL unchanged for local paths" do
      assert RemoteAuth.authenticated_url("/local/path") == "/local/path"
    end

    test "returns URL unchanged for SSH URLs" do
      Application.put_env(:haptic, :pat_tokens, %{"github.com" => "ghp_test123"})

      assert RemoteAuth.authenticated_url("git@github.com:user/repo.git") == "git@github.com:user/repo.git"

      Application.delete_env(:haptic, :pat_tokens)
    end
  end
end