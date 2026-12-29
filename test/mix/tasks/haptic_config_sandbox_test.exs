defmodule Mix.Tasks.Haptic.Config.SandboxTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  describe "run/1 with no arguments" do
    test "lists rules when no args given" do
      output =
        capture_io(fn ->
          Mix.Tasks.Haptic.Config.Sandbox.run([])
        end)

      assert output =~ "Sandbox Rules:"
      assert output =~ "max_commits_per_pr"
    end
  end

  describe "run/1 with rule and value" do
    setup do
      cached = Application.get_env(:haptic, :sandbox_rules)
      on_exit(fn ->
        if cached, do: Application.put_env(:haptic, :sandbox_rules, cached), else: Application.delete_env(:haptic, :sandbox_rules)
      end)
    end

    test "sets integer rule" do
      output =
        capture_io(fn ->
          Mix.Tasks.Haptic.Config.Sandbox.run(["max_commits_per_pr", "10"])
        end)

      assert output =~ "Sandbox rule max_commits_per_pr set to 10"
    end

    test "sets list rule" do
      output =
        capture_io(fn ->
          Mix.Tasks.Haptic.Config.Sandbox.run(["file_patterns_to_include", "*.ex,*.exs"])
        end)

      assert output =~ "Sandbox rule file_patterns_to_include set to"
    end

    test "sets atom_list rule" do
      output =
        capture_io(fn ->
          Mix.Tasks.Haptic.Config.Sandbox.run(["tool_categories_requiring_pr", "write,delete"])
        end)

      assert output =~ "Sandbox rule tool_categories_requiring_pr set to"
    end

    test "returns error for invalid integer" do
      assert {:shutdown, 1} =
               catch_exit(
                 capture_io(fn ->
                   Mix.Tasks.Haptic.Config.Sandbox.run(["max_commits_per_pr", "not_a_number"])
                 end)
               )
    end

    test "returns error for unknown rule" do
      assert {:shutdown, 1} =
               catch_exit(
                 capture_io(fn ->
                   Mix.Tasks.Haptic.Config.Sandbox.run(["nonexistent_rule", "10"])
                 end)
               )
    end
  end

  describe "run/1 with invalid arguments" do
    test "reports error for too many args" do
      assert {:shutdown, 1} =
               catch_exit(
                 capture_io(fn ->
                   Mix.Tasks.Haptic.Config.Sandbox.run(["max_commits_per_pr", "10", "extra"])
                 end)
               )
    end
  end
end