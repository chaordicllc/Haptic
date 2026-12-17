defmodule Haptic.Sandbox.RemoteAuth do
  @moduledoc """
  Remote authentication for git operations.

  Provides SSH key discovery and remote URL parsing for authenticating
  with remote git repositories (GitHub, GitLab) during sandbox creation.

  ## Supported Authentication Methods

    - **SSH keys** - Auto-discovers `~/.ssh/id_ed25519` and `~/.ssh/id_rsa`
    - **Personal Access Tokens (PAT)** - Configured via `:haptic` application env

  """

  @ssh_key_paths [
    "~/.ssh/id_ed25519",
    "~/.ssh/id_rsa"
  ]

  @doc """
  Checks if a path or URL refers to a remote repository.

  Returns `true` if the path looks like a remote URL (starts with `http://`,
  `https://`, `git@`, or `ssh://`).

  ## Examples

      iex> Haptic.Sandbox.RemoteAuth.remote_url?("https://github.com/user/repo.git")
      true

      iex> Haptic.Sandbox.RemoteAuth.remote_url?("/local/path/to/repo")
      false

  """
  @spec remote_url?(String.t()) :: boolean()
  def remote_url?(path) when is_binary(path) do
    String.starts_with?(path, ["http://", "https://", "git@", "ssh://"])
  end

  @doc """
  Returns the hostname from a remote URL.

  ## Examples

      iex> Haptic.Sandbox.RemoteAuth.host_from_url("https://github.com/user/repo.git")
      "github.com"

      iex> Haptic.Sandbox.RemoteAuth.host_from_url("git@github.com:user/repo.git")
      "github.com"

  """
  @spec host_from_url(String.t()) :: String.t() | nil
  def host_from_url(url) when is_binary(url) do
    cond do
      String.starts_with?(url, ["http://", "https://"]) ->
        %URI{host: host} = URI.parse(url)
        host

      String.starts_with?(url, "git@") ->
        case String.split(url, "@") do
          [_, rest] ->
            case String.split(rest, ":") do
              [host | _] -> host
              _ -> nil
            end

          _ ->
            nil
        end

      String.starts_with?(url, "ssh://") ->
        %URI{host: host} = URI.parse(url)
        host

      true ->
        nil
    end
  end

  @doc """
  Discovers available SSH keys on the system.

  Checks `~/.ssh/id_ed25519` and `~/.ssh/id_rsa` for existence.

  ## Examples

      iex> Haptic.Sandbox.RemoteAuth.discover_ssh_keys()
      [{"id_ed25519", "/Users/user/.ssh/id_ed25519"}, {"id_rsa", "/Users/user/.ssh/id_rsa"}]

  """
  @spec discover_ssh_keys() :: [{String.t(), String.t()}]
  def discover_ssh_keys do
    @ssh_key_paths
    |> Enum.map(&Path.expand/1)
    |> Enum.filter(&File.exists?/1)
    |> Enum.map(fn path ->
      {Path.basename(path), path}
    end)
  end

  @doc """
  Returns the GIT_SSH_COMMAND for a given host.

  If an SSH key is configured for the host via `:haptic` application env
  (`:ssh_keys` map), uses that key. Otherwise uses the first discovered key.

  ## Examples

      iex> Haptic.Sandbox.RemoteAuth.git_ssh_command("github.com")
      "ssh -i /Users/user/.ssh/id_ed25519 -o StrictHostKeyChecking=accept-new"

  """
  @spec git_ssh_command(String.t()) :: String.t() | nil
  def git_ssh_command(host) when is_binary(host) do
    configured_keys = Application.get_env(:haptic, :ssh_keys, %{})
    discovered = discover_ssh_keys()

    key_path =
      case configured_keys[host] do
        nil ->
          case discovered do
            [{_name, path} | _] -> path
            [] -> nil
          end

        path ->
          exp = Path.expand(path)
          if File.exists?(exp), do: exp, else: nil
      end

    case key_path do
      nil -> nil
      path -> "ssh -i #{path} -o StrictHostKeyChecking=accept-new"
    end
  end

  @doc """
  Adds authentication to an HTTPS URL using a PAT.

  Reads the PAT from `:haptic` application env under `:pat_tokens` map,
  keyed by hostname.

  ## Examples

      iex> Haptic.Sandbox.RemoteAuth.authenticated_url("https://github.com/user/repo.git")
      "https://token@github.com/user/repo.git"

  """
  @spec authenticated_url(String.t()) :: String.t()
  def authenticated_url(url) when is_binary(url) do
    host = host_from_url(url)

    case host do
      nil ->
        url

      host when is_binary(host) ->
        tokens = Application.get_env(:haptic, :pat_tokens, %{})

        case tokens[host] do
          nil -> url
          pat -> add_pat_to_url(url, pat)
        end
    end
  end

  defp add_pat_to_url(url, pat) do
    uri = URI.parse(url)

    case uri do
      %URI{scheme: s, host: h, path: p} when is_binary(s) and is_binary(h) ->
        auth = "#{pat}@#{h}"
        "#{s}://#{auth}#{p}"

      _ ->
        url
    end
  end
end