defmodule Haptic.Sandbox.ManagerTest do
  use ExUnit.Case

  describe "create/2" do
    test "creates sandbox with git worktree successfully" do
      agent_id = "test-agent-#{System.unique_integer([:positive])}"
      repo_url = "/Users/michaeldwyer/Haptic"

      {:ok, sandbox_path} = Haptic.Sandbox.Manager.create(agent_id, repo_url)

      assert String.contains?(sandbox_path, "agent-#{agent_id}-")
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

    test "raises error when no sandbox found for agent" do
      assert_raise RuntimeError, fn ->
        Haptic.Sandbox.Manager.get_path("nonexistent-agent")
      end
    end
  end

  describe "delete/1" do
    test "deletes existing sandbox" do
      agent_id = "delete-test-agent-#{System.unique_integer([:positive])}"
      repo_url = "/Users/michaeldwyer/Haptic"

      {:ok, sandbox_path} = Haptic.Sandbox.Manager.create(agent_id, repo_url)
      assert File.exists?(sandbox_path)

      assert :ok = Haptic.Sandbox.Manager.delete(agent_id)
      assert not File.exists?(sandbox_path)
    end

    test "returns error when sandbox not found" do
      assert {:error, message} = Haptic.Sandbox.Manager.delete("nonexistent-agent")
      assert String.contains?(message, "No sandbox found for agent: nonexistent-agent")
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
  end

  describe "error cases" do
    test "create/2 with invalid repo URL" do
      assert {:error, _} = Haptic.Sandbox.Manager.create("test-agent", "/invalid/path")
    end

    test "get_path/1 with invalid agent_id format" do
      assert_raise RuntimeError, fn ->
        Haptic.Sandbox.Manager.get_path("invalid")
      end
    end

    test "delete/1 returns error when sandbox directory empty" do
      assert {:error, _} = Haptic.Sandbox.Manager.delete("empty-agent")
    end
  end
end
