defmodule Haptic.Sandbox.PRCreatorTest do
  use ExUnit.Case, async: true

  alias Haptic.Sandbox.PRCreator
  alias Haptic.Sandbox.Rules

  describe "build_payload/3" do
    test "returns nil when result is :ok" do
      sandbox_info = %{agent_id: "agent-1", path: "/tmp/sandbox", branch: "haptic/agent-1--123"}
      assert nil == PRCreator.build_payload(sandbox_info, :ok, Rules.new())
    end

    test "builds payload for max_commits_exceeded" do
      sandbox_info = %{agent_id: "agent-1", path: "/tmp/sandbox", branch: "haptic/agent-1--123", files: ["a.txt", "b.txt"]}
      rules = Rules.new(max_commits_per_pr: 5)
      details = %{reason: :max_commits_exceeded, commit_count: 6, threshold: 5}

      payload = PRCreator.build_payload(sandbox_info, {:pr_needed, details}, rules)

      assert payload.agent_id == "agent-1"
      assert payload.title =~ "Max commits exceeded"
      assert payload.body =~ "6 commits have been made"
      assert payload.threshold == :max_commits_exceeded
      assert payload.sandbox_path == "/tmp/sandbox"
    end

    test "builds payload for max_age_exceeded" do
      sandbox_info = %{agent_id: "agent-2", path: "/tmp/sandbox2", branch: "haptic/agent-2--456"}
      rules = Rules.new(max_age_minutes: 60)
      details = %{reason: :max_age_exceeded, age_minutes: 120, threshold: 60}

      payload = PRCreator.build_payload(sandbox_info, {:pr_needed, details}, rules)

      assert payload.agent_id == "agent-2"
      assert payload.title =~ "Sandbox age exceeded"
      assert payload.body =~ "age is 120 minutes"
    end

    test "builds payload for max_files_exceeded" do
      sandbox_info = %{agent_id: "agent-3", path: "/tmp/sbox", branch: "haptic/agent-3--789"}
      rules = Rules.new(max_file_count: 50)
      details = %{reason: :max_files_exceeded, file_count: 60, threshold: 50}

      payload = PRCreator.build_payload(sandbox_info, {:pr_needed, details}, rules)

      assert payload.agent_id == "agent-3"
      assert payload.title =~ "Max files exceeded"
      assert payload.body =~ "60 files have been modified"
    end

    test "builds payload for max_size_exceeded" do
      sandbox_info = %{agent_id: "agent-4", path: "/tmp/sbox", branch: "haptic/agent-4--000"}
      rules = Rules.new(max_changeset_size_mb: 10)
      details = %{reason: :max_size_exceeded, size_bytes: 15 * 1024 * 1024, threshold: 10}

      payload = PRCreator.build_payload(sandbox_info, {:pr_needed, details}, rules)

      assert payload.agent_id == "agent-4"
      assert payload.title =~ "Changeset size exceeded"
      assert payload.body =~ "15MB"
    end

    test "includes branch and sandbox path in payload" do
      sandbox_info = %{agent_id: "agent-5", path: "/tmp/s5", branch: "haptic/agent-5--999"}
      rules = Rules.new()
      details = %{reason: :max_commits_exceeded, commit_count: 6, threshold: 5}

      payload = PRCreator.build_payload(sandbox_info, {:pr_needed, details}, rules)

      assert payload.branch == "haptic/agent-5--999"
      assert payload.sandbox_path == "/tmp/s5"
    end
  end
end