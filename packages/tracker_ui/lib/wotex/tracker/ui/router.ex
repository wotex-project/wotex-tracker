defmodule Wotex.Tracker.UI.Router do
  @moduledoc """
  Mounts the shared sign-in and authorized LiveView routes.

  A host owns the endpoint, listener, and session store. This router supplies
  session and CSRF handling, a restrictive content security policy, no-store
  responses, and the `Wotex.Tracker.UI.Auth` mount hook for protected screens.
  The UI package does not start a server by importing this module.
  """

  use Phoenix.Router
  import Phoenix.LiveView.Router

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {Wotex.Tracker.UI.Layout, :root})
    plug(:protect_from_forgery)

    plug(:put_secure_browser_headers, %{
      "content-security-policy" =>
        "default-src 'none'; script-src 'self'; worker-src 'self' blob:; style-src 'self'; connect-src 'self'; img-src 'self' blob: data:; form-action 'self'; base-uri 'none'; frame-ancestors 'none'",
      "referrer-policy" => "no-referrer"
    })

    plug(:no_cache)
  end

  scope "/", Wotex.Tracker.UI, log: false do
    pipe_through(:browser)
    get("/sign-in", SessionController, :new, log: false)
    get("/map-assets/*path", MapAssetsController, :show, log: false)
    get("/map-cache", MapAssetsController, :status, log: false)
    post("/map-cache", MapAssetsController, :manage, log: false)
    post("/session", SessionController, :create, log: false)
    post("/session/logout", SessionController, :delete, log: false)
    live("/safety", SafetyLive, :show)

    live_session :tracker, on_mount: [{Wotex.Tracker.UI.Auth, :default}] do
      live("/", WorkspaceLive, :assets)
      live("/setup", WorkspaceLive, :observations)
      live("/dashboards", WorkspaceLive, :dashboard_index)
      live("/dashboards/compare", WorkspaceLive, :dashboard_compare)
      live("/operations", WorkspaceLive, :operational)
      live("/access", WorkspaceLive, :access)
      live("/privacy", WorkspaceLive, :privacy)
      live("/activity", WorkspaceLive, :activity)
      live("/protection", WorkspaceLive, :protection)
      live("/protection/alerts", WorkspaceLive, :alert_index)
      live("/protection/alerts/:id", WorkspaceLive, :alert)
      live("/protection/:id", WorkspaceLive, :rule)
      live("/dashboards/:id", WorkspaceLive, :dashboard)
      live("/observations/:id", WorkspaceLive, :observation)
      live("/assets/:id/observations", WorkspaceLive, :association_select)
      live("/assets/:thing_id/observations/:observation_id", WorkspaceLive, :association)
      live("/assets/:id/analytics", WorkspaceLive, :analytics)
      live("/assets/:id/route", WorkspaceLive, :route)
      live("/assets/:id/trips/:trip_id", WorkspaceLive, :trip_summary)
      live("/assets/:id/trips", WorkspaceLive, :trip)
      live("/assets/:id/arming", WorkspaceLive, :arming)
      live("/assets/:id/presence", WorkspaceLive, :presence)
      live("/assets/:id/interactions", WorkspaceLive, :interaction)
      live("/assets/:id/provisioning", WorkspaceLive, :provisioning)
      live("/assets/:id/protection", WorkspaceLive, :rule_create)
      live("/assets/:id/remove", WorkspaceLive, :asset_remove)
      live("/assets/:id", WorkspaceLive, :asset)
    end
  end

  defp no_cache(conn, _), do: Plug.Conn.put_resp_header(conn, "cache-control", "no-store")
end
