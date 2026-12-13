defmodule Haptic.Agent.ModesTest do
  use ExUnit.Case

  describe "validate/1" do
    test "validates :babysit mode" do
      assert Haptic.Agent.Modes.validate(:babysit) == {:ok, :babysit}
    end

    test "validates :delegate mode" do
      assert Haptic.Agent.Modes.validate(:delegate) == {:ok, :delegate}
    end

    test "validates :autonomous mode" do
      assert Haptic.Agent.Modes.validate(:autonomous) == {:ok, :autonomous}
    end

    test "rejects invalid mode :invalid" do
      assert Haptic.Agent.Modes.validate(:invalid) == {:error, :invalid_mode}
    end

    test "rejects nil mode" do
      assert Haptic.Agent.Modes.validate(nil) == {:error, :invalid_mode}
    end

    test "rejects integer mode 123" do
      assert Haptic.Agent.Modes.validate(123) == {:error, :invalid_mode}
    end

    test "rejects string mode" do
      assert Haptic.Agent.Modes.validate("") == {:error, :invalid_mode}
    end

    test "rejects unknown mode :unknown" do
      assert Haptic.Agent.Modes.validate(:unknown) == {:error, :invalid_mode}
    end
  end

  describe "list/0" do
    test "returns list of valid modes" do
      assert Haptic.Agent.Modes.list() == [:babysit, :delegate, :autonomous]
    end
  end

  describe "valid?/1" do
    test "returns true for :babysit" do
      assert Haptic.Agent.Modes.valid?(:babysit) == true
    end

    test "returns true for :delegate" do
      assert Haptic.Agent.Modes.valid?(:delegate) == true
    end

    test "returns true for :autonomous" do
      assert Haptic.Agent.Modes.valid?(:autonomous) == true
    end

    test "returns false for :invalid" do
      assert Haptic.Agent.Modes.valid?(:invalid) == false
    end

    test "returns false for nil" do
      assert Haptic.Agent.Modes.valid?(nil) == false
    end

    test "returns false for integer 123" do
      assert Haptic.Agent.Modes.valid?(123) == false
    end

    test "returns false for string" do
      assert Haptic.Agent.Modes.valid?("") == false
    end

    test "returns false for :unknown" do
      assert Haptic.Agent.Modes.valid?(:unknown) == false
    end
  end
end
