defmodule Mix.Tasks.Haptic.Inference.RunTest do
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  describe "run/1 with invalid arguments" do
    test "reports error for missing prompt" do
      assert {:shutdown, 1} =
               catch_exit(
                 capture_io(fn ->
                   Mix.Tasks.Haptic.Inference.Run.run([])
                 end)
               )
    end

    test "reports error for too many arguments" do
      assert {:shutdown, 1} =
               catch_exit(
                 capture_io(fn ->
                   Mix.Tasks.Haptic.Inference.Run.run(["prompt1", "prompt2"])
                 end)
               )
    end
  end

  end