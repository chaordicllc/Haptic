defmodule Haptic.Sandbox.RulesTest do
  use ExUnit.Case, async: true

  alias Haptic.Sandbox.Rules

  describe "new/1" do
    test "creates with defaults when no opts given" do
      rules = Rules.new()
      assert rules.max_commits_per_pr == 5
      assert rules.max_changeset_size_mb == 10
      assert rules.max_file_count == 50
      assert rules.max_age_minutes == 60
      assert rules.file_patterns_to_include == []
      assert rules.file_patterns_to_skip == []
      assert rules.tool_categories_requiring_pr == [:write, :delete, :modify]
    end

    test "merges given opts with defaults" do
      rules = Rules.new(max_commits_per_pr: 10, max_file_count: 100)
      assert rules.max_commits_per_pr == 10
      assert rules.max_changeset_size_mb == 10
      assert rules.max_file_count == 100
    end
  end

  describe "allowed_rules/0" do
    test "returns list of tuples with name, type, and description" do
      rules = Rules.allowed_rules()
      assert is_list(rules)

      Enum.each(rules, fn {name, {type, desc}} ->
        assert is_atom(name)
        assert type in [:integer, :list, :atom_list]
        assert is_binary(desc)
      end)
    end

    test "includes all expected rules" do
      names = Keyword.keys(Rules.allowed_rules())
      assert :max_commits_per_pr in names
      assert :max_changeset_size_mb in names
      assert :max_file_count in names
      assert :max_age_minutes in names
      assert :file_patterns_to_include in names
      assert :file_patterns_to_skip in names
      assert :tool_categories_requiring_pr in names
    end
  end

  describe "validate/1" do
    test "returns :ok for valid rules" do
      assert Rules.validate(Rules.new()) == :ok
    end

    test "returns error for negative max_commits_per_pr" do
      assert {:error, errors} = Rules.validate(Rules.new(max_commits_per_pr: -1))
      assert {:max_commits_per_pr, _} = List.keyfind(errors, :max_commits_per_pr, 0)
    end

    test "returns error for zero max_commits_per_pr" do
      assert {:error, _} = Rules.validate(Rules.new(max_commits_per_pr: 0))
    end

    test "returns error for negative max_changeset_size_mb" do
      assert {:error, errors} = Rules.validate(Rules.new(max_changeset_size_mb: -5))
      assert {:max_changeset_size_mb, _} = List.keyfind(errors, :max_changeset_size_mb, 0)
    end

    test "returns error for negative max_file_count" do
      assert {:error, errors} = Rules.validate(Rules.new(max_file_count: -1))
      assert {:max_file_count, _} = List.keyfind(errors, :max_file_count, 0)
    end

    test "returns error for negative max_age_minutes" do
      assert {:error, errors} = Rules.validate(Rules.new(max_age_minutes: -10))
      assert {:max_age_minutes, _} = List.keyfind(errors, :max_age_minutes, 0)
    end

    test "returns multiple errors for multiple invalid values" do
      assert {:error, errors} = Rules.validate(Rules.new(max_commits_per_pr: -1, max_age_minutes: -1))
      assert length(errors) == 2
    end
  end
end