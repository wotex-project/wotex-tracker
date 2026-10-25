defmodule Wotex.Tracker.Service.RecordingRequest do
  @moduledoc false
  alias Wotex.Tracker.Service.{Codec, Identifier}

  @fields ~w(schema thing_id from_at to_at event_time qualities max_gap_ms max_gap_m page_size direction cursor)
  @enforce_keys [:input, :identity]
  defstruct @enforce_keys

  def new(%{} = input) do
    with true <- Enum.sort(Map.keys(Map.delete(input, "anchor_report"))) == Enum.sort(@fields),
         true <- input["schema"] == "wtr.route-history-request.v2",
         "urn:uuid:" <> uuid <- input["thing_id"],
         true <- Identifier.operation?(uuid),
         true <- window?(input["from_at"], input["to_at"]),
         true <- input["event_time"] in ~w(trusted_fix trusted_fix_or_receiver reported_fix),
         true <- qualities?(input["qualities"]),
         true <- integer?(input["max_gap_ms"], 1, 2_678_400_000),
         true <-
           is_number(input["max_gap_m"]) and input["max_gap_m"] > 0 and
             input["max_gap_m"] <= 40_100_000,
         true <- integer?(input["page_size"], 1, 100),
         true <- input["direction"] in ~w(forward backward),
         true <- is_nil(input["cursor"]) or is_binary(input["cursor"]) do
      if anchor?(input["anchor_report"]),
        do: {:ok, %__MODULE__{input: input, identity: Codec.digest(Map.delete(input, "cursor"))}},
        else: {:error, :invalid_request}
    else
      _ -> {:error, :invalid_request}
    end
  end

  def new(_), do: {:error, :invalid_request}
  defp anchor?(nil), do: true

  defp anchor?(value) when is_binary(value),
    do: Regex.match?(~r/\Awtr1_[A-Za-z0-9_-]{43}\z/, value)

  defp anchor?(_), do: false

  def column(%__MODULE__{input: %{"event_time" => basis}}),
    do:
      Map.fetch!(
        %{
          "reported_fix" => "reported_at",
          "trusted_fix" => "trusted_at",
          "trusted_fix_or_receiver" => "fallback_at"
        },
        basis
      )

  defp window?(from, to),
    do: Codec.time?(from) and Codec.time?(to) and from < to and to - from <= 31 * 86_400_000

  defp integer?(n, lo, hi), do: is_integer(n) and n >= lo and n <= hi

  defp qualities?(list) when is_list(list),
    do:
      list != [] and length(list) <= 2 and Enum.uniq(list) == list and
        Enum.all?(list, &(&1 in ~w(valid suspect)))

  defp qualities?(_), do: false
end
