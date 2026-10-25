defmodule Wotex.Tracker.UI.Layout do
  @moduledoc """
  Renders the shared browser document for server and kiosk hosts.

  The root layout includes navigation, sign-out, a skip link, connection
  status, and the CSRF token. It loads Phoenix, LiveView, and Tracker assets
  from the local host. Screen content is supplied through `root/1` rather than
  duplicated by each presentation host.
  """

  use Phoenix.Component

  @doc "Renders the common root document for browsers, kiosks and presentation hosts."
  def root(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang="en">
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <meta name="csrf-token" content={Plug.CSRFProtection.get_csrf_token()} />
        <title>WoTEx Tracker</title>
        <script defer src="/assets/phoenix/phoenix.min.js">
        </script>
        <script defer src="/assets/liveview/phoenix_live_view.min.js">
        </script>
        <Wotex.Tracker.UI.Assets.entry />
      </head>
      <body class="wotex-lab" data-wotex-design-system>
        <a class="skip" href="#main">Skip to content</a>
        <div id="connection-status" role="status" aria-live="polite" hidden>
          Reconnecting. Displayed information may be out of date.
        </div>
        <noscript>This application needs JavaScript for its interactive screens.</noscript>
        {@inner_content}
        <footer class="tracker-public-links">
          <a href="/">WoTEx Tracker</a><a href="/safety">Safety</a>
        </footer>
      </body>
    </html>
    """
  end
end
