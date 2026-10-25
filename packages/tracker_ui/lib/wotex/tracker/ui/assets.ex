defmodule Wotex.Tracker.UI.Assets do
  @moduledoc """
  Resolves the packaged Tracker Vite entry through Phoenix Assets.

  Every presentation host serves this package's same static artifact. Resolution
  uses an explicit package path and starts no development asset process.
  """
  use Phoenix.Component

  @doc "Renders the local, compiled entry and all of its required styles."
  def entry(assigns) do
    path = Application.app_dir(:wotex_tracker_ui, "priv/static/.vite/manifest.json")
    {:ok, manifest} = PhoenixAssets.Manifest.load(path)
    resolved = PhoenixAssets.Manifest.resolve!(manifest, "assets/app.js")
    assigns = assign(assigns, :assets, resolved)

    ~H"""
    <link :for={path <- @assets.css} rel="stylesheet" href={"/assets" <> path} />
    <link :for={path <- @assets.imports} rel="modulepreload" href={"/assets" <> path} />
    <script type="module" src={"/assets" <> @assets.file}>
    </script>
    """
  end
end
