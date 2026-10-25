defmodule Wotex.Tracker.UI.DesignSystemTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Tracker.UI.DesignSystem

  test "tokens are versioned JSON-compatible data and every theme has the same roles" do
    assert DesignSystem.version() == "0.5.0"
    tokens = DesignSystem.tokens()
    assert Enum.sort(Map.keys(tokens)) == ["contrast", "dark", "light", "system"]

    roles = for theme <- Map.values(tokens), do: Enum.sort(Map.keys(theme))
    assert length(Enum.uniq(roles)) == 1
    assert Enum.all?(hd(roles), &String.starts_with?(&1, "semantic."))
    assert Jason.decode!(Jason.encode!(tokens)) == tokens

    assert File.read!(Path.expand("../priv/static/tokens.css", __DIR__)) ==
             DesignSystem.stylesheet()
  end

  test "CSS is deterministic, scoped and derived from the tokens without external assets" do
    css = DesignSystem.stylesheet()
    assert css == DesignSystem.stylesheet()
    assert css =~ ".wotex-lab[data-wotex-design-system][data-wotex-theme=\"dark\"]"
    assert css =~ ".wotex-lab[data-wotex-design-system][data-wotex-theme=\"contrast\"]"
    assert css =~ ":focus-visible"
    refute css =~ ":root"
    refute css =~ "@import"
    refute css =~ "url("

    for {_, tokens} <- DesignSystem.tokens(), {name, value} <- tokens do
      variable =
        name
        |> String.replace(".", "-")
        |> String.replace(~r/([A-Z])/, "-\\1")
        |> String.downcase()

      assert css =~ "--wotex-#{variable}: #{value};"
    end
  end

  test "contract and override declarations are closed and deterministic" do
    contract = DesignSystem.contract()

    assert contract["schema_version"] == "wotex-tracker-design-system/v1"

    for field <- ~w(token_digest stylesheet_digest) do
      assert contract[field] =~ ~r/\Asha256:[0-9a-f]{64}\z/
    end

    assert {:ok, "--wotex-semantic-color-accent:#123456;"} =
             DesignSystem.override_style(%{"semantic.color.accent" => "#123456"})

    assert {:error, {:invalid_design_token_override, "caller"}} =
             DesignSystem.validate_overrides(%{"caller" => "#123456"})
  end

  test "text and state colors meet normal-text contrast on both neutral surfaces" do
    for theme <- ["light", "dark", "contrast"],
        surface <- ["semantic.color.canvas", "semantic.color.surface"] do
      tokens = DesignSystem.tokens()[theme]

      for foreground <-
            ~w(semantic.color.text semantic.color.muted semantic.color.success semantic.color.warning semantic.color.danger) do
        assert contrast(tokens[foreground], tokens[surface]) >= 4.5
      end

      assert contrast(tokens["semantic.color.focus"], tokens[surface]) >= 3.0
      assert contrast(tokens["semantic.color.controlBorder"], tokens[surface]) >= 3.0

      assert contrast(tokens["semantic.color.accentText"], tokens["semantic.color.accent"]) >=
               4.5
    end
  end

  test "overrides reject CSS injection and admit only typed token values" do
    assert {:ok, %{}} = DesignSystem.validate_overrides([])

    for invalid <- [nil, ["invalid"], 42] do
      assert {:error, _} = DesignSystem.validate_overrides(invalid)
    end

    for {role, value} <- [
          {"semantic.color.text", "red;display:none"},
          {"semantic.space.panel", "url(https://invalid.example)"},
          {"semantic.motion.panel", 120}
        ] do
      assert {:error, _} = DesignSystem.override_style(%{role => value})
    end

    for {role, value} <- [
          {:"semantic.color.text", "rgb(10 20 30)"},
          {:"semantic.space.panel", "1rem"},
          {:"semantic.radius.panel", "4px"},
          {:"semantic.motion.panel", "0.1s"}
        ] do
      assert {:ok, overrides} = DesignSystem.validate_overrides([{role, value}])
      assert overrides[to_string(role)] == value
    end
  end

  defp contrast(left, right) do
    [low, high] = Enum.sort([luminance(left), luminance(right)])
    (high + 0.05) / (low + 0.05)
  end

  defp luminance("#" <> hex) do
    <<red, green, blue>> = Base.decode16!(hex, case: :mixed)
    0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
  end

  defp linear(channel) do
    value = channel / 255
    if value <= 0.04045, do: value / 12.92, else: :math.pow((value + 0.055) / 1.055, 2.4)
  end
end
