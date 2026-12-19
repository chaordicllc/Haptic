defmodule Haptic.Inference.Scorer do
  @moduledoc """
  Confidence scoring and response routing for inference results.

  Calculates confidence scores based on response quality indicators and
  categorizes responses for routing: High, Medium, or Low.

  Thresholds are read from `Application.get_env(:haptic, :inference, [])`:
  - `high_threshold` (default 0.60)
  - `medium_threshold` (default 0.35)
  """

  @default_high 0.6
  @default_medium 0.35

  @doc """
  Scores a response and returns the result with confidence metadata.

  Returns `%{confidence: float, category: :high | :medium | :low, details: map}`.

  ## Examples

      iex> Haptic.Inference.Scorer.score("A well-formed response with sufficient detail", %{})
      %{confidence: 0.9, category: :high, details: %{}}

  """
  def score(response, metadata \\ %{}) do
    confidence = calculate_confidence(response, metadata)
    category = categorize(confidence)
    %{confidence: confidence, category: category, details: metadata}
  end

  @doc """
  Routes a scored response based on its confidence category.

  - `:high` — returns `{:ok, response, metadata}` for direct use
  - `:medium` — returns `{:review, response, metadata}` recommending human review
  - `:low` — returns `{:fallback, response, metadata}` to trigger the fallback chain
  """
  def route(response, scored) do
    case scored.category do
      :high -> {:ok, response, scored}
      :medium -> {:review, response, scored}
      :low -> {:fallback, response, scored}
    end
  end

  # Private

  defp calculate_confidence(response, metadata) do
    signals = [
      length_signal(response),
      completion_signal(response),
      metadata_signal(metadata)
    ]

    score = Enum.sum(signals) / length(signals)

    clamp(score)
  end

  defp length_signal(response) do
    len = String.length(response)

    cond do
      len > 200 -> 0.9
      len > 50 -> 0.7
      len > 10 -> 0.4
      true -> 0.2
    end
  end

  defp completion_signal(response) do
    if String.match?(response, ~r/[.!?]\s*$/) do
      0.9
    else
      0.4
    end
  end

  defp metadata_signal(metadata) do
    cond do
      metadata[:model] && metadata[:model] != "unknown" -> 0.6
      true -> 0.3
    end
  end

  defp categorize(confidence) do
    config = Application.get_env(:haptic, :inference, [])
    high = Keyword.get(config, :high_threshold, @default_high)
    medium = Keyword.get(config, :medium_threshold, @default_medium)

    cond do
      confidence >= high -> :high
      confidence >= medium -> :medium
      true -> :low
    end
  end

  defp clamp(value) do
    value |> max(0.0) |> min(1.0)
  end
end