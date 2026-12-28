file = Path.join(__DIR__, "direction.smt2")
{output, status} = System.cmd("z3", ["-T:10", file], stderr_to_stdout: true)

unless status == 0 and String.split(output) == ~w(unsat unsat unsat unsat sat) do
  raise "Expected four counter invariants and a half-turn counterexample, got #{inspect(output)}"
end

IO.puts("Z3 verified four direction invariants and found the half-turn counterexample.")
