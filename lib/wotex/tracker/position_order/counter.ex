defmodule Wotex.Tracker.PositionOrder.Counter do
  @moduledoc """
  Compares admitted sequence values within one scope, session and modulus.

  `Wotex.Tracker.PositionOrder` handles duplicates, resets and changes of
  modulus before comparing counters. Each admitted value is less than
  the modulus, so adding it once corrects any negative difference.
  """

  @doc "Classifies the current value relative to the preceding value."
  @spec compare(non_neg_integer(), non_neg_integer(), pos_integer()) :: String.t()
  def compare(value, value, _modulus), do: "sequence_conflict"

  def compare(current, previous, modulus) do
    difference = current - previous
    distance = if difference < 0, do: difference + modulus, else: difference
    twice = 2 * distance

    cond do
      twice > modulus -> "sequence_older"
      twice == modulus -> "sequence_ambiguous"
      difference < 0 -> "sequence_wrapped"
      true -> "sequence_advanced"
    end
  end
end
