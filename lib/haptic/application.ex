defmodule Haptic.Application do
  @moduledoc """
  Haptic application entry point.
  """

  use Application

  @impl true
  def start(_type, _args) do
    opts = [strategy: :one_for_one, name: Haptic.Supervisor]
    Supervisor.start_link([], opts)
  end
end
