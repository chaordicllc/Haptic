defmodule Mix.Tasks.Haptic.Config.ModeTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  setup do
    on_exit(fn ->
      Application.delete_env(:haptic, :default_mode)
    end)
  end

  describe "run/1 with valid mode" do
    test "sets :delegate mode successfully" do
      capture_io(fn ->
        Mix.Tasks.Haptic.Config.Mode.run(["delegate"])
      end)

      assert Application.get_env(:haptic, :default_mode) == :delegate
    end

    test "sets :babysit mode successfully" do
      capture_io(fn ->
        Mix.Tasks.Haptic.Config.Mode.run(["babysit"])
      end)

      assert Application.get_env(:haptic, :default_mode) == :babysit
    end

    test "sets :autonomous mode successfully" do
      capture_io(fn ->
        Mix.Tasks.Haptic.Config.Mode.run(["autonomous"])
      end)

      assert Application.get_env(:haptic, :default_mode) == :autonomous
    end
  end

  describe "run/1 with invalid mode" do
    test "exits with error for invalid mode atom" do
      assert {:shutdown, 1} = catch_exit(Mix.Tasks.Haptic.Config.Mode.run(["invalid_mode"]))
    end

    test "exits with error for string mode" do
      assert {:shutdown, 1} = catch_exit(Mix.Tasks.Haptic.Config.Mode.run(["notamode"]))
    end

    test "exits with error for numeric mode" do
      assert {:shutdown, 1} = catch_exit(Mix.Tasks.Haptic.Config.Mode.run(["123"]))
    end
  end

  describe "run/1 with missing argument" do
    test "exits with error for missing argument" do
      assert {:shutdown, 1} = catch_exit(Mix.Tasks.Haptic.Config.Mode.run([]))
    end
  end

  describe "run/1 with too many arguments" do
    test "exits with error for extra arguments" do
      assert {:shutdown, 1} = catch_exit(Mix.Tasks.Haptic.Config.Mode.run(["delegate", "extra_arg"]))
    end

    test "exits with error for three arguments" do
      assert {:shutdown, 1} = catch_exit(Mix.Tasks.Haptic.Config.Mode.run(["a", "b", "c"]))
    end
  end
end
