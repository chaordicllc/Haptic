defmodule Haptic.Agent.API do
  @moduledoc """
  Agent state HTTP API endpoint.

  Provides read-only access to agent state for debugging purposes.
  Returns both human-readable HTML and machine-readable JSON formats.

  ## Endpoint

    - `GET /agent/state` - Returns agent state in requested format

  ## Formats

    - HTML (human-readable): Shows formatted state with expandable sections
    - JSON (machine-readable): Returns structured state data

  ## Example Usage

      # Get JSON state
      curl http://localhost:4000/agent/state -H "Accept: application/json"

      # Get HTML state
      curl http://localhost:4000/agent/state

  """

  @doc """
  Returns agent state as JSON.

  ## Examples

      iex> state = %Haptic.Agent.State{mode: :delegate, agent_status: :idle, goals: [], decision_tree: [], sandbox_path: nil}
      iex> Haptic.Agent.API.state_to_json(state)
      {:ok, ~s<{"mode":"delegate","agent_status":"idle","goals":[],"decision_tree":[],"sandbox_path":null}>}

  """
  @spec state_to_json(Haptic.Agent.State.t()) :: {:ok, String.t()}
  def state_to_json(state) do
    state_map = Haptic.Agent.State.to_map(state)
    json = Jason.encode!(state_map)
    {:ok, json}
  end

  @doc """
  Returns agent state as HTML.

  ## Examples

      iex> state = %Haptic.Agent.State{mode: :delegate, agent_status: :idle, goals: [], decision_tree: [], sandbox_path: nil}
      iex> html = Haptic.Agent.API.state_to_html(state)
      iex> String.contains?(html, "<h1>Agent State</h1>")
      true

  """
  @spec state_to_html(Haptic.Agent.State.t()) :: String.t()
  def state_to_html(state) do
    mode = state.mode |> Atom.to_string() |> String.upcase()
    status = state.agent_status |> Atom.to_string() |> String.upcase()
    goals_count = length(state.goals)
    decisions_count = length(state.decision_tree)
    sandbox_path = state.sandbox_path || "N/A"

    goals_html =
      state.goals
      |> Enum.map(fn goal ->
        goal_id = goal[:id] || "N/A"
        goal_desc = goal[:description] || "N/A"
        goal_status = goal[:status] |> Atom.to_string() |> String.upcase()
        """
        <li>
          <strong>#{goal_id}</strong>: #{goal_desc} (Status: #{goal_status})
        </li>
        """
      end)
      |> Enum.join()

    decisions_html =
      state.decision_tree
      |> Enum.map(fn node ->
        node_id = node[:id] || "N/A"
        timestamp = (node[:timestamp] || "N/A") |> to_string()
        input = node[:input] || "N/A"
        action = node[:action] || "N/A"
        outcome = node[:outcome] || "N/A"
        """
        <li>
          <strong>#{node_id}</strong><br/>
          <small>#{timestamp}</small><br/>
          Input: #{input}<br/>
          Action: #{action}<br/>
          Outcome: #{outcome}
        </li>
        """
      end)
      |> Enum.join()

    """
    <!DOCTYPE html>
    <html>
    <head>
      <title>Haptic Agent State</title>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; margin: 20px; background: #f5f5f5; }
        .container { max-width: 900px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
        h1 { color: #333; border-bottom: 2px solid #007aff; padding-bottom: 10px; }
        .section { margin: 20px 0; }
        .section h2 { color: #555; font-size: 1.1em; margin-bottom: 8px; }
        .value { background: #f8f8f8; padding: 10px; border-radius: 4px; font-family: monospace; word-break: break-all; }
        .badge { display: inline-block; padding: 3px 8px; border-radius: 3px; font-size: 0.85em; font-weight: bold; }
        .badge-mode { background: #007aff; color: white; }
        .badge-status { background: #34c759; color: white; }
        ul { list-style: none; padding-left: 0; }
        li { padding: 10px; margin: 5px 0; background: #f8f8f8; border-radius: 4px; }
        small { color: #888; }
        .info-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 15px; }
        .info-item { padding: 10px; background: #f8f8f8; border-radius: 4px; }
        .info-item strong { display: block; color: #555; font-size: 0.85em; }
      </style>
    </head>
    <body>
      <div class="container">
        <h1>🤖 Haptic Agent State</h1>

        <div class="info-grid">
          <div class="info-item">
            <strong>Mode</strong>
            <span class="badge badge-mode">#{mode}</span>
          </div>
          <div class="info-item">
            <strong>Status</strong>
            <span class="badge badge-status">#{status}</span>
          </div>
          <div class="info-item">
            <strong>Goals</strong>
            <span class="value">#{goals_count}</span>
          </div>
          <div class="info-item">
            <strong>Decisions</strong>
            <span class="value">#{decisions_count}</span>
          </div>
        </div>

        <div class="section">
          <h2>📍 Sandbox Path</h2>
          <div class="value">#{sandbox_path}</div>
        </div>

        <div class="section">
          <h2>🎯 Goals (#{goals_count})</h2>
          <ul>#{goals_html}</ul>
          <em>No goals defined</em>#{if goals_html == "", do: "", else: ""}
        </div>

        <div class="section">
          <h2>🌳 Decision Tree (#{decisions_count})</h2>
          <ul>#{decisions_html}</ul>
          <em>No decisions recorded</em>#{if decisions_html == "", do: "", else: ""}
        </div>

        <div class="section">
          <h2>📋 Raw State (JSON)</h2>
          <div class="value" style="max-height: 300px; overflow: auto;">
            <pre>#{Jason.encode!(Haptic.Agent.State.to_map(state))}</pre>
          </div>
        </div>
      </div>
    </body>
    </html>
    """
  end

  @doc """
  Formats state for HTTP response.

  Determines format based on Accept header and returns appropriate response.

  ## Examples

      iex> state = %Haptic.Agent.State{mode: :delegate, agent_status: :idle, goals: [], decision_tree: [], sandbox_path: nil}
      iex> Haptic.Agent.API.format_for_response(state, "application/json")
      {"application/json", ~s<{"mode":"delegate","agent_status":"idle","goals":[],"decision_tree":[],"sandbox_path":null}>}

  """
  @spec format_for_response(Haptic.Agent.State.t(), String.t()) :: {String.t(), String.t()}
  def format_for_response(state, accept_header \\ "text/html") do
    preferred = 
      case parse_accept(accept_header) do
        :json -> :json
        :html -> :html
        :default -> :json
      end

    case preferred do
      :json ->
        {"application/json", state_to_json(state) |> elem(1)}
      :html ->
        {"text/html; charset=utf-8", state_to_html(state)}
    end
  end

  defp parse_accept(accept_header) when is_binary(accept_header) do
    parts =
      accept_header
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.map(fn part ->
        parts_list = String.split(part, ";")
        media_type = List.first(parts_list)
        quality = 
          parts_list
          |> Enum.find(fn p -> String.starts_with?(String.trim(p), "q=") end)
          |> case do
            nil -> 1.0
            q ->
              trimmed = String.trim(q)
              case trimmed do
                "q=0" -> 0.0
                "q=1" -> 1.0
                "q=" <> rest ->
                  case Float.parse(rest) do
                    {value, _} when is_float(value) -> value
                    _ -> 0.0
                  end
                _ -> 0.0
              end
          end
        {media_type, quality}
      end)

    html_idx = 
      Enum.find_index(parts, fn {media_type, _} ->
        String.match?(media_type, ~r/^text\/html$/)
      end)

    json_idx = 
      Enum.find_index(parts, fn {media_type, _} ->
        String.match?(media_type, ~r/^application\/json$|^text\/json$/)
      end)

    html_quality = 
      if html_idx != nil, 
        do: Enum.at(parts, html_idx) |> elem(1), 
        else: 0.0

    json_quality = 
      if json_idx != nil, 
        do: Enum.at(parts, json_idx) |> elem(1), 
        else: 0.0

    cond do
      html_quality > json_quality ->
        :html
      json_quality > html_quality ->
        :json
      html_quality > 0 and json_quality > 0 ->
        if html_idx < json_idx, do: :html, else: :json
      html_quality > 0 ->
        :html
      json_quality > 0 ->
        :json
      true ->
        :default
    end
  end

  defp parse_accept(_), do: :default
end
