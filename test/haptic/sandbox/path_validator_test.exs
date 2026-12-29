defmodule Haptic.Sandbox.PathValidatorTest do
  use ExUnit.Case, async: true

  alias Haptic.Sandbox.PathValidator

  describe "valid_within_sandbox?/2" do
    test "valid path within sandbox boundary" do
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/file.txt", "/sandbox/agent") == true
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/subdir/file.txt", "/sandbox/agent") == true
      assert PathValidator.valid_within_sandbox?("/sandbox/agent", "/sandbox/agent") == true
    end

    test "path outside sandbox boundary" do
      assert PathValidator.valid_within_sandbox?("/outside/file.txt", "/sandbox/agent") == false
      assert PathValidator.valid_within_sandbox?("/sandbox/../outside/file.txt", "/sandbox/agent") == false
      assert PathValidator.valid_within_sandbox?("/etc/passwd", "/sandbox/agent") == false
    end

    test "path with .. that escapes sandbox" do
      assert PathValidator.valid_within_sandbox?("/sandbox/../../../etc/passwd", "/sandbox/agent") == false
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/../outside/file.txt", "/sandbox/agent") == false
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/../../secret.txt", "/sandbox/agent") == false
    end

    test "path normalization edge cases" do
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/./file.txt", "/sandbox/agent") == true
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/subdir/../file.txt", "/sandbox/agent") == true
      assert PathValidator.valid_within_sandbox?("/sandbox/./agent/file.txt", "/sandbox/agent") == true
      assert PathValidator.valid_within_sandbox?("/sandbox/agent", "/sandbox/agent/") == true
    end

    test "invalid paths (nil, empty, etc)" do
      assert PathValidator.valid_within_sandbox?(nil, "/sandbox/agent") == false
      assert PathValidator.valid_within_sandbox?("", "/sandbox/agent") == false
      assert PathValidator.valid_within_sandbox?("relative/path", "") == false
    end

    test "sandbox path edge cases" do
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/file.txt", "/sandbox/agent/") == true
      assert PathValidator.valid_within_sandbox?("/sandbox/file.txt", "/sandbox/agent") == false
      assert PathValidator.valid_within_sandbox?("/sandbox/agent2/file.txt", "/sandbox/agent") == false
    end

    test "absolute vs relative path handling" do
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/file.txt", "/sandbox/agent") == true
    end

    test "rescue on invalid input that raises during expansion" do
      assert PathValidator.valid_within_sandbox?("", "") == false
    end

    test "path with .. segment exercises parent-directory normalization" do
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/subdir/../../outside.txt", "/sandbox/agent") == false
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/../../sandbox/agent/file.txt", "/sandbox/agent") == true
      assert PathValidator.valid_within_sandbox?("/sandbox/../sandbox/agent/file.txt", "/sandbox/agent") == true
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/../other/file.txt", "/sandbox/agent") == false
    end

    test "rescue clause in valid_within_sandbox? on Path.expand failure" do
      assert PathValidator.valid_within_sandbox?(:not_a_string, "/sandbox/agent") == false
    end

    test "handle backslash in path" do
      assert PathValidator.valid_within_sandbox?("/sandbox/agent\\file.txt", "/sandbox/agent") == true
      assert PathValidator.valid_within_sandbox?("/sandbox\\..\\outside", "/sandbox/agent") == false
    end

    test "handle triple-dot or other non-normalizing parts" do
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/.../file.txt", "/sandbox/agent") == true
      assert PathValidator.valid_within_sandbox?("/sandbox/agent/file...txt", "/sandbox/agent") == true
    end
  end
end
