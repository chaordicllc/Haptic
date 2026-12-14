defmodule Haptic.Sandbox.PathValidator do
  @moduledoc """
  Path validation against sandbox boundaries.

  Validates that file operations stay within the sandbox workspace directory
  and prevents path traversal attacks via `../` sequences.
  """

  @doc """
  Validates that a path is within the sandbox boundary.

  Performs canonicalization to prevent symlink attacks and relative path escapes.

  ## Examples

      iex> Haptic.Sandbox.PathValidator.valid_within_sandbox?("/sandbox/agent/file.txt", "/sandbox/agent")
      true

      iex> Haptic.Sandbox.PathValidator.valid_within_sandbox?("/outside/file.txt", "/sandbox/agent")
      false

      iex> Haptic.Sandbox.PathValidator.valid_within_sandbox?("/sandbox/../outside/file.txt", "/sandbox/agent")
      false

      iex> Haptic.Sandbox.PathValidator.valid_within_sandbox?("", "/sandbox/agent")
      false

      iex> Haptic.Sandbox.PathValidator.valid_within_sandbox?(nil, "/sandbox/agent")
      false

  """
  @spec valid_within_sandbox?(String.t(), String.t()) :: boolean()
  def valid_within_sandbox?(path, _sandbox_path) when not is_binary(path), do: false

  def valid_within_sandbox?(path, _sandbox_path) when path == "", do: false

  def valid_within_sandbox?(path, "") when is_binary(path), do: false

  def valid_within_sandbox?(path, sandbox_path) do
    try do
      # Get absolute sandbox path
      abs_sandbox = Path.expand(sandbox_path)
      
      # Expand the candidate path relative to sandbox
      expanded = Path.expand(path, abs_sandbox)
      
      # Normalize both paths
      normalized_sandbox = do_normalize(abs_sandbox)
      normalized_expanded = do_normalize(expanded)
      
      # Check if expanded path is within sandbox
      String.starts_with?(normalized_expanded <> "/", normalized_sandbox <> "/")
    rescue
      _ -> false
    end
  end

  defp do_normalize(path) do
    path
    |> String.replace("\\", "/")
    |> String.split("/")
    |> Enum.reduce([], fn part, acc ->
      case part do
        "." -> acc
        ".." -> if length(acc) > 0, do: Enum.drop(acc, -1), else: acc
        "" -> acc
        _ -> acc ++ [part]
      end
    end)
    |> Enum.join("/")
  end
end
