defmodule Haptic.Agent.APITest do
  use ExUnit.Case, async: true

  alias Haptic.Agent.State
  alias Haptic.Agent.API

  describe "state_to_json/1" do
    test "converts state to JSON with all fields" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {:ok, json} = API.state_to_json(state)

      assert json =~ "\"mode\":\"delegate\""
      assert json =~ "\"agent_status\":\"idle\""
      assert json =~ "\"goals\":[]"
      assert json =~ "\"decision_tree\":[]"
      assert json =~ "\"sandbox_path\":null"
      assert json =~ "\"visual_state\":false"
    end

    test "converts state with goals to JSON" do
      goals = [
        %{id: "goal-1", description: "Test goal", status: :active},
        %{id: "goal-2", description: "Another goal", status: :pending}
      ]

      state = %State{
        mode: :babysit,
        agent_status: :running,
        goals: goals,
        decision_tree: [],
        sandbox_path: "/tmp/sandbox",
        visual_state: true
      }

      {:ok, json} = API.state_to_json(state)

      assert json =~ "\"mode\":\"babysit\""
      assert json =~ "\"agent_status\":\"running\""
      assert json =~ "\"goals\":[{\"id\":\"goal-1\""
      assert json =~ "\"sandbox_path\":\"/tmp/sandbox\""
      assert json =~ "\"visual_state\":true"
    end

    test "converts state with decision tree to JSON" do
      decisions = [
        %{
          id: "dec-1",
          timestamp: ~N[2026-12-13 10:00:00],
          input: "user request",
          action: "tool_call",
          outcome: "success"
        }
      ]

      state = %State{
        mode: :autonomous,
        agent_status: :pending_approval,
        goals: [],
        decision_tree: decisions,
        sandbox_path: "/tmp/sandbox",
        visual_state: false
      }

      {:ok, json} = API.state_to_json(state)

      assert json =~ "\"mode\":\"autonomous\""
      assert json =~ "\"decision_tree\":[{\"id\":\"dec-1\""
      assert json =~ "\"input\":\"user request\""
      assert json =~ "\"outcome\":\"success\""
    end

    test "handles edge cases in JSON conversion" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: "",
        visual_state: false
      }

      {:ok, json} = API.state_to_json(state)

      assert json =~ "\"sandbox_path\":\"\""
      assert Jason.decode!(json) == Jason.decode!(Jason.encode!(State.to_map(state)))
    end
  end

  describe "state_to_html/1" do
    test "generates HTML with all state sections" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      html = API.state_to_html(state)

      assert String.contains?(html, "<h1>🤖 Haptic Agent State</h1>")
      assert String.contains?(html, "<span class=\"badge badge-mode\">DELEGATE</span>")
      assert String.contains?(html, "<span class=\"badge badge-status\">IDLE</span>")
      assert String.contains?(html, "📍 Sandbox Path")
      assert String.contains?(html, "N/A")
      assert String.contains?(html, "🎯 Goals")
      assert String.contains?(html, "No goals defined")
      assert String.contains?(html, "🌳 Decision Tree")
      assert String.contains?(html, "No decisions recorded")
    end

    test "shows sandbox path when set" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: "/tmp/agent-123",
        visual_state: true
      }

      html = API.state_to_html(state)

      assert String.contains?(html, "/tmp/agent-123")
    end

    test "shows goals when present" do
      goals = [
        %{id: "g1", description: "Implement feature", status: :active},
        %{id: "g2", description: "Test feature", status: :pending}
      ]

      state = %State{
        mode: :babysit,
        agent_status: :running,
        goals: goals,
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      html = API.state_to_html(state)

      assert String.contains?(html, "🎯 Goals (2)")
      assert String.contains?(html, "g1")
      assert String.contains?(html, "Implement feature")
      assert String.contains?(html, "g2")
      assert String.contains?(html, "Test feature")
    end

    test "shows decision tree when present" do
      decisions = [
        %{
          id: "d1",
          timestamp: ~N[2026-12-13 10:00:00],
          input: "user request",
          action: "tool_call",
          outcome: "success"
        }
      ]

      state = %State{
        mode: :autonomous,
        agent_status: :pending_approval,
        goals: [],
        decision_tree: decisions,
        sandbox_path: nil,
        visual_state: false
      }

      html = API.state_to_html(state)

      assert String.contains?(html, "🌳 Decision Tree (1)")
      assert String.contains?(html, "d1")
      assert String.contains?(html, "user request")
      assert String.contains?(html, "tool_call")
      assert String.contains?(html, "success")
    end

    test "includes raw JSON in HTML output" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      html = API.state_to_html(state)

      assert String.contains?(html, "📋 Raw State")
      assert String.contains?(html, "<pre>")
      assert String.contains?(html, ~s<"mode":"delegate">)
    end

    test "HTML includes proper styling" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      html = API.state_to_html(state)

      assert String.contains?(html, "<style>")
      assert String.contains?(html, ".container")
      assert String.contains?(html, ".badge")
      assert String.contains?(html, ".section")
    end
  end

  describe "format_for_response/2" do
    test "returns HTML for text/html accept header" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, content} = API.format_for_response(state, "text/html")

      assert content_type == "text/html; charset=utf-8"
      assert String.starts_with?(content, "<!DOCTYPE html>")
    end

    test "returns JSON for application/json accept header" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, content} = API.format_for_response(state, "application/json")

      assert content_type == "application/json"
      assert Jason.decode!(content)
      assert String.contains?(content, "\"mode\":\"delegate\"")
    end

    test "returns JSON as default when accept header is unknown" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, content} = API.format_for_response(state, "application/octet-stream")

      assert content_type == "application/json"
      assert Jason.decode!(content)
    end

    test "returns JSON when accept header contains json" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, content} = API.format_for_response(state, "application/*; q=0.9, application/json")

      assert content_type == "application/json"
      assert Jason.decode!(content)
    end

    test "returns HTML when accept header contains html with higher priority" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, content} = API.format_for_response(state, "text/html; q=1.0, application/json")

      assert content_type == "text/html; charset=utf-8"
      assert String.starts_with?(content, "<!DOCTYPE html>")
    end

    test "returns HTML when accept header is just text/html" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, content} = API.format_for_response(state, "text/html")

      assert content_type == "text/html; charset=utf-8"
      assert String.starts_with?(content, "<!DOCTYPE html>")
    end

    test "returns JSON when only html has quality 0" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, _} = API.format_for_response(state, "text/html; q=0, application/json; q=1")

      assert content_type == "application/json"
    end

    test "returns HTML when first listed and qualities equal" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, _} = API.format_for_response(state, "text/html; q=0.5, application/json; q=0.5")

      assert content_type == "text/html; charset=utf-8"
    end

    test "returns JSON when HTML is missing and JSON has q=0" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, _} = API.format_for_response(state, "application/json; q=0")

      assert content_type == "application/json"
    end

    test "returns JSON when accept header is nil" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, _} = API.format_for_response(state, nil)

      assert content_type == "application/json"
    end

    test "returns HTML with quality parsing edge cases" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, _} = API.format_for_response(state, "text/html; q=1, application/json; q=0.5")

      assert content_type == "text/html; charset=utf-8"
    end

    test "returns JSON with text/json accept header" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {content_type, _} = API.format_for_response(state, "text/json")

      assert content_type == "application/json"
    end

    test "prefers higher fractional quality over lower" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      {ct, _} = API.format_for_response(state, "text/html; q=0.3, application/json; q=0.8")
      assert ct == "application/json"

      {ct2, _} = API.format_for_response(state, "text/html; q=0.8, application/json; q=0.3")
      assert ct2 == "text/html; charset=utf-8"
    end

    test "handles whitespace around quality parameters" do
      state = %State{
        mode: :delegate,
        agent_status: :idle,
        goals: [],
        decision_tree: [],
        sandbox_path: nil,
        visual_state: false
      }

      # Space before q=
      {ct, _} = API.format_for_response(state, "text/html;  q=0.5, application/json; q=0.5")
      assert ct == "text/html; charset=utf-8"

      # Trailing space after value
      {ct2, _} = API.format_for_response(state, "text/html; q=0.5 , application/json; q=0.5")
      assert ct2 == "text/html; charset=utf-8"
    end
  end

  describe "integration with Agent Supervisor" do
    test "state includes visual_state field when supervisor is started" do
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, visual_state: true})

      state = Haptic.Agent.Supervisor.get_state(pid)

      assert state.visual_state == true
      assert state.mode == :delegate

      GenServer.stop(pid)
    end

    test "visual_state defaults to false when not specified" do
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate})

      state = Haptic.Agent.Supervisor.get_state(pid)

      assert state.visual_state == false

      GenServer.stop(pid)
    end

    test "state with visual_state=true can be converted to JSON" do
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, visual_state: true})

      state = Haptic.Agent.Supervisor.get_state(pid)
      {:ok, json} = API.state_to_json(state)

      assert json =~ "\"visual_state\":true"

      GenServer.stop(pid)
    end

    test "state with visual_state=true can be converted to HTML" do
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, visual_state: true})

      state = Haptic.Agent.Supervisor.get_state(pid)
      html = API.state_to_html(state)

      assert String.contains?(html, "DELEGATE")
      assert String.contains?(html, "<pre>")

      GenServer.stop(pid)
    end

    test "visual_state persists through mode updates" do
      {:ok, pid} = Haptic.Agent.Supervisor.start_link(%{mode: :delegate, visual_state: true})

      Haptic.Agent.Supervisor.update_mode(pid, :babysit)
      Haptic.Agent.Supervisor.update_mode(pid, :autonomous)

      state = Haptic.Agent.Supervisor.get_state(pid)

      assert state.visual_state == true
      assert state.mode == :autonomous

      GenServer.stop(pid)
    end
  end
end
