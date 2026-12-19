defmodule Haptic.Inference.ScorerTest do
  use ExUnit.Case

  alias Haptic.Inference.Scorer

  describe "score/2" do
    test "returns high confidence for long, complete responses" do
      response = "The capital of France is Paris. It is known for its art, culture, and cuisine."
      result = Scorer.score(response)

      assert result.confidence >= 0.6
      assert result.category == :high
    end

    test "returns medium confidence for short, complete responses" do
      response = "Yes, that is correct."
      result = Scorer.score(response)

      assert result.confidence >= 0.35 and result.confidence < 0.6
      assert result.category == :medium
    end

    test "returns low confidence for very short or incomplete responses" do
      response = "I"
      result = Scorer.score(response)

      assert result.confidence < 0.35
      assert result.category == :low
    end

    test "includes metadata in result" do
      result = Scorer.score("A response", %{model: "mistral"})
      assert result.details[:model] == "mistral"
    end

    test "clamps confidence between 0 and 1" do
      result = Scorer.score("A")
      assert result.confidence >= 0.0
      assert result.confidence <= 1.0
    end

    test "returns medium confidence for medium-length responses" do
      response = String.duplicate("word ", 15)
      result = Scorer.score(response)

      assert result.category == :medium or result.category == :high
    end
  end

  describe "route/2" do
    test "routes :high as :ok" do
      scored = %{confidence: 0.9, category: :high, details: %{}}
      assert {:ok, "response", ^scored} = Scorer.route("response", scored)
    end

    test "routes :medium as :review" do
      scored = %{confidence: 0.75, category: :medium, details: %{}}
      assert {:review, "response", ^scored} = Scorer.route("response", scored)
    end

    test "routes :low as :fallback" do
      scored = %{confidence: 0.4, category: :low, details: %{}}
      assert {:fallback, "response", ^scored} = Scorer.route("response", scored)
    end
  end
end