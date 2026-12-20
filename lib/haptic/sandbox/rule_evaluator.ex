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

    with {:ok, commit_count, changeset} <- gather_metrics(sandbox_path) do
      changeset_info = Map.take(changeset, [:files, :diff_text])
      byte_size = Map.get(changeset, :byte_size, 0)
      age_seconds = now - sandbox_created_at

      cond do
        commit_count >= rules.max_commits_per_pr ->
          {:pr_needed, Map.merge(%{reason: :max_commits_exceeded, commit_count: commit_count, threshold: rules.max_commits_per_pr}, changeset_info)}

        age_seconds >= rules.max_age_minutes * 60 ->
          {:pr_needed, Map.merge(%{reason: :max_age_exceeded, age_minutes: div(age_seconds, 60), threshold: rules.max_age_minutes}, changeset_info)}

        changeset.file_count >= rules.max_file_count ->
          {:pr_needed, Map.merge(%{reason: :max_files_exceeded, file_count: changeset.file_count, threshold: rules.max_file_count}, changeset_info)}

        byte_size >= rules.max_changeset_size_mb * 1024 * 1024 ->
          {:pr_needed, Map.merge(%{reason: :max_size_exceeded, size_bytes: byte_size, threshold: rules.max_changeset_size_mb}, changeset_info)}

        true ->
          :ok
      end
    end
  rescue
    e -> {:error, "Rule evaluation failed: #{inspect(e)}"}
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
    case System.cmd("git", ["-C", sandbox_path, "rev-list", "--count", "HEAD", "--not", "--remotes"]) do
      {result, 0} ->
        {:ok, String.to_integer(String.trim(result))}

      {_err, _code} ->
        {:ok, 0}
    end
  rescue
    _ -> {:ok, 0}
  end

  defp analyze_changeset(sandbox_path) do
    with {:ok, diff_metrics} <- parse_diff_stat(sandbox_path),
         {:ok, byte_size} <- measure_diff_bytes(sandbox_path),
         {:ok, files} <- list_changed_files(sandbox_path),
         {:ok, diff_text} <- get_diff_text(sandbox_path) do
      {:ok, Map.merge(diff_metrics, %{byte_size: byte_size, files: files, diff_text: diff_text})}
    else
      {:error, _} = error -> error
    end
  rescue
    _ -> {:error, "Failed to analyze changeset"}
  end

  defp list_changed_files(sandbox_path) do
    case System.cmd("git", ["-C", sandbox_path, "diff", "--name-only", "HEAD"]) do
      {output, 0} ->
        files = String.split(String.trim(output), "\n") |> Enum.filter(&(&1 != ""))
        {:ok, files}

      {_err, _code} ->
        {:ok, []}
    end
  rescue
    _ -> {:ok, []}
  end

  defp get_diff_text(sandbox_path) do
    case System.cmd("git", ["-C", sandbox_path, "diff", "HEAD"]) do
      {output, 0} ->
        {:ok, output}

      {_err, _code} ->
        {:ok, ""}
    end
  rescue
    _ -> {:ok, ""}
  end

  defp parse_diff_stat(sandbox_path) do
    case System.cmd("git", ["-C", sandbox_path, "diff", "--stat", "HEAD"]) do
      {output, 0} ->
        {:ok, do_parse_diff_stat(output)}

      {_err, _code} ->
        {:error, "Failed to analyze changeset"}
    end
  rescue
    _ -> {:error, "Failed to analyze changeset"}
  end

  defp measure_diff_bytes(sandbox_path) do
    case System.cmd("git", ["-C", sandbox_path, "diff", "HEAD"]) do
      {output, 0} ->
        {:ok, byte_size(output)}

      {_err, _code} ->
        {:ok, 0}
    end
  rescue
    _ -> {:ok, 0}
  end

  @doc false
  def do_parse_diff_stat(output) when is_binary(output) do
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

  @doc false
  def parse_file_count(line) do
    case Regex.run(~r/(\d+) files? changed/, line) do
      [_, count] -> String.to_integer(count)
      nil -> 0
    end
  end

  @doc false
  def parse_change_counts(line) do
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
end