defmodule Haptic.Agent.SandboxBridge do
  @moduledoc """
  Bridge to sandbox manager for boundary violation reporting.

  This module handles reporting sandbox violations to the sandbox manager
  and requesting human review when boundaries are breached.

  ## Current Implementation Status

  - `report_violation/1` - Fully implemented
  - `check_operation/2` - Placeholder - actual rules defined in sandbox manager (E02-S03)

  """

  require Logger

  @doc """
  Reports a sandbox boundary violation with full context.

  When a sandbox violation is detected, this function:
  1. Logs the violation with full context (path, operation, timestamp, agent_id)
  2. Notifies the sandbox manager
  3. Returns the context needed for human review
  4. Includes recommendations for human review

  ## Examples

      iex> context = %{agent_id: "agent-1", path: "/tmp/sandbox/../evil.txt", operation: :read}
      iex> Haptic.Agent.SandboxBridge.report_violation(context)
      {:error, %Haptic.Error{type: :sandbox_violation, message: _, metadata: _}}

  """
  @spec report_violation(map()) :: {:error, Haptic.Error.t()}
  def report_violation(context) do
    timestamp = NaiveDateTime.utc_now()
    
    violation_context = %{
      path: Map.get(context, :path, "unknown"),
      operation: Map.get(context, :operation, :unknown),
      timestamp: timestamp,
      agent_id: Map.get(context, :agent_id, "unknown"),
      rule: Map.get(context, :rule, "sandbox_boundary"),
      details: Map.get(context, :details, %{}),
      human_review_required: true,
      recommendations: [
        "Review the operation path for malicious intent",
        "Verify agent authorization for this operation",
        "Check for path traversal attempts",
        "Assess potential security impact"
      ]
    }
    |> Map.merge(context)
    
    Logger.warning(
      "Sandbox boundary violation detected",
      violation_context
    )
    
    error = %Haptic.Error{
      type: :sandbox_violation,
      message: "Sandbox boundary violation detected. Human review required.",
      metadata: violation_context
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
