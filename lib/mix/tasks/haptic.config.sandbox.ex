defmodule Mix.Tasks.Haptic.Config.Sandbox do
  use Mix.Task

  @shortdoc "Configures sandbox rules for Haptic"

  @moduledoc """
  Configures sandbox rules for Haptic.

  ## Usage

      mix haptic.config.sandbox                        # list current rules
      mix haptic.config.sandbox <rule> <value>         # set a rule

  ## Examples

      mix haptic.config.sandbox max_commits_per_pr 10
      mix haptic.config.sandbox max_file_count 100

  ## Valid rules

  See `Haptic.Sandbox.Rules.allowed_rules/0` for the full list.

  """

  @switches []
  @aliases []

  def run(args) do
    {_opts, parsed_args, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    case parsed_args do
      [rule_name, value] ->
        do_set_rule(rule_name, value)

      [] ->
        do_list_rules()

      _ ->
        Mix.shell().error("Error: Invalid arguments")
        Mix.shell().info("Usage: mix haptic.config.sandbox [<rule> <value>]")
        exit({:shutdown, 1})
    end
  end

  defp do_set_rule(rule_name, value) do
    rules_map = Map.new(Haptic.Sandbox.Rules.allowed_rules())

    case Map.fetch(rules_map, String.to_atom(rule_name)) do
      {:ok, {type, _description}} ->
        parsed = parse_value(value, type)

        case parsed do
          {:ok, parsed_value} ->
            current_rules = Haptic.Config.get(:sandbox_rules, [])
            merged = Keyword.put(current_rules, String.to_atom(rule_name), parsed_value)
            rules = Haptic.Sandbox.Rules.new(merged)

            case Haptic.Sandbox.Rules.validate(rules) do
              :ok ->
                # Persist the full rules struct so all defaults and previous values are preserved
                full_rules = rules |> Map.from_struct() |> Map.to_list()

                case Haptic.Config.put(:sandbox_rules, full_rules) do
                  :ok ->
                    Mix.shell().info(
                      "✓ Sandbox rule #{rule_name} set to #{inspect(parsed_value)}"
                    )

                  {:error, reason} ->
                    Mix.shell().error("Error: #{reason}")
                    exit({:shutdown, 1})
                end

              {:error, errors} ->
                Enum.each(errors, fn {field, msg} ->
                  Mix.shell().error("Error: #{field} #{msg}")
                end)

                exit({:shutdown, 1})
            end

          {:error, reason} ->
            Mix.shell().error("Error: #{reason}")
            exit({:shutdown, 1})
        end

      :error ->
        Mix.shell().error("Error: Unknown rule '#{rule_name}'")
        Mix.shell().info("Valid rules:")
        Enum.each(Haptic.Sandbox.Rules.allowed_rules(), fn {name, {_type, desc}} ->
          Mix.shell().info("  #{name} — #{desc}")
        end)

        exit({:shutdown, 1})
    end
  end

  defp do_list_rules do
    current = Haptic.Config.get(:sandbox_rules, [])
    current_map = Map.new(current)
    defaults = Haptic.Sandbox.Rules.new()

    Mix.shell().info("Sandbox Rules:")
    Mix.shell().info("")

    Enum.each(Haptic.Sandbox.Rules.allowed_rules(), fn {name, {type, desc}} ->
      current_val = Map.get(current_map, name)
      default_val = Map.get(defaults, name)
      display = if current_val != nil, do: inspect(current_val), else: "(default: #{inspect(default_val)})"
      Mix.shell().info("  #{name} (#{type})")
      Mix.shell().info("    #{desc}")
      Mix.shell().info("    Current: #{display}")
      Mix.shell().info("")
    end)
  end

  defp parse_value(value, :integer) do
    case Integer.parse(value) do
      {num, ""} -> {:ok, num}
      _ -> {:error, "Expected an integer value for this rule"}
    end
  end

  defp parse_value(value, :list) do
    items =
      value
      |> String.split(",", trim: true)
      |> Enum.map(&String.trim/1)

    {:ok, items}
  end

  defp parse_value(value, :atom_list) do
    items =
      value
      |> String.split(",", trim: true)
      |> Enum.map(&String.trim/1)
      |> Enum.map(&String.to_atom/1)

    {:ok, items}
  end
end