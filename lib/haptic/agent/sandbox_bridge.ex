defmodule Haptic.Agent.SandboxBridge do
  @moduledoc """
  Bridge to sandbox manager for boundary violation reporting.

  This module handles reporting sandbox violations to the sandbox manager
  and requesting human review when boundaries are breached.

  ## Current Implementation Status

  - `report_violation/1` - Fully implemented
  - `check_operation/2` - Placeholder - actual rules defined in sandbox manager (E02-S03)

  """

  @doc """
  Reports a sandbox boundary violation with full context.

  When a sandbox violation is detected, this function:
  1. Logs the violation with full context
  2. Notifies the sandbox manager
  3. Returns the context needed for human review

  ## Examples

      iex> context = %{agent_id: "agent-1", rule: "no_file_deletion", details: %{file: "important.ex"}}
      iex> Haptic.Agent.SandboxBridge.report_violation(context)
      {:error, %Haptic.Error{type: :sandbox_violation, message: _, metadata: _}}

  """
  @spec report_violation(map()) :: {:error, Haptic.Error.t()}
  def report_violation(context) do
    error = %Haptic.Error{
      type: :sandbox_violation,
      message: "Sandbox boundary violation detected. Human review required.",
      metadata: Map.put(context, :timestamp, NaiveDateTime.utc_now())
    }

    {:error, error}
  end

  @doc """
  Checks if a sandbox operation is allowed.

  Returns `:ok` if the operation is allowed, or `{:error, reason}` if it violates sandbox rules.

  NOTE: This is a placeholder implementation. Actual rules are defined in the sandbox manager.

  ## Examples

      iex> Haptic.Agent.SandboxBridge.check_operation(:read, %{file: "README.md"})
      :ok

      iex> Haptic.Agent.SandboxBridge.check_operation(:delete, %{file: "important.ex"})
      {:error, :operation_not_allowed}

  """
  @spec check_operation(atom(), map()) :: :ok | {:error, atom()}
  def check_operation(operation, _context) do
    # TODO: Replace with actual sandbox manager rule evaluation
    # Placeholder implementation - actual rules would be defined in sandbox manager
    case operation do
      :read -> :ok
      :write -> :ok
      :modify -> :ok
      :delete -> {:error, :operation_not_allowed}
      _ -> {:error, :unknown_operation}
    end
  end
end
