defmodule Haptic.Application do
  @moduledoc """
  Haptic application entry point.

  ## Current Implementation Status

  This is the OTP application callback module. It starts the top-level supervisor
  with an empty child list. Actual child processes are started by:

    - Agent Supervisor (E01-S01) - Started manually via `Haptic.Agent.Supervisor.start_link/1`
    - Memory Subsystem (E04-S01) - Future implementation
    - Tool Registry (E05-S01) - Future implementation

  ## Supervisor Strategy

  Uses `:one_for_one` restart strategy - if a child process dies, only that
  process is restarted.

  """

  use Application

  @impl true
  def start(_type, _args) do
    # Start the stream registry first (needed by Inference Streamer)
    {:ok, _} = Haptic.Inference.StreamRegistry.start_link([])
    
    # Child processes are started manually via their respective modules
    # (Agent Supervisor in E01-S01, Memory in E04-S01, Tools in E05-S01)
    opts = [strategy: :one_for_one, name: Haptic.Supervisor]
    Supervisor.start_link([], opts)
  end
end
