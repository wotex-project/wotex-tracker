defmodule Wotex.Tracker.PatchQualityDeps do
  @moduledoc false

  def run do
    deps_path = System.get_env("MIX_DEPS_PATH", "deps")

    patched =
      for patch <- Path.wildcard(Path.join(__DIR__, "dependency-patches/*.patch")),
          dependency = Path.basename(patch, ".patch"),
          path = Path.expand(dependency, deps_path),
          File.dir?(path) and apply_unless_present(patch, path),
          do: dependency

    if patched != [] do
      case System.cmd("mix", ["deps.clean", "--build" | patched], into: IO.stream()) do
        {_, 0} -> :ok
        {_, status} -> System.halt(status)
      end
    end
  end

  defp apply_unless_present(patch, path) do
    args = ["--fuzz=0", "-p1", "-i", patch]
    opts = [cd: path, stderr_to_stdout: true]

    case System.cmd("patch", ["--dry-run", "--reverse", "--force" | args], opts) do
      {_, 0} ->
        false

      _ ->
        forward = ["--forward", "--batch" | args]

        with {_, 0} <- System.cmd("patch", ["--dry-run" | forward], opts),
             {_, 0} <- System.cmd("patch", forward, opts) do
          IO.puts("Applied #{Path.basename(patch)}")
          true
        else
          {output, _} -> raise "Could not apply #{Path.basename(patch)}\n#{output}"
        end
    end
  end
end

Wotex.Tracker.PatchQualityDeps.run()
