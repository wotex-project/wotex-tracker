defmodule Wotex.Tracker.UI.MapAssetsControllerTest do
  use ExUnit.Case, async: false
  import Phoenix.ConnTest
  alias Wotex.Tracker.Service.Fixtures
  alias Wotex.Tracker.UI.{Local, MapCache, Sessions, TestEndpoint}
  @endpoint TestEndpoint

  defmodule Transport do
    def request({owner, availability}, origin, request) do
      send(owner, {:map_resource, origin, request})

      if Agent.get(availability, & &1),
        do: {:ok, 200, [], "public map bytes"},
        else: {:error, :offline}
    end
  end

  setup do
    c = Fixtures.service()
    cache = start_supervised!({MapCache, directory: Path.join(c.directory, "maps")})
    availability = start_supervised!({Agent, fn -> true end})

    sessions =
      start_supervised!(
        {Sessions, client: {Local, fn -> {:ok, c.service} end}, clock: fn -> c.now end}
      )

    start_supervised!({Phoenix.PubSub, name: Wotex.Tracker.UI.TestPubSub})

    start_supervised!(
      {TestEndpoint,
       secret_key_base: String.duplicate("s", 64),
       live_view: [signing_salt: "maps"],
       pubsub_server: Wotex.Tracker.UI.TestPubSub,
       url: [host: "www.example.com", scheme: "https", port: 443],
       check_origin: ["https://www.example.com"],
       render_errors: [formats: [html: Wotex.Tracker.UI.ErrorHTML], layout: false],
       server: false,
       tracker_ui: [
         sessions: sessions,
         map_cache: cache,
         map_transport: {Transport, {self(), availability}}
       ]}
    )

    {:ok, %{"id" => session}} = Sessions.login(sessions, c.admin, c.scope)

    Map.merge(c, %{
      conn: build_conn() |> init_test_session(%{"browser_session" => session}),
      cache: cache,
      availability: availability,
      sessions: sessions,
      session: session,
      directory: c.directory
    })
  end

  test "cartography is cached automatically and cached delivery rechecks the session", c do
    assert get(c.conn, "/map-assets/planet").resp_body == "public map bytes"

    assert_receive {:map_resource, %{host: "tiles.openfreemap.org", scheme: :https},
                    %{headers: headers}}

    assert {"user-agent", "WoTExTracker/0.1 (regional offline maps; openfreemap.org)"} in headers
    Agent.update(c.availability, fn _ -> false end)
    assert get(c.conn, "/map-assets/planet").status == 200
    refute_receive {:map_resource, _, _}
    assert json_response(get(c.conn, "/map-cache"), 200)["resources"] == 1
    for path <- Path.wildcard(Path.join([c.directory, "maps", "*.map"])), do: File.touch!(path, 1)
    assert get(c.conn, "/map-assets/planet").resp_body == "public map bytes"
    assert_receive {:map_resource, _, _}
    assert get(c.conn, "/map-assets/fonts/Noto%20Sans%20Regular/0-255.pbf").status == 503
    assert get(c.conn, "/map-assets/invalid").status == 503
    :ok = Sessions.logout(c.sessions, c.session)
    assert get(c.conn, "/map-assets/planet").status == 503
    assert get(c.conn, "/map-cache").status == 503
  end

  test "map storage management requires current admin authority and a closed request", c do
    assert json_response(post(c.conn, "/map-cache", %{"action" => "50"}), 200)["limit_mb"] == 50
    assert json_response(post(c.conn, "/map-cache", %{"action" => "clear"}), 200)["bytes"] == 0
    assert post(c.conn, "/map-cache", %{"action" => "invalid"}).status == 403
    assert post(c.conn, "/map-cache", %{"action" => ["50"]}).status == 400
    assert post(c.conn, "/map-cache", %{}).status == 400
    {:ok, %{"id" => session}} = Sessions.login(c.sessions, c.reader, c.scope)
    reader = build_conn() |> init_test_session(%{"browser_session" => session})
    assert post(reader, "/map-cache", %{"action" => "100"}).status == 403
    assert json_response(get(reader, "/map-cache"), 200)["can_manage"] == false
    assert {:ok, %{"limit_mb" => 50}} = MapCache.status(c.cache)
  end
end
