defmodule Haptic.ConfigTest do
  use ExUnit.Case

  test "get/1 returns nil for non-existent key" do
    assert Haptic.Config.get(:non_existent_key) |> is_nil()
  end
end
