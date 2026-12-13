defmodule Haptic.ErrorTest do
  use ExUnit.Case, async: true

  alias Haptic.Error

  describe "new/3" do
    test "creates error with all arguments" do
      error = Error.new(:validation, "Invalid mode", %{mode: :invalid})

      assert error.type == :validation
      assert error.message == "Invalid mode"
      assert error.metadata == %{mode: :invalid}
    end

    test "creates error with default empty metadata" do
      error = Error.new(:model_timeout, "Model timed out")

      assert error.type == :model_timeout
      assert error.message == "Model timed out"
      assert error.metadata == %{}
    end

    test "creates error with empty map metadata" do
      error = Error.new(:validation, "Invalid mode", %{})

      assert error.type == :validation
      assert error.message == "Invalid mode"
      assert error.metadata == %{}
    end

    test "handles various atom types as type" do
      assert %Error{type: :not_found} = Error.new(:not_found, "Not found")
      assert %Error{type: :unknown} = Error.new(:unknown, "Unknown error")
      assert %Error{type: :internal} = Error.new(:internal, "Internal error")
    end

    test "handles empty string message" do
      error = Error.new(:validation, "", %{field: "name"})

      assert error.type == :validation
      assert error.message == ""
    end

    test "handles nil in metadata values" do
      error = Error.new(:validation, "Invalid", %{value: nil})

      assert error.type == :validation
      assert error.metadata == %{value: nil}
    end

    test "preserves metadata with multiple entries" do
      metadata = %{
        user_id: "123",
        timestamp: ~N[2026-12-13 10:00:00],
        nested: %{key: "value"}
      }

      error = Error.new(:validation, "Invalid", metadata)

      assert error.metadata == metadata
    end
  end

  describe "wrap/2" do
    test "wraps atom reason" do
      error = Error.wrap(:not_found, %{context: "agent start"})

      assert error.type == :not_found
      assert error.message == "not_found"
      assert error.metadata == %{context: "agent start"}
    end

    test "wraps string reason" do
      error = Error.wrap("file not found", %{context: "agent start"})

      assert error.type == :unknown
      assert error.message == "file not found"
      assert error.metadata == %{context: "agent start"}
    end

    test "wraps atom with default metadata" do
      error = Error.wrap(:timeout)

      assert error.type == :timeout
      assert error.message == "timeout"
      assert error.metadata == %{}
    end

    test "wraps string with default metadata" do
      error = Error.wrap("connection failed")

      assert error.type == :unknown
      assert error.message == "connection failed"
      assert error.metadata == %{}
    end

    test "preserves additional metadata when wrapping atom" do
      metadata = %{user_id: "123", attempt: 3}

      error = Error.wrap(:rate_limit, metadata)

      assert error.type == :rate_limit
      assert error.metadata == metadata
    end

    test "adds context to metadata when wrapping string" do
      error = Error.wrap("database error", %{level: :critical})

      assert error.type == :unknown
      assert error.message == "database error"
      assert error.metadata == %{level: :critical}
    end

    test "handles nested metadata structures" do
      metadata = %{
        nested: %{
          deep: %{
            value: "test"
          }
        }
      }

      error = Error.wrap(:error, metadata)

      assert error.metadata == metadata
    end
  end

  describe "from_exception/2" do
    test "creates error from RuntimeError" do
      exception = %RuntimeError{message: "Something went wrong"}

      error = Error.from_exception(exception, %{context: "agent operation"})

      assert error.type == :runtime_error
      assert error.message == "Something went wrong"
      assert error.metadata[:context] == "agent operation"
      assert error.metadata[:exception] != nil
    end

    test "creates error with default metadata" do
      exception = %RuntimeError{message: "Error message"}

      error = Error.from_exception(exception)

      assert error.type == :runtime_error
      assert error.message == "Error message"
      assert error.metadata[:exception] != nil
    end

    test "includes exception format in metadata" do
      exception = %RuntimeError{message: "Test error"}

      error = Error.from_exception(exception, %{})

      assert error.metadata[:exception] != nil
      assert is_binary(error.metadata[:exception])
    end

    test "handles different exception types" do
      exception = %ArithmeticError{message: "bad argument in arithmetic expression"}
      error = Error.from_exception(exception, %{})

      assert error.type == :runtime_error
      assert error.message == "bad argument in arithmetic expression"
      assert error.metadata[:exception] != nil
    end

    test "preserves custom metadata while adding exception" do
      custom_metadata = %{user_id: "123", action: "process"}

      exception = %RuntimeError{message: "Processing failed"}
      error = Error.from_exception(exception, custom_metadata)

      assert error.metadata[:user_id] == "123"
      assert error.metadata[:action] == "process"
      assert error.metadata[:exception] != nil
    end

    test "handles exception with empty message" do
      exception = %RuntimeError{message: ""}

      error = Error.from_exception(exception, %{})

      assert error.message == ""
      assert error.metadata[:exception] != nil
    end
  end
end
