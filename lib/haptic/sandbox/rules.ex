defmodule Haptic.Sandbox.Rules do
  @moduledoc """
  Sandbox rule configuration.

  Defines configurable thresholds for PR-style sandbox workflows.
  Rules are snapshotted at sandbox creation time and evaluated by S03.

  ## Fields

    - `max_commits_per_pr` (integer, default: 5)
    - `max_changeset_size_mb` (integer, default: 10)
    - `max_file_count` (integer, default: 50)
    - `max_age_minutes` (integer, default: 60)
    - `file_patterns_to_include` (list of strings, default: [])
    - `file_patterns_to_skip` (list of strings, default: [])
    - `tool_categories_requiring_pr` (list of atoms, default: [:write, :delete, :modify])
  """

  defstruct [
    :max_commits_per_pr,
    :max_changeset_size_mb,
    :max_file_count,
    :max_age_minutes,
    :file_patterns_to_include,
    :file_patterns_to_skip,
    :tool_categories_requiring_pr
  ]

  @defaults [
    max_commits_per_pr: 5,
    max_changeset_size_mb: 10,
    max_file_count: 50,
    max_age_minutes: 60,
    file_patterns_to_include: [],
    file_patterns_to_skip: [],
    tool_categories_requiring_pr: [:write, :delete, :modify]
  ]

  @doc """
  Creates a new Rules struct with defaults merged with the given opts.

  ## Examples

      iex> Haptic.Sandbox.Rules.new(max_commits_per_pr: 10)
      %Haptic.Sandbox.Rules{max_commits_per_pr: 10, max_changeset_size_mb: 10, ...}

  """
  def new(opts \\ []) do
    struct(__MODULE__, Keyword.merge(@defaults, opts))
  end

  @doc """
  Returns the list of rule names and their type descriptions.

  ## Examples

      iex> Haptic.Sandbox.Rules.allowed_rules()
      [max_commits_per_pr: {:integer, "Maximum commits before PR is required"}, ...]

  """
  def allowed_rules do
    [
      max_commits_per_pr: {:integer, "Maximum commits before PR is required"},
      max_changeset_size_mb: {:integer, "Maximum changeset size in MB before PR is required"},
      max_file_count: {:integer, "Maximum file count before PR is required"},
      max_age_minutes: {:integer, "Maximum age in minutes before PR is required"},
      file_patterns_to_include:
        {:list, "Glob patterns for files to include in PR evaluation (comma-separated)"},
      file_patterns_to_skip:
        {:list, "Glob patterns for files to skip in PR evaluation (comma-separated)"},
      tool_categories_requiring_pr:
        {:atom_list, "Tool categories requiring PR (comma-separated: read, write, delete, modify)"}
    ]
  end

  @doc """
  Validates a Rules struct. Returns `:ok` or `{:error, errors}`.

  ## Examples

      iex> Haptic.Sandbox.Rules.validate(Haptic.Sandbox.Rules.new(max_commits_per_pr: -1))
      {:error, [{:max_commits_per_pr, "must be a positive integer"}]}

      iex> Haptic.Sandbox.Rules.validate(Haptic.Sandbox.Rules.new())
      :ok

  """
  def validate(rules) do
    errors =
      []
      |> check_positive(:max_commits_per_pr, rules.max_commits_per_pr)
      |> check_positive(:max_changeset_size_mb, rules.max_changeset_size_mb)
      |> check_positive(:max_file_count, rules.max_file_count)
      |> check_positive(:max_age_minutes, rules.max_age_minutes)
      |> check_is_list(:file_patterns_to_include, rules.file_patterns_to_include)
      |> check_is_list(:file_patterns_to_skip, rules.file_patterns_to_skip)
      |> check_is_list(:tool_categories_requiring_pr, rules.tool_categories_requiring_pr)

    if errors == [], do: :ok, else: {:error, errors}
  end

  defp check_positive(errors, _field, value) when is_integer(value) and value > 0 do
    errors
  end

  defp check_positive(errors, field, _value) do
    [{field, "must be a positive integer"} | errors]
  end

  defp check_is_list(errors, _field, value) when is_list(value) do
    errors
  end

  defp check_is_list(errors, field, _value) do
    [{field, "must be a list"} | errors]
  end
end