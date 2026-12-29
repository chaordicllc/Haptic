defmodule Haptic.Sandbox.RuleEvaluatorTest do
  use ExUnit.Case, async: false

  alias Haptic.Sandbox.RuleEvaluator
  alias Haptic.Sandbox.Rules

  describe "evaluate/3" do
    test "returns :ok when all thresholds are below limits" do
      in_temp_repo fn repo_path ->
        rules = Rules.new(max_commits_per_pr: 10, max_file_count: 50, max_changeset_size_mb: 10, max_age_minutes: 60)
        created_at = System.os_time(:second)

        assert :ok = RuleEvaluator.evaluate(repo_path, created_at, rules)
      end
    end

    test "returns pr_needed when max_commits_per_pr exceeded" do
      in_temp_repo_with_commits 6, fn repo_path ->
        rules = Rules.new(max_commits_per_pr: 5)
        created_at = System.os_time(:second)

        result = RuleEvaluator.evaluate(repo_path, created_at, rules)
        assert {:pr_needed, details} = result
        assert details.reason == :max_commits_exceeded
      end
    end

    test "returns pr_needed when max_age_minutes exceeded" do
      in_temp_repo fn repo_path ->
        rules = Rules.new(max_age_minutes: 0)
        created_at = System.os_time(:second) - 120

        result = RuleEvaluator.evaluate(repo_path, created_at, rules)
        assert {:pr_needed, details} = result
        assert details.reason == :max_age_exceeded
      end
    end

    test "returns pr_needed when max_file_count exceeded" do
      in_temp_repo fn repo_path ->
        1..51 |> Enum.each(fn i ->
          File.write!(Path.join(repo_path, "file#{i}.txt"), "content")
          System.cmd("git", ["-C", repo_path, "add", "."])
        end)

        rules = Rules.new(max_file_count: 50)
        created_at = System.os_time(:second)

        result = RuleEvaluator.evaluate(repo_path, created_at, rules)
        assert {:pr_needed, details} = result
        assert details.reason == :max_files_exceeded
      end
    end

    test "returns pr_needed when max_changeset_size_mb exceeded" do
      in_temp_repo fn repo_path ->
        File.write!(Path.join(repo_path, "big_file.dat"), String.duplicate("x", 2048))
        System.cmd("git", ["-C", repo_path, "add", "."])

        rules = Rules.new(max_changeset_size_mb: 0)
        created_at = System.os_time(:second)

        result = RuleEvaluator.evaluate(repo_path, created_at, rules)
        assert {:pr_needed, details} = result
        assert details.reason == :max_size_exceeded
      end
    end

    test "returns :ok when no uncommitted changes" do
      in_temp_repo fn repo_path ->
        File.write!(Path.join(repo_path, "tracked.txt"), "content")
        System.cmd("git", ["-C", repo_path, "add", "."])
        System.cmd("git", ["-C", repo_path, "commit", "-m", "initial"])
        System.cmd("git", ["-C", repo_path, "rm", "tracked.txt"])
        System.cmd("git", ["-C", repo_path, "commit", "-m", "remove"])

        rules = Rules.new(max_commits_per_pr: 10, max_file_count: 50)
        created_at = System.os_time(:second)

        assert :ok = RuleEvaluator.evaluate(repo_path, created_at, rules)
      end
    end

    test "returns error for non-existent sandbox path" do
      rules = Rules.new()
      created_at = System.os_time(:second)

      assert {:error, _} = RuleEvaluator.evaluate("/nonexistent/path", created_at, rules)
    end
  end

  describe "do_parse_diff_stat/1" do
    test "returns zeroes for nil last_line (empty diff output)" do
      result = RuleEvaluator.do_parse_diff_stat("")
      assert result == %{file_count: 0, insertions: 0, deletions: 0, total_size: 0}
    end

    test "parses diff stat with only insertions" do
      output = " 1 file changed, 3 insertions(+)"
      result = RuleEvaluator.do_parse_diff_stat(output)
      assert result.file_count == 1
      assert result.insertions == 3
      assert result.deletions == 0
    end

    test "parse_change_counts captures deletion regex branch" do
      output = " 1 file changed, 2 deletions(-)"
      result = RuleEvaluator.do_parse_diff_stat(output)
      assert result.file_count == 1
      assert result.insertions == 0
      assert result.deletions == 2
    end

    test "parse_change_counts captures both insertions and deletions" do
      output = " 1 file changed, 5 insertions(+), 3 deletions(-)"
      result = RuleEvaluator.do_parse_diff_stat(output)
      assert result.insertions == 5
      assert result.deletions == 3
    end
  end

  describe "evaluate/3 — clean repo state" do
    test "returns :ok for a git repo with no changes at HEAD" do
      in_temp_repo fn repo_path ->
        rules = Rules.new(max_commits_per_pr: 10, max_file_count: 50)
        created_at = System.os_time(:second)

        assert :ok = RuleEvaluator.evaluate(repo_path, created_at, rules)
      end
    end
  end

  describe "parse_file_count/1" do
    test "returns 0 for line without file count" do
      assert RuleEvaluator.parse_file_count("nothing changed") == 0
      assert RuleEvaluator.parse_file_count("") == 0
    end

    test "parses file count from standard format" do
      assert RuleEvaluator.parse_file_count(" 1 file changed, 3 insertions(+)") == 1
      assert RuleEvaluator.parse_file_count(" 3 files changed, 10 insertions(+)") == 3
    end
  end

  describe "parse_change_counts/1" do
    test "returns zero for both when no insertions or deletions" do
      assert RuleEvaluator.parse_change_counts(" 1 file changed") == {0, 0}
      assert RuleEvaluator.parse_change_counts("") == {0, 0}
    end

    test "parses only insertions" do
      assert RuleEvaluator.parse_change_counts(" 1 file changed, 5 insertions(+)") == {5, 0}
    end

    test "parses only deletions" do
      assert RuleEvaluator.parse_change_counts(" 1 file changed, 3 deletions(-)") == {0, 3}
    end

    test "parses both insertions and deletions" do
      assert RuleEvaluator.parse_change_counts(" 1 file changed, 5 insertions(+), 3 deletions(-)") == {5, 3}
    end
  end

  defp in_temp_repo(fun) do
    path = Path.join(System.tmp_dir(), "rule_eval_test_#{System.unique_integer([:positive])}")
    File.mkdir_p!(path)
    System.cmd("git", ["-C", path, "init"])
    System.cmd("git", ["-C", path, "config", "user.email", "test@test.com"])
    System.cmd("git", ["-C", path, "config", "user.name", "Test"])
    File.write!(Path.join(path, ".gitkeep"), "")
    System.cmd("git", ["-C", path, "add", "."])
    System.cmd("git", ["-C", path, "commit", "-m", "initial"])
    on_exit(fn -> File.rm_rf!(path) end)
    fun.(path)
  end

  defp in_temp_repo_with_commits(count, fun) do
    remote_path = Path.join(System.tmp_dir(), "rule_eval_remote_#{System.unique_integer([:positive])}")
    File.mkdir_p!(remote_path)
    System.cmd("git", ["-C", remote_path, "init", "--bare"])

    in_temp_repo fn path ->
      branch =
        case System.cmd("git", ["-C", path, "branch", "--show-current"]) do
          {name, 0} -> String.trim(name)
          _ -> "main"
        end

      System.cmd("git", ["-C", path, "remote", "add", "origin", remote_path])
      System.cmd("git", ["-C", path, "push", "-u", "origin", branch])

      1..count |> Enum.each(fn i ->
        File.write!(Path.join(path, "file#{i}.txt"), "content #{i}")
        System.cmd("git", ["-C", path, "add", "."])
        System.cmd("git", ["-C", path, "commit", "-m", "commit #{i}"])
      end)

      fun.(path)
      File.rm_rf!(remote_path)
    end
  end
end