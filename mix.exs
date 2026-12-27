defmodule EHLSILI9486.MixProject do
  use Mix.Project

  def project do
    [
      app: :ehls_ili9486,
      version: "0.2.0",
      elixir: "~> 1.18",
      elixirc_paths: ["lib"],
      # lcd.erl
      erlc_paths: ["lib"],
      erlc_options: if(Mix.env() == :test, do: [:debug_info, {:d, :TEST}], else: [:debug_info]),
      deps: deps(),
      description: "The 3.5inch RPi Display (ILI9486 with an XPT2046 touch panel) for Elixir HLS: a drawing engine in the FPGA",
      package: [
        licenses: ["Apache-2.0"],
        links: %{"GitHub" => "https://github.com/elixir-hls/ehls_ili9486"},
        files: ~w(csr_headers.json gateware lib src mix.exs README.md CHANGELOG.md LICENSE),
        exclude_patterns: [~r/__pycache__/, ~r/\.pyc$/]
      ]
    ]
  end

  def application, do: []

  defp deps do
    [
      # ELIXIR_HLS: a working copy
      if(path = System.get_env("ELIXIR_HLS"), do: {:elixir_hls, path: path}, else: {:elixir_hls, "~> 0.4"})
    ]
  end
end
