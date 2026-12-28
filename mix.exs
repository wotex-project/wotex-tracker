defmodule WotexTracker.MixProject do
  use Mix.Project

  @published_docs ~w(
    docs/contracts docs/decisions docs/evidence docs/guides docs/labs
    docs/plans docs/provenance docs/security docs/specs
  )

  def project, do: project(Mix.env())

  defp project(:verify) do
    claims = "6059f1dd9142993b6979799da77a2f3a326e0731b43ef120b750c959998a233b"

    [
      app: :wotex_tracker_counter,
      version: "0.1.0",
      elixir: "~> 1.18",
      lockfile: "verification/counter/mix.lock",
      deps_path: "verification/counter/deps",
      elixirc_paths: [
        "lib/wotex/tracker/position_order/counter.ex",
        "verification/counter/lib"
      ],
      deps: [
        {:sequent,
         github: "futhr/sequent", ref: "ffb4dbf6dd3db627fe24b10d736e457da47b4e8c", runtime: false}
      ],
      aliases: [
        verify: [
          "deps.get --check-locked",
          "compile --warnings-as-errors",
          "sequent.setup",
          "sequent --all --strict --fresh --jobs 1 --expect-claims #{claims}",
          "cmd elixir verification/counter/check.exs"
        ]
      ]
    ]
  end

  defp project(_) do
    [
      app: :wotex_tracker,
      version: "0.1.0",
      elixir: "~> 1.18",
      deps: deps(),
      elixirc_paths: elixirc_paths(Mix.env()),
      description: "Pure evidence-backed tracking and sensing values for WoTEx",
      package: [
        licenses: ["Apache-2.0"],
        links: %{"GitHub" => "https://github.com/wotex-project/wotex-tracker"},
        files:
          ~w(lib priv mix.exs .formatter.exs README.md LICENSE NOTICE SECURITY.md CONTRIBUTING.md) ++
            @published_docs
      ],
      source_url: "https://github.com/wotex-project/wotex-tracker",
      docs: [
        main: "readme",
        extras: docs_extras(),
        formatters: ["html"]
      ],
      test_coverage: [tool: ExCoveralls],
      dialyzer: [plt_add_apps: [:mix, :ex_unit]]
    ]
  end

  def cli, do: [preferred_envs: [check: :test, coveralls: :test, verify: :verify]]

  def application, do: [extra_applications: [:crypto]]

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp deps do
    [
      wotex(),
      # Keep fresh and minimum consumers above Decimal's allocation fix.
      {:ex_json_schema, "~> 0.11.5"},
      {:decimal, "~> 3.2.0"},
      {:stream_data, "~> 1.4.0", only: :test},
      {:excoveralls, "~> 0.18.5", only: :test},
      {:credo, "~> 1.7.19", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4.8", only: [:dev, :test], runtime: false},
      {:ex_check, "~> 0.17.0", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.40.4", only: [:dev, :test, :docs], runtime: false},
      {:doctest_formatter, "~> 0.4.1", only: [:dev, :test], runtime: false},
      {:mix_audit, "~> 2.1.5", only: [:dev, :test], runtime: false},
      {:yamerl, "~> 0.10.0", only: [:dev, :test], runtime: false}
    ]
  end

  defp wotex do
    case {System.get_env("WOTEX_PATH_DEPS"), Mix.env()} do
      {nil, _} ->
        {:wotex, "~> 0.1.0"}

      {"1", env} when env in [:dev, :test, :docs] ->
        {:wotex, path: "../wotex/packages/wotex", env: :dev, override: true}

      _ ->
        raise "WOTEX_PATH_DEPS accepts only 1 in dev/test/docs; production requires artifacts"
    end
  end

  defp docs_extras do
    readmes = %{
      "docs/labs/README.md" => "hardware-labs",
      "docs/labs/inventory/README.md" => "hardware-inventory",
      "docs/labs/tat140/README.md" => "tat140-lab"
    }

    [{"README.md", filename: "readme"}, "LICENSE", "CONTRIBUTING.md", "SECURITY.md"] ++
      Enum.map(published_markdown(), fn path ->
        case readmes do
          %{^path => filename} -> {path, filename: filename}
          _ -> path
        end
      end)
  end

  defp published_markdown do
    @published_docs
    |> Enum.flat_map(&Path.wildcard("#{&1}/**/*.md"))
    |> Enum.sort()
  end
end
