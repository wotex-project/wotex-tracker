defmodule Wotex.Tracker.PositionOrder.Counter.Laws do
  @moduledoc "Checks counter direction on the full range admitted by PositionSample."
  use Sequent, check: :contracts

  alias Wotex.Tracker.PositionOrder.Counter

  law equal_values_conflict(n :: non_neg_integer(), m :: pos_integer()) do
    Counter.compare(n, n, m) == "sequence_conflict"
  end

  law shortest_path(x :: non_neg_integer(), y :: non_neg_integer(), m :: pos_integer()) do
    if m >= 3 and m <= 4_294_967_296 and x < m and y < m and x != y do
      forward = if x > y, do: x - y, else: m - y + x
      backward = if x < y, do: y - x, else: m - x + y

      expected =
        cond do
          forward == backward -> "sequence_ambiguous"
          forward > backward -> "sequence_older"
          x > y -> "sequence_advanced"
          true -> "sequence_wrapped"
        end

      Counter.compare(x, y, m) == expected
    else
      true
    end
  end

  law half_turn_in_both_directions(x :: non_neg_integer(), half :: pos_integer()) do
    if x < half and half >= 2 and half <= 2_147_483_648 do
      Counter.compare(x, x + half, 2 * half) == "sequence_ambiguous" and
        Counter.compare(x + half, x, 2 * half) == "sequence_ambiguous"
    else
      true
    end
  end
end
