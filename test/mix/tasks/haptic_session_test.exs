defmodule Mix.Tasks.Haptic.SessionTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  describe "run/1 with EOF" do
    test "handles IO.gets returning nil (Ctrl-D)" do
      output =
        capture_io([input: ""], fn ->
          Mix.Tasks.Haptic.Session.run([])
        end)

      assert output =~ "Haptic session started"
    end
  end

  describe "run/1 starts session" do
    test "starts with default model and mode" do
      output =
        capture_io([input: "/exit"], fn ->
          Mix.Tasks.Haptic.Session.run([])
        end)

      assert output =~ "Haptic session started"
      assert output =~ "delegate"
      assert output =~ "mistral:7b"
    end

    test "accepts model and mode options" do
      output =
        capture_io([input: "/exit"], fn ->
          Mix.Tasks.Haptic.Session.run(["--model", "qwen3:latest", "--mode", "babysit"])
        end)

      assert output =~ "babysit"
      assert output =~ "qwen3:latest"
    end

    test "accepts autonomous mode" do
      output =
        capture_io([input: "/exit"], fn ->
          Mix.Tasks.Haptic.Session.run(["--mode", "autonomous"])
        end)

      assert output =~ "autonomous"
    end

    test "accepts prompt option" do
      output =
        capture_io([input: "/exit"], fn ->
          Mix.Tasks.Haptic.Session.run(["--prompt", "You are helpful"])
        end)

      assert output =~ "Haptic session started"
    end

    test "falls back to delegate mode for unknown mode string" do
      output =
        capture_io([input: "/exit"], fn ->
          Mix.Tasks.Haptic.Session.run(["--mode", "unknown_mode"])
        end)

      assert output =~ "delegate"
    end

    test "accepts system_prompt via --prompt option" do
      output =
        capture_io([input: "/exit"], fn ->
          Mix.Tasks.Haptic.Session.run(["--prompt", "Custom system prompt"])
        end)

      assert output =~ "Haptic session started"
    end
  end
end