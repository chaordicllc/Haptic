defmodule Haptic.Config do
  @moduledoc """
  Configuration management for Haptic.
  """

  @doc """
  Gets a configuration value.

  ## Examples

      iex> Haptic.Config.get(:some_key)

  """
  @spec get(atom()) :: any()
  def get(key), do: Application.get_env(:haptic, key)
end
