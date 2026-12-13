defmodule Haptic.Error do
  @moduledoc """
  Error struct for Haptic agent framework.

  Provides structured error responses with fields for type, message, and metadata.

  ## Fields

    - `type` - Atom identifying the error category (:model_timeout, :validation, :sandbox_violation, etc.)
    - `message` - Human-readable error description
    - `metadata` - Map with additional context for debugging

  ## Examples

      iex> error = Haptic.Error.new(:validation, "Invalid mode", %{mode: :invalid})
      iex> error.type
      :validation

      iex> error = Haptic.Error.wrap(%{reason: :not_found}, %{context: "agent start"})
      iex> error.metadata.context
      "agent start"

  """

  @type t :: %__MODULE__{
          type: atom(),
          message: String.t(),
          metadata: map()
        }

  defstruct [:type, :message, :metadata]

  @doc """
  Creates a new error struct.

  ## Examples

      iex> Haptic.Error.new(:validation, "Invalid mode", %{mode: :invalid})
      %Haptic.Error{type: :validation, message: "Invalid mode", metadata: %{mode: :invalid}}

  """
  @spec new(atom(), String.t(), map()) :: t()
  def new(type, message, metadata \\ %{}) do
    %__MODULE__{
      type: type,
      message: message,
      metadata: metadata
    }
  end

  @doc """
  Wraps a reason with additional context metadata.

  ## Examples

      iex> Haptic.Error.wrap(:not_found, %{context: "agent start"})
      %Haptic.Error{type: :not_found, message: "not found", metadata: %{context: "agent start"}}

  """
  @spec wrap(atom() | String.t(), map()) :: t()
  def wrap(reason, metadata \\ %{}) do
    message =
      case reason do
        atom when is_atom(atom) -> Atom.to_string(atom)
        string when is_binary(string) -> string
      end

    %__MODULE__{
      type: if(is_atom(reason), do: reason, else: :unknown),
      message: message,
      metadata: metadata
    }
  end

  @doc """
  Creates an error from an exception.

  ## Examples

      iex> try do
      ...>   raise "Something went wrong"
      ...> rescue
      ...>   e -> Haptic.Error.from_exception(e, %{context: "agent operation"})
      ...> end
      %Haptic.Error{type: :runtime_error, message: "Something went wrong", metadata: %{context: "agent operation"}}

  """
  @spec from_exception(Exception.t(), map()) :: t()
  def from_exception(exception, metadata \\ %{}) do
    %__MODULE__{
      type: :runtime_error,
      message: exception.message,
      metadata: Map.put(metadata, :exception, Exception.format(:error, exception))
    }
  end
end
