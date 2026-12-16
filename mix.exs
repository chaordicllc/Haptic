defmodule Haptic.MixProject do
  use Mix.Project

  def project do
    [
      app: :haptic,
      version: "0.1.0",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      test_coverage: [tool: ExCoveralls]
    ]
  end

  def cli do
    [
      preferred_envs: [
        coveralls: :test,
        "coveralls.detail": :test,
        "coveralls.post": :test,
        "coveralls.html": :test
      ],
      aliases: aliases()
    ]
  end

  defp aliases do
    [
      "haptic.config.mode": "haptic.config.mode"
    ]
  end

  def application do
    [
      extra_applications: [:logger, :crypto, :hackney],
      mod: {Haptic.Application, []}
    ]
  end

  defp deps do
    [
      {:ex_doc, "~> 0.34", runtime: false},
      {:stream_data, "~> 1.0", only: :test},
      {:excoveralls, "~> 0.18", only: :test},
      {:hackney, "~> 1.20"},
      {:jason, "~> 1.4"}
    ]
  end
end
