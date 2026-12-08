defmodule Wotex.Tracker.PatchQualityDeps do
  @moduledoc false

  def run do
    :ok = Mix.start()
    Mix.Project.in_project(:quality_dependency_patches, ".", fn _ -> patch_dependencies() end)
  end

  defp patch_dependencies do
    deps_path = Mix.Project.deps_path()
    build_root = Mix.Project.build_path() |> Path.dirname()

    patched =
      for patch <- Path.wildcard(Path.join(__DIR__, "dependency-patches/*.patch")),
          dependency = Path.basename(patch, ".patch"),
          path = Path.expand(dependency, deps_path),
          File.dir?(path) and apply_unless_present(patch, path),
          Path.wildcard(Path.join([build_root, "*", "lib", dependency])) != [],
          do: dependency

    if patched != [], do: Mix.Task.run("deps.clean", ["--build" | patched])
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
