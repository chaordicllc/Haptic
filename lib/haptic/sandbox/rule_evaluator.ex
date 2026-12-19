defmodule Haptic.Sandbox.RuleEvaluator do
  @moduledoc """
  Evaluates sandbox changes against configured PR rules.

  Analyzes the sandbox worktree by running git commands to measure
  the changeset, count unpushed commits, and check sandbox age.
  """

  @doc """
  Evaluates a sandbox against rules.

  Returns `:ok` if no threshold is exceeded, or `{:pr_needed, details}` with
  the reason and changeset data, or `{:error, message}` on git failure.
  """
  def evaluate(sandbox_path, sandbox_created_at, rules) do
    now = System.os_time(:second)

    with {:ok, commit_count, changeset} <- gather_metrics(sandbox_path),
         :ok <- check_commit_count(rules, commit_count),
         :ok <- check_age(rules, sandbox_created_at, now) do
      check_changeset(rules, changeset)
    end
  rescue
    _ -> {:error, "Rule evaluation failed"}
  end

  defp gather_metrics(sandbox_path) do
    with {:ok, commit_count} <- count_commits(sandbox_path),
         {:ok, changeset} <- analyze_changeset(sandbox_path) do
      {:ok, commit_count, changeset}
    else
      {:error, _} = error -> error
    end
  end

  defp count_commits(sandbox_path) do
    case System.cmd("git", ["-C", sandbox_path, "rev-list", "--count", "HEAD", "--not", "--remotes=origin"]) do
      {result, 0} ->
        {:ok, String.to_integer(String.trim(result))}

      {_err, _code} ->
        {:ok, 0}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp analyze_changeset(sandbox_path) do
    case System.cmd("git", ["-C", sandbox_path, "diff", "--stat", "HEAD"]) do
      {output, 0} ->
        {:ok, parse_diff_stat(output)}

      {_err, _code} ->
        {:error, "Failed to analyze changeset"}
    end
  rescue
    _ -> {:error, "Failed to analyze changeset"}
  end

  defp parse_diff_stat(output) when is_binary(output) do
    lines = String.split(String.trim(output), "\n")

    case List.last(lines) do
      nil ->
        %{file_count: 0, insertions: 0, deletions: 0, total_size: 0}

      last_line ->
        file_count = parse_file_count(last_line)
        {insertions, deletions} = parse_change_counts(last_line)
        %{file_count: file_count, insertions: insertions, deletions: deletions,
          total_size: insertions + deletions}
    end
  end

  defp parse_file_count(line) do
    case Regex.run(~r/(\d+) files? changed/, line) do
      [_, count] -> String.to_integer(count)
      nil -> 0
    end
  end

  defp parse_change_counts(line) do
    insertions =
      case Regex.run(~r/(\d+) insertion/, line) do
        [_, count] -> String.to_integer(count)
        nil -> 0
      end

    deletions =
      case Regex.run(~r/(\d+) deletion/, line) do
        [_, count] -> String.to_integer(count)
        nil -> 0
      end

    {insertions, deletions}
  end

  defp check_commit_count(rules, commit_count) do
    if commit_count >= rules.max_commits_per_pr do
      {:pr_needed, %{reason: :max_commits_exceeded, commit_count: commit_count, threshold: rules.max_commits_per_pr}}
    else
      :ok
    end
  end

  defp check_age(rules, created_at, now) do
    age_seconds = now - created_at
    max_age_seconds = rules.max_age_minutes * 60

    if age_seconds >= max_age_seconds do
      {:pr_needed, %{reason: :max_age_exceeded, age_minutes: div(age_seconds, 60), threshold: rules.max_age_minutes}}
    else
      :ok
    end
  end

  defp check_changeset(rules, changeset) do
    cond do
      changeset.file_count >= rules.max_file_count ->
        {:pr_needed, %{reason: :max_files_exceeded, file_count: changeset.file_count, threshold: rules.max_file_count}}

      changeset.total_size >= rules.max_changeset_size_mb * 1024 * 1024 ->
        {:pr_needed, %{reason: :max_size_exceeded, size_bytes: changeset.total_size, threshold: rules.max_changeset_size_mb}}

      true ->
        :ok
    end
  end
end