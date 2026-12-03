defmodule NervesSign.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/underjord/nerves_sign"

  def project do
    [
      app: :nerves_sign,
      version: @version,
      elixir: "~> 1.16",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description:
        "Compile-time Nerves secure boot tooling: dm-verity + dm-crypt boot.img " <>
          "generation, signing, and initramfs packaging around nerves_cryptinit",
      package: package(),
      source_url: @source_url,
      docs: [main: "readme", extras: ["README.md", "PLAN.md"]],
      name: "NervesSign",
      aliases: aliases(),
      dialyzer: dialyzer()
    ]
  end

  def application do
    [extra_applications: [:logger]]
  end

  def aliases do
    [
      check: [
        "hex.audit",
        "compile --warnings-as-errors --force",
        "format --check-formatted",
        "credo --strict",
        "deps.unlock --check-unused",
        "spellweaver.check",
        "dialyzer"
      ],
      precommit: [
        "hex.audit",
        "compile --warnings-as-errors --force",
        "format",
        "credo --strict",
        "deps.unlock --unused",
        "spellweaver.check",
        "dialyzer",
        "test"
      ]
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  def dialyzer do
    [
      plt_add_apps: [:mix],
      ignore_warnings: ".dialyzer_ignore.exs"
    ]
  end

  defp deps do
    [
      # Temp file handling for build artifacts
      {:briefly, "~> 0.5"},

      # The runtime init we package. Pinned git dep until it stabilizes on hex.
      {:nerves_cryptinit, github: "underjord/nerves_cryptinit", runtime: false, app: false},

      # RPi4 EEPROM bootloader test double, drives the integration suite.
      {:bodge_rpiboottest, path: "../bodge_rpiboottest", only: :test},

      # The musl cross-toolchain (same artifact as the
      # nerves_toolchain_*_musl hex packages) is fetched on demand by
      # NervesSign.Toolchain, pinned per board, so it works under any
      # MIX_TARGET during post-processing without a target-gated dep.

      # Project standards from nstandard: docs, linters and `mix check`.
      {:nstandard, "~> 0.5", runtime: false},
      {:ex_doc, "~> 0.40", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:spellweaver, "~> 0.1.8", only: [:dev, :test], runtime: false}
    ]
  end

  defp package do
    [
      licenses: ["Apache-2.0"],
      links: %{"GitHub" => @source_url},
      name: :nerves_sign
    ]
  end
end
