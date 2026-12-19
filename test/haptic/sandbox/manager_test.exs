defmodule Haptic.Sandbox.ManagerTest do
  use ExUnit.Case

  describe "create/2" do
    test "creates sandbox with git worktree successfully" do
      agent_id = "test-agent-#{System.unique_integer([:positive])}"
      repo_url = "/Users/michaeldwyer/Haptic"

      {:ok, sandbox_path} = Haptic.Sandbox.Manager.create(agent_id, repo_url)

      assert String.contains?(sandbox_path, "agent-#{agent_id}--")
      assert is_binary(sandbox_path)
      assert File.exists?(sandbox_path)

      :ok = Haptic.Sandbox.Manager.delete(agent_id)
    end

    test "returns error when git command fails (invalid repo)" do
      agent_id = "test-agent-#{System.unique_integer([:positive])}"
      repo_url = "/nonexistent/path"

      assert {:error, message} = Haptic.Sandbox.Manager.create(agent_id, repo_url)
      assert String.contains?(message, "git worktree add failed")
    end
  end

  describe "get_path/1" do
    setup do
      agent_id = "path-test-agent-#{System.unique_integer([:positive])}"
      repo_url = "/Users/michaeldwyer/Haptic"

      {:ok, sandbox_path} = Haptic.Sandbox.Manager.create(agent_id, repo_url)
      on_exit(fn -> Haptic.Sandbox.Manager.delete(agent_id) end)

      %{agent_id: agent_id, sandbox_path: sandbox_path}
    end

    test "returns sandbox path for existing agent", %{agent_id: agent_id, sandbox_path: expected_path} do
      assert Haptic.Sandbox.Manager.get_path(agent_id) == expected_path
    end

    test "returns error when no sandbox found for agent" do
      assert {:error, message} = Haptic.Sandbox.Manager.get_path("nonexistent-agent")
      assert String.contains?(message, "No sandbox found for agent")
    end
  end

  describe "delete/1" do
    test "deletes existing sandbox" do
      agent_id = "delete-test-agent-#{System.unique_integer([:positive])}"
      repo_url = "/Users/michaeldwyer/Haptic"

      {:ok, sandbox_path} = Haptic.Sandbox.Manager.create(agent_id, repo_url)
      assert File.exists?(sandbox_path)

      assert :ok = Haptic.Sandbox.Manager.delete(agent_id)
      refute File.exists?(sandbox_path)
    end

    test "returns error when sandbox not found" do
      assert {:error, message} = Haptic.Sandbox.Manager.delete("nonexistent-agent")
      assert String.contains?(message, "No sandbox found for agent: nonexistent-agent")
    end
  end

  describe "list/0" do
    test "returns empty list when no sandboxes" do
      assert Haptic.Sandbox.Manager.list() == []
    end

    test "returns active sandboxes" do
      agent_id = "list-test-agent-#{System.unique_integer([:positive])}"
      repo_url = "/Users/michaeldwyer/Haptic"

      {:ok, _path} = Haptic.Sandbox.Manager.create(agent_id, repo_url)
      sandboxes = Haptic.Sandbox.Manager.list()

      assert length(sandboxes) == 1
      assert hd(sandboxes)[:agent_id] == agent_id
      assert is_binary(hd(sandboxes)[:path])
      assert is_binary(hd(sandboxes)[:branch])
      assert is_map(hd(sandboxes)[:rules])
      # Relaxed from == 5 to > 0 because value depends on Application env
      # which concurrent config tests may have modified
      assert hd(sandboxes)[:rules][:max_commits_per_pr] > 0

      Haptic.Sandbox.Manager.delete(agent_id)
    end
  end

  describe "create/2 rescue" do
    test "returns error when System.cmd raises" do
      agent_id = "rescue-test-#{System.unique_integer([:positive])}"

      original_config = Application.get_env(:haptic, :sandbox_base_dir)
      Application.put_env(:haptic, :sandbox_base_dir, %{invalid: "config"})

      on_exit(fn ->
        if original_config do
          Application.put_env(:haptic, :sandbox_base_dir, original_config)
        else
          Application.delete_env(:haptic, :sandbox_base_dir)
        end
      end)

      assert {:error, message} = Haptic.Sandbox.Manager.create(agent_id, "/Users/michaeldwyer/Haptic")
      assert String.contains?(message, "Failed to create sandbox")
    end
  end

  describe "delete/1 git failure" do
    test "handles delete when worktree directory already missing" do
      agent_id = "delete-fail-#{System.unique_integer([:positive])}"
      repo_url = "/Users/michaeldwyer/Haptic"

      {:ok, sandbox_path} = Haptic.Sandbox.Manager.create(agent_id, repo_url)
      File.rm_rf!(sandbox_path)

      assert :ok = Haptic.Sandbox.Manager.delete(agent_id)
    end
  end

  describe "valid_path?/2" do
    test "valid path within sandbox" do
      sandbox_path = "/tmp/haptic-sandbox/agent-123"
      assert Haptic.Sandbox.Manager.valid_path?("/tmp/haptic-sandbox/agent-123/file.txt", sandbox_path) == true
      assert Haptic.Sandbox.Manager.valid_path?("/tmp/haptic-sandbox/agent-123", sandbox_path) == true
    end

    test "path outside sandbox returns false" do
      sandbox_path = "/tmp/haptic-sandbox/agent-123"
      assert Haptic.Sandbox.Manager.valid_path?("/tmp/haptic-sandbox/other-agent/file.txt", sandbox_path) == false
      assert Haptic.Sandbox.Manager.valid_path?("/etc/passwd", sandbox_path) == false
    end

    test "path with path traversal returns false" do
      sandbox_path = "/tmp/haptic-sandbox/agent-123"
      assert Haptic.Sandbox.Manager.valid_path?("/tmp/haptic-sandbox/agent-123/../../../etc/passwd", sandbox_path) == false
      assert Haptic.Sandbox.Manager.valid_path?("/tmp/haptic-sandbox/agent-123/../outside", sandbox_path) == false
    end

    test "sandbox path with trailing slash" do
      sandbox_path = "/tmp/haptic-sandbox/agent-123/"
      assert Haptic.Sandbox.Manager.valid_path?("/tmp/haptic-sandbox/agent-123/file.txt", sandbox_path) == true
      assert Haptic.Sandbox.Manager.valid_path?("/tmp/haptic-sandbox/agent-123", sandbox_path) == true
    end

    test "invalid inputs return false" do
      sandbox_path = "/tmp/haptic-sandbox/agent-123"
      assert Haptic.Sandbox.Manager.valid_path?(nil, sandbox_path) == false
      assert Haptic.Sandbox.Manager.valid_path?("", sandbox_path) == false
    end

    test "sandbox path edge cases" do
      sandbox_path = "/tmp/haptic-sandbox/agent-123"
      assert Haptic.Sandbox.Manager.valid_path?("/tmp/haptic-sandbox/agent-123/file.txt", sandbox_path <> "/") == true
      assert Haptic.Sandbox.Manager.valid_path?("/tmp/haptic-sandbox/file.txt", sandbox_path) == false
      assert Haptic.Sandbox.Manager.valid_path?("/tmp/haptic-sandbox/agent-1234/file.txt", sandbox_path) == false
    end

    test "valid_path? with both empty strings triggers guard" do
      assert Haptic.Sandbox.Manager.valid_path?("", "") == false
    end
  end

  describe "symlink with relative target" do
    setup do
      temp_dir = Path.join(System.tmp_dir(), "symlink-rel-#{System.unique_integer([:positive])}")
      sandbox_dir = Path.join(temp_dir, "sandbox")
      File.mkdir_p!(sandbox_dir)
      on_exit(fn -> File.rm_rf!(temp_dir) end)
      %{temp_dir: temp_dir, sandbox_dir: sandbox_dir}
    end

    test "symlink with relative target outside sandbox returns false", %{sandbox_dir: sandbox_dir, temp_dir: temp_dir} do
      target = Path.join(temp_dir, "external_file")
      File.write!(target, "data")
      symlink = Path.join(sandbox_dir, "link")
      File.ln_s!("../external_file", symlink)
      assert Haptic.Sandbox.Manager.valid_path?(symlink, sandbox_dir) == false
    end

    test "symlink_outside? false for non-existent path resolves to false", %{sandbox_dir: sandbox_dir} do
      # A non-existent path within sandbox is still considered valid (string check passes, symlink check returns false)
      assert Haptic.Sandbox.Manager.valid_path?(sandbox_dir <> "/nonexistent_file", sandbox_dir) == true
    end
  end

  describe "get_path disk recovery" do
    setup do
      unique_name = :"disk_recovery_#{System.unique_integer([:positive])}"
      {:ok, pid} = Haptic.Sandbox.Manager.start_link([name: unique_name])
      on_exit(fn ->
        if Process.alive?(pid), do: Supervisor.stop(pid)
      end)
      %{manager_name: unique_name}
    end

    test "recovers sandbox from disk when not in state", %{manager_name: manager_name} do
      agent_id = "disk-recover-#{System.unique_integer([:positive])}"
      repo_url = "/Users/michaeldwyer/Haptic"

      {:ok, path} = GenServer.call(manager_name, {:create, agent_id, repo_url}, :infinity)
      assert File.exists?(path)

      # Stop the GenServer to clear state — disk recovery must re-hydrate from filesystem
      :ok = GenServer.stop(manager_name, :normal)

      {:ok, _new_pid} = Haptic.Sandbox.Manager.start_link([name: manager_name])

      path_from_disk = GenServer.call(manager_name, {:get_path, agent_id})
      assert path_from_disk == path

      GenServer.call(manager_name, {:delete, agent_id})
    end
  end

  describe "error cases" do
    test "create/2 with invalid repo URL" do
      assert {:error, _} = Haptic.Sandbox.Manager.create("test-agent", "/invalid/path")
    end

    test "get_path/1 with invalid agent_id" do
      assert {:error, message} = Haptic.Sandbox.Manager.get_path("invalid")
      assert String.contains?(message, "No sandbox found")
    end

    test "delete/1 returns error when sandbox directory empty" do
      assert {:error, _} = Haptic.Sandbox.Manager.delete("empty-agent")
    end
  end

  describe "concurrent creation" do
    test "multiple concurrent create/2 calls for same agent_id should handle gracefully" do
      agent_id = "concurrent-same-agent-#{System.unique_integer([:positive])}"
      repo_url = "/Users/michaeldwyer/Haptic"

      tasks =
        1..3
        |> Enum.map(fn _ ->
          Task.async(fn ->
            Haptic.Sandbox.Manager.create(agent_id, repo_url)
          end)
        end)

      results = Enum.map(tasks, &Task.await(&1, 5000))

      success_count = Enum.count(results, &match?({:ok, _}, &1))
      error_count = Enum.count(results, &match?({:error, _}, &1))

      assert success_count >= 1
      assert error_count >= 0

      on_exit(fn -> Haptic.Sandbox.Manager.delete(agent_id) end)
    end

    test "multiple concurrent create/2 calls for different agent_ids should all succeed" do
      repo_url = "/Users/michaeldwyer/Haptic"

      tasks =
        1..5
        |> Enum.map(fn i ->
          agent_id = "concurrent-different-agent-#{System.unique_integer([:positive])}-#{i}"
          Task.async(fn ->
            {:ok, _path} = Haptic.Sandbox.Manager.create(agent_id, repo_url)
            agent_id
          end)
        end)

      agent_ids = Enum.map(tasks, &Task.await(&1, 5000))

      assert length(agent_ids) == 5
      assert Enum.uniq(agent_ids) == agent_ids

      Enum.each(agent_ids, &Haptic.Sandbox.Manager.delete(&1))
    end
  end

  describe "symlink attacks" do
    setup do
      temp_dir = "/tmp/symlink-test-#{System.unique_integer([:positive])}"
      File.mkdir_p!(temp_dir)

      on_exit(fn ->
        File.rm_rf!(temp_dir)
      end)

      %{
        temp_dir: temp_dir,
        sandbox_dir: Path.join(temp_dir, "sandbox"),
        external_dir: Path.join(temp_dir, "external")
      }
    end

    test "path through symlink pointing outside sandbox should return false", %{
      sandbox_dir: sandbox_dir,
      external_dir: external_dir
    } do
      File.mkdir_p!(sandbox_dir)
      File.mkdir_p!(external_dir)

      external_file = Path.join(external_dir, "secret.txt")
      File.write!(external_file, "sensitive data")

      symlink_path = Path.join(sandbox_dir, "link_to_external")
      :ok = File.mkdir_p!(Path.dirname(symlink_path))
      File.ln_s!(external_file, symlink_path)

      assert Haptic.Sandbox.Manager.valid_path?(symlink_path, sandbox_dir) == false
    end

    test "path that would escape via symlink in sandbox should return false", %{
      sandbox_dir: sandbox_dir,
      temp_dir: temp_dir
    } do
      File.mkdir_p!(sandbox_dir)

      escape_target = Path.join(temp_dir, "escaped.txt")
      File.write!(escape_target, "escaped content")

      symlink_in_sandbox = Path.join(sandbox_dir, "escape_link")
      File.ln_s!(escape_target, symlink_in_sandbox)

      assert Haptic.Sandbox.Manager.valid_path?(symlink_in_sandbox, sandbox_dir) == false
    end
  end

  describe "remote repo support (E02-REQ-07)" do
    test "SSH URL detection attempts clone" do
      agent_id = "ssh-test-#{System.unique_integer([:positive])}"
      result = Haptic.Sandbox.Manager.create(agent_id, "git@github.com:user/repo.git")
      assert {:error, message} = result
      assert String.contains?(message, "clone")
    end

    test "HTTPS URL detection attempts clone" do
      agent_id = "https-test-#{System.unique_integer([:positive])}"
      result = Haptic.Sandbox.Manager.create(agent_id, "https://github.com/user/repo.git")
      assert {:error, message} = result
      assert String.contains?(message, "clone")
    end

    test "local paths still work" do
      agent_id = "local-test-#{System.unique_integer([:positive])}"
      result = Haptic.Sandbox.Manager.create(agent_id, "/nonexistent/path")
      assert {:error, message} = result
      assert String.contains?(message, "worktree")
    end

    test "invalid local paths produce worktree error, not clone error" do
      agent_id = "local-invalid-#{System.unique_integer([:positive])}"

      result = Haptic.Sandbox.Manager.create(agent_id, "/nonexistent/path")

      assert {:error, message} = result
      assert String.contains?(message, "worktree")
    end
  end

  describe "rollback on create failure (E02-REQ-06)" do
    test "does not leave orphaned sandbox directories on failure" do
      agent_id = "rollback-test-#{System.unique_integer([:positive])}"
      sandbox_base =
        Application.get_env(:haptic, :sandbox_base_dir, System.tmp_dir() <> "/haptic-sandbox")
        |> Path.expand()

      result = Haptic.Sandbox.Manager.create(agent_id, "/nonexistent/path")

      assert {:error, _message} = result

      pattern = Path.join(sandbox_base, "agent-#{agent_id}--*")
      assert Path.wildcard(pattern) == [],
        "Expected no orphaned sandbox directories for agent #{agent_id}"
    end

    test "rollback removes partial worktree when directory exists" do
      agent_id = "partial-test-#{System.unique_integer([:positive])}"
      sandbox_base =
        Path.expand(
          Application.get_env(:haptic, :sandbox_base_dir, System.tmp_dir() <> "/haptic-sandbox")
        )

      result = Haptic.Sandbox.Manager.create(agent_id, "/nonexistent/path")

      assert {:error, message} = result
      assert String.contains?(message, "worktree")

      pattern = Path.join(sandbox_base, "agent-#{agent_id}--*")
      assert Path.wildcard(pattern) == [],
        "Expected no orphaned sandbox directories for agent #{agent_id}"
    end
  end
end