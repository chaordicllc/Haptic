defmodule Haptic.Agent.Modes do
  @moduledoc """
  Execution mode types and validation for Haptic Agent Supervisor.

  Defines the three execution modes:
  - `:babysit` - Full human approval for all tool usage and file updates
  - `:delegate` - PR-style review of changeset (primary v1 mode)
  - `:autonomous` - Only human review on sandbox boundary violations
  """

  @type mode :: :babysit | :delegate | :autonomous

  @modes [:babysit, :delegate, :autonomous]

  @doc """
  Validates an execution mode.

  Returns `{:ok, mode}` if valid, or `{:error, reason}` if invalid.

  ## Examples

      iex> Haptic.Agent.Modes.validate(:delegate)
      {:ok, :delegate}

      iex> Haptic.Agent.Modes.validate(:invalid)
      {:error, :invalid_mode}

  """
  @spec validate(mode() | any()) :: {:ok, mode()} | {:error, :invalid_mode}
  def validate(mode) when mode in @modes, do: {:ok, mode}
  def validate(_mode), do: {:error, :invalid_mode}

  @doc """
  Returns the list of valid execution modes.

  ## Examples

      iex> Haptic.Agent.Modes.list()
      [:babysit, :delegate, :autonomous]

  """
  @spec list() :: [mode()]
  def list, do: @modes

  @doc """
  Checks if a mode is valid.

  ## Examples

      iex> Haptic.Agent.Modes.valid?(:delegate)
      true

      iex> Haptic.Agent.Modes.valid?(:invalid)
      false

  """
  @spec valid?(any()) :: boolean()
  def valid?(mode), do: mode in @modes
end
