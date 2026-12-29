defmodule Haptic.CLI.Session do
  @moduledoc """
  Agent CLI session that drives inference via Ollama /api/chat with
  proper role-based messages (system, user, assistant).

  Supports both interactive and autonomous execution modes. The IO output
  and input functions are injected so any CLI wrapper (Mix task, Burrito
  binary) can use this.
  """

  require Logger

  @default_system_prompt ~s"""
You are an autonomous coding agent with tools for bash, file read/write, glob, and grep.

You MUST end every response with exactly one of:
- [done] summary — when you have completed the user's request
- [ask] question — when you need the user to clarify or provide input

Use your tools to discover information — do not ask the user for things you can look up yourself.
Do not add explanations or greetings outside those tags.

Examples:
- User asks "What files are here?" → You use bash ls → Result arrives → You present the list → [done] Listed directory contents
- User asks "Count lines in main.ex" → You use bash wc → Result arrives → You: "main.ex has 42 lines." → [done] Counted lines in main.ex
"""

  defstruct [:ollama_pid, :supervisor_pid, :model, :history, :system_prompt]

  def start(model, mode) do
    system_prompt = Haptic.Config.get(:system_prompt, @default_system_prompt)
    start(model, mode, system_prompt)
  end

  def start(model, mode, system_prompt) do
    {:ok, _} = Application.ensure_all_started(:haptic)

    {:ok, ollama_pid} = Haptic.Inference.Ollama.start_link(model: model, timeout: 300_000)

    auto_detect_context_limit(ollama_pid)

    {:ok, supervisor_pid} = Haptic.Agent.Supervisor.start_link(%{mode: mode})

    %__MODULE__{
      ollama_pid: ollama_pid,
      supervisor_pid: supervisor_pid,
      model: model,
      history: [],
      system_prompt: system_prompt
    }
  end

  def turn(session, input, output_fn \\ &IO.write/1, log_fn \\ &IO.puts/1, input_fn \\ fn _prompt -> IO.gets("") |> String.trim() end) do
    cmd = parse_command(input)

    case cmd do
      {:exit} -> {:exit, session}
      {:help} -> output_fn.(help_text()); {:continue, session}
      {:state} -> show_state(session, output_fn); {:continue, session}
      {:clear} -> {:continue, %{session | history: []}}
      {:mode, mode_str} -> handle_mode(session, mode_str, log_fn)
      {:unknown, _cmd} -> log_fn.("Unknown command: #{input}"); {:continue, session}
      {:prompt} -> handle_prompt(session, input, output_fn, log_fn, input_fn)
    end
  end

  def parse_command(input) do
    trimmed = String.trim(input)

    cond do
      trimmed in ["/exit", ""] -> {:exit}
      trimmed == "/help" -> {:help}
      trimmed == "/state" -> {:state}
      trimmed == "/clear" -> {:clear}
      String.starts_with?(trimmed, "/mode ") ->
        {:mode, String.replace_prefix(trimmed, "/mode ", "") |> String.trim()}
      String.starts_with?(trimmed, "/") -> {:unknown, trimmed}
      true -> {:prompt}
    end
  end

  defp handle_mode(session, mode_str, log_fn) do
    mode =
      case mode_str do
        "babysit" -> :babysit
        "delegate" -> :delegate
        "autonomous" -> :autonomous
        _ -> :invalid
      end

    if mode in [:babysit, :delegate, :autonomous] do
      Haptic.Agent.Supervisor.update_mode(session.supervisor_pid, mode)
      log_fn.("→ Mode switched to #{mode}")
      {:continue, session}
    else
      log_fn.("Invalid mode. Use: babysit, delegate, or autonomous")
      {:continue, session}
    end
  end

  defp handle_prompt(session, input, output_fn, log_fn, input_fn) do
    if Haptic.Agent.Supervisor.get_mode(session.supervisor_pid) == :autonomous do
      handle_autonomous_turn(session, input, output_fn, log_fn, input_fn)
    else
      messages = build_messages(input, session.history, nil)

      case Haptic.Agent.Supervisor.validate_prompt(session.supervisor_pid, input) do
        :ok ->
          {response, tool_calls} = stream_and_collect(messages, output_fn, session)

          assistant_msg = if tool_calls != [] do
            %{role: :assistant, content: response, tool_calls: tool_calls}
          else
            %{role: :assistant, content: response}
          end

          history = session.history ++ [
            %{role: :user, content: input},
            assistant_msg
          ]

          session = process_tool_requests(%{session | history: history}, response, output_fn, log_fn)
          {:continue, session}

        {:error, reason} ->
          log_fn.("Error: #{inspect(reason)}")
          {:continue, session}
      end
    end
  end

  defp handle_autonomous_turn(session, input, output_fn, log_fn, input_fn) do
    messages = build_messages(input, session.history, session.system_prompt)

    case Haptic.Agent.Supervisor.validate_prompt(session.supervisor_pid, input) do
      :ok ->
        {response, tool_calls} = stream_and_collect(messages, output_fn, session)

        assistant_msg = if tool_calls != [] do
          %{role: :assistant, content: response, tool_calls: tool_calls}
        else
          %{role: :assistant, content: response}
        end

        history = session.history ++ [
          %{role: :user, content: input},
          assistant_msg
        ]

        process_autonomous_response(%{session | history: history}, response, tool_calls, output_fn, log_fn, input_fn)

      {:error, reason} ->
        log_fn.("Error: #{inspect(reason)}")
        {:continue, session}
    end
  end

  @max_autonomous_iterations 50

  defp process_autonomous_response(session, response, tool_calls, output_fn, log_fn, input_fn, iteration \\ 0) do
    if iteration >= @max_autonomous_iterations do
      log_fn.("→ Max autonomous iterations (#{@max_autonomous_iterations}) reached, returning to prompt")
      {:continue, session}
    else
      do_process_autonomous_response(session, response, tool_calls, output_fn, log_fn, input_fn, iteration)
    end
  end

  defp do_process_autonomous_response(session, response, tool_calls, output_fn, log_fn, input_fn, iteration) do
    cond do
      tool_calls != [] ->
        parsed = Enum.map(tool_calls, &parse_native_tool_call/1)

        results_with_ids =
          Enum.zip(tool_calls, parsed)
          |> Enum.map(fn {_tc, {call_id, tool_tuple}} ->
            log_fn.("\n─── Tool: #{log_tool_name(tool_tuple)} ───")
            result = execute_tool(session, tool_tuple, log_fn)
            output_fn.("\n#{result}")
            {call_id, result}
          end)

        messages = build_tool_results_messages(results_with_ids, session)
        {next_response, next_tool_calls} = stream_and_collect(messages, output_fn, session)

        assistant_msg = if next_tool_calls != [] do
          %{role: :assistant, content: next_response, tool_calls: next_tool_calls}
        else
          %{role: :assistant, content: next_response}
        end

        history = session.history ++ [assistant_msg]
        process_autonomous_response(%{session | history: history}, next_response, next_tool_calls, output_fn, log_fn, input_fn, iteration + 1)

      String.contains?(response, "[done]") ->
        summary = parse_done(response)
        log_fn.("→ Task complete: #{summary}")
        {:continue, session}

      String.contains?(response, "[ask]") ->
        question = parse_ask_request(response)
        log_fn.("\n[Agent asks]: #{question}")
        output_fn.("Your response: ")
        user_response = input_fn.(question)
        log_fn.("")
        handle_autonomous_turn(session, user_response, output_fn, log_fn, input_fn)

      true ->
        case parse_tool_requests(response) do
          [] ->
            if String.trim(response) != "" do
              log_fn.("\n→ Task appears complete.")
            else
              log_fn.("\n→ No action found in response. Returning to prompt.")
            end
            {:continue, session}

          legacy_calls ->
            results =
              Enum.map(legacy_calls, fn tool_call ->
                log_fn.("\n─── Tool: #{log_tool_name(tool_call)} ───")
                result = execute_tool(session, tool_call, log_fn)
                output_fn.("\n#{result}")
                result
              end)

            results_with_ids = Enum.map(results, &{"call_#{System.unique_integer([:positive])}", &1})
            messages = build_tool_results_messages(results_with_ids, session)
            {next_response, next_tool_calls} = stream_and_collect(messages, output_fn, session)

            assistant_msg = if next_tool_calls != [] do
              %{role: :assistant, content: next_response, tool_calls: next_tool_calls}
            else
              %{role: :assistant, content: next_response}
            end

            history = session.history ++ [assistant_msg]
            process_autonomous_response(%{session | history: history}, next_response, next_tool_calls, output_fn, log_fn, input_fn, iteration + 1)
        end
    end
  end

  defp parse_native_tool_call(%{"id" => call_id, "function" => %{"name" => name, "arguments" => args}}) do
    args = if is_binary(args), do: Jason.decode!(args), else: args
    tool_tuple = tool_args_to_tuple(name, args)
    {call_id, tool_tuple}
  end

  defp parse_native_tool_call(%{"function" => %{"name" => name, "arguments" => args}}) do
    args = if is_binary(args), do: Jason.decode!(args), else: args
    tool_tuple = tool_args_to_tuple(name, args)
    {"call_#{System.unique_integer([:positive])}", tool_tuple}
  end

  defp tool_args_to_tuple("bash", %{"command" => cmd}), do: {:bash, cmd}
  defp tool_args_to_tuple("read", %{"path" => path}), do: {:read, path}
  defp tool_args_to_tuple("write", %{"path" => path, "content" => content}), do: {:write, path, content}
  defp tool_args_to_tuple("glob", %{"pattern" => pattern}), do: {:glob, pattern}
  defp tool_args_to_tuple("grep", %{"pattern" => pattern}), do: {:grep, pattern}
  defp tool_args_to_tuple(_name, _args), do: {:error, :unknown_tool}

  defp execute_tool(_session, {:ask, _question}, _log_fn) do
    "result: (handled by session)"
  end

  defp execute_tool(_session, {:done, _summary}, _log_fn) do
    "result: (handled by session)"
  end

  defp execute_tool(session, tool_call, _log_fn) do
    result =
      case tool_call do
        {:error, reason} -> "error: #{inspect(reason)}"
        _ ->
          case Haptic.Agent.Supervisor.execute_tool(session.supervisor_pid, tool_call) do
            {:ok, result} -> "result: #{result}"
            {:error, reason} -> "error: #{inspect(reason)}"
          end
      end

    result
  end

  defp process_tool_requests(session, response, output_fn, log_fn) do
    case parse_tool_requests(response) do
      [] ->
        session

      tool_calls ->
        log_fn.("→ Running #{length(tool_calls)} tool(s)...")

        results =
          Enum.map(tool_calls, fn tool_call ->
            log_fn.("  #{log_tool_call(tool_call)}")

            case Haptic.Agent.Supervisor.execute_tool(session.supervisor_pid, tool_call) do
              {:ok, result} -> "result: #{result}"
              {:error, reason} -> "error: #{inspect(reason)}"
            end
          end)

        results_with_ids = Enum.map(results, &{"call_#{System.unique_integer([:positive])}", &1})
        messages = build_tool_results_messages(results_with_ids, session)
        {next_response, next_tool_calls} = stream_and_collect(messages, output_fn, session)

        assistant_msg = if next_tool_calls != [] do
          %{role: :assistant, content: next_response, tool_calls: next_tool_calls}
        else
          %{role: :assistant, content: next_response}
        end

        history = session.history ++ [assistant_msg]
        process_tool_requests(%{session | history: history}, next_response, output_fn, log_fn)
    end
  end

  defp stream_and_collect(messages, output_fn, session) do
    if Haptic.Agent.Supervisor.get_mode(session.supervisor_pid) == :autonomous do
      chat_and_collect(messages, output_fn, session)
    else
      stream_collect(messages, output_fn, session)
    end
  end

  defp chat_and_collect(messages, output_fn, session) do
    case Haptic.Inference.Ollama.chat(messages, session.ollama_pid) do
      {:ok, %{"response" => text} = result} ->
        tool_calls = Map.get(result, "tool_calls", [])
        clean = strip_tags(text)
        if clean != "" do
          header = if tool_calls != [], do: "\n─── Thinking ───", else: "\n─── Answer ───"
          output_fn.("#{header}\n#{clean}")
        end
        {text, tool_calls}

      {:error, reason} ->
        error = "Error: #{inspect(reason)}"
        output_fn.(error)
        {error, []}
    end
  end

  defp stream_collect(messages, output_fn, session) do
    stream_id = "session-#{System.unique_integer([:positive])}"

    {:ok, _sp} = Haptic.Inference.Ollama.stream_chat(messages, stream_id: stream_id)
    :ok = Haptic.Inference.Streamer.subscribe(stream_id, self())
    {response, tool_calls} = do_stream_collect(stream_id, output_fn, "", [], session)
    Haptic.Inference.Streamer.stop(stream_id)

    {response, tool_calls}
  end

  defp do_stream_collect(stream_id, output_fn, text_acc, tools_acc, session) do
    timeout =
      cond do
        session != nil and Haptic.Agent.Supervisor.get_mode(session.supervisor_pid) == :autonomous ->
          Haptic.Config.get(:autonomous_stream_timeout, 300_000)
        true ->
          Haptic.Config.get(:stream_timeout, 120_000)
      end

    receive do
      {:stream_end, ^stream_id} -> {text_acc, tools_acc}
      {:stream_token, ^stream_id, token} ->
        output_fn.(token)
        do_stream_collect(stream_id, output_fn, text_acc <> token, tools_acc, session)
      %{tool_calls: tool_calls, stream_id: ^stream_id} ->
        do_stream_collect(stream_id, output_fn, text_acc, tools_acc ++ tool_calls, session)
      %{token: "", stream_id: ^stream_id} -> {text_acc, tools_acc}
      %{token: token, stream_id: ^stream_id} ->
        output_fn.(token)
        do_stream_collect(stream_id, output_fn, text_acc <> token, tools_acc, session)
      %{stream_error: reason, stream_id: ^stream_id} ->
        output_fn.("\n[Stream error: #{reason}]")
        {text_acc, tools_acc}
    after
      timeout ->
        output_fn.("\n[Stream timeout after #{timeout}ms]")
        {text_acc, tools_acc}
    end
  end

  def parse_tool_requests(response) do
    closed = ~r/\[bash\]\s*(.*?)\s*\[\/bash\]/s
    unclosed = ~r/\[bash\]\s*(.*?)(?:\z|(?=\n\[))/s
    old = ~r/\[tool:\s*(\w+)\]\s*(.*?)\s*\[\/tool\]/s

    old_matches = Regex.scan(old, response, capture: :all_but_first)
    closed_matches = Regex.scan(closed, response, capture: :all_but_first)

    unclosed_matches =
      if closed_matches == [] do
        Regex.scan(unclosed, response, capture: :all_but_first)
      else
        []
      end

    (closed_matches ++ unclosed_matches ++ old_matches)
    |> Enum.map(fn
      [command] -> {:bash, String.trim(command)}
      ["bash", command] -> {:bash, String.trim(command)}
      ["read", path] -> {:read, String.trim(path)}
      ["write", rest] ->
        case String.split(String.trim(rest), " ", parts: 2) do
          [path, content] -> {:write, String.trim(path), String.trim(content)}
          [path] -> {:write, String.trim(path), ""}
        end
      ["glob", pattern] -> {:glob, String.trim(pattern)}
      ["grep", pattern] -> {:grep, String.trim(pattern)}
      [_name, command] -> {:bash, String.trim(command)}
    end)
  end

  def parse_ask_request(response) do
    case Regex.run(~r/\[ask\]\s*(.*?)\s*\[\/ask\]/s, response, capture: :all_but_first) do
      [question] -> String.trim(question)
      nil ->
        case Regex.run(~r/\[ask:user\]\s*(.*?)\s*\[\/ask\]/s, response, capture: :all_but_first) do
          [question] -> String.trim(question)
          nil ->
            case Regex.run(~r/\[ask\]\s*(.+?)(?:\z|$)/s, response, capture: :all_but_first) do
              [question] -> String.trim(question)
              nil -> ""
            end
        end
    end
  end

  def parse_done(response) do
    case Regex.run(~r/\[done\]\s*(.*?)\s*\[\/done\]/s, response, capture: :all_but_first) do
      [summary] -> String.trim(summary)
      nil ->
        case Regex.run(~r/\[done\]\s*(.+?)(?:\z|$)/s, response, capture: :all_but_first) do
          [summary] -> String.trim(summary)
          nil -> ""
        end
    end
  end

  defp strip_tags(text) do
    text
    |> String.replace(~r/\[ask:user\].*?\[\/ask\]/s, "")
    |> String.replace(~r/\[(done|ask)\].*?\[\/\1\]/s, "")
    |> String.replace(~r/\[(done|ask|ask:user)\].*/s, "")
    |> String.trim()
  end

  defp log_tool_name({:read, _}), do: "read"
  defp log_tool_name({:write, _, _}), do: "write"
  defp log_tool_name({:bash, _}), do: "bash"
  defp log_tool_name({:glob, _}), do: "glob"
  defp log_tool_name({:grep, _}), do: "grep"
  defp log_tool_name({:ask, _}), do: "ask"
  defp log_tool_name({:done, _}), do: "done"
  defp log_tool_name({:error, reason}), do: "error: #{inspect(reason)}"

  defp log_tool_call({:read, path}), do: "read #{path}"
  defp log_tool_call({:write, path, _}), do: "write #{path}"
  defp log_tool_call({:bash, command}), do: "bash #{String.slice(command, 0, 80)}"
  defp log_tool_call({:glob, pattern}), do: "glob #{pattern}"
  defp log_tool_call({:grep, pattern}), do: "grep #{pattern}"
  defp log_tool_call({:ask, question}), do: "ask: #{question}"
  defp log_tool_call({:done, summary}), do: "done: #{summary}"

  def build_messages(input, history, system_prompt \\ nil) do
    trimmed = trim_history(history)

    history_messages = Enum.map(trimmed, fn %{role: role, content: content} = msg ->
      base = %{role: Atom.to_string(role), content: content}
      if msg[:tool_calls] do
        Map.put(base, "tool_calls", msg.tool_calls)
      else
        base
      end
    end)

    system = if system_prompt, do: [%{role: "system", content: system_prompt}], else: []

    system ++ history_messages ++ [%{role: "user", content: input}]
  end

  def build_tool_results_messages(results_with_ids, session) do
    trimmed = trim_history(session.history)

    history_messages = Enum.map(trimmed, fn %{role: role, content: content} = msg ->
      base = %{role: Atom.to_string(role), content: content}
      if msg[:tool_calls] do
        Map.put(base, "tool_calls", msg.tool_calls)
      else
        base
      end
    end)

    system = if session.system_prompt, do: [%{role: "system", content: session.system_prompt}], else: []

    tool_results = Enum.map(results_with_ids, fn {call_id, result} ->
      %{role: "tool", content: result, tool_call_id: call_id}
    end)

    system ++ history_messages ++ tool_results
  end

  defp help_text do
    ~s"""
    Commands:
      /mode <babysit|delegate|autonomous>  Switch execution mode
      /state                               Show agent state
      /clear                               Reset conversation history
      /help                                Show this help
      /exit                                Exit the session

    Type any text to send a prompt to the agent.
    """
  end

  defp show_state(session, output_fn) do
    state = Haptic.Agent.Supervisor.get_state(session.supervisor_pid)
    map = Haptic.Agent.State.to_map(state)

    decision_lines =
      if map.decision_tree == [] do
        []
      else
        ["Decision tree:"] ++ Enum.map(map.decision_tree, &"  - #{inspect(&1)}")
      end

    goal_lines =
      if map.goals == [] do
        []
      else
        ["Goals:"] ++ Enum.map(map.goals, &"  - #{inspect(&1)}")
      end

    output_fn.(
      "Mode: #{map.mode}\n" <>
      "Status: #{map.agent_status}\n" <>
      "Sandbox: #{map.sandbox_path || "none"}\n" <>
      "History: #{length(session.history)} turns" <>
      (if decision_lines == [], do: "", else: "\n" <> Enum.join(decision_lines, "\n")) <>
      (if goal_lines == [], do: "", else: "\n" <> Enum.join(goal_lines, "\n"))
    )
  end

  defp auto_detect_context_limit(ollama_pid) do
    if Haptic.Config.get(:context_limit) == nil do
      case Haptic.Inference.Ollama.get_model_info(ollama_pid) do
        {:ok, %{context_length: len}} when is_integer(len) and len > 0 ->
          chars = len * 4
          Logger.info("Auto-set context_limit to #{chars} (model reported num_ctx=#{len})")
          Application.put_env(:haptic, :context_limit, chars)

        _ ->
          :ok
      end
    end
  end

  defp trim_history(history) do
    limit = Haptic.Config.get(:context_limit, 31_999)
    total = history |> Enum.map(&String.length(&1.content)) |> Enum.sum()

    if total <= limit do
      history
    else
      Logger.info("Trimming conversation history (#{total} chars, limit #{limit})")
      trim_history(Enum.drop(history, 2))
    end
  end
end