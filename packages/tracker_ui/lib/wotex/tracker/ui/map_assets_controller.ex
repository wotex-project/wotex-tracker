defmodule Wotex.Tracker.UI.MapAssetsController do
  @moduledoc false
  use Phoenix.Controller, formats: [:html]
  import Plug.Conn
  alias Wotex.Tracker.UI.{MapCache, RemoteMintTransport, Sessions}

  # Public cartography only. Fixed provider and closed paths prevent this from
  # becoming a credential-bearing or arbitrary-URL proxy. Redirects are rejected.
  def show(conn, %{"path" => segments}) do
    path = "/" <> Enum.join(segments, "/")
    config = Phoenix.Controller.endpoint_module(conn).config(:tracker_ui)
    session = get_session(conn, :browser_session)

    with true <- allowed?(path),
         {:ok, _} <- Sessions.request(config[:sessions], session, :authorize),
         {:ok, body} <- resource(path, config),
         {:ok, _} <- Sessions.request(config[:sessions], session, :authorize) do
      conn
      |> put_resp_header("cache-control", "private, max-age=86400")
      |> put_resp_content_type(
        if(path == "/planet", do: "application/json", else: "application/octet-stream")
      )
      |> send_resp(200, body)
    else
      _ -> send_resp(conn, 503, "Map resource unavailable")
    end
  end

  def status(conn, _) do
    config = Phoenix.Controller.endpoint_module(conn).config(:tracker_ui)

    with {:ok, identity} <-
           Sessions.request(config[:sessions], get_session(conn, :browser_session), :authorize),
         true <- not is_nil(config[:map_cache]),
         {:ok, status} <- MapCache.status(config[:map_cache]) do
      json(conn, Map.put(status, "can_manage", identity["can_manage_queries"] == true))
    else
      _ -> send_resp(conn, 503, "Map cache unavailable")
    end
  end

  def manage(conn, %{"action" => action} = params)
      when map_size(params) == 1 and is_binary(action) do
    config = Phoenix.Controller.endpoint_module(conn).config(:tracker_ui)

    parsed =
      case Integer.parse(action) do
        {n, ""} -> n
        _ -> action
      end

    with {:ok, %{"can_manage_queries" => true}} <-
           Sessions.request(config[:sessions], get_session(conn, :browser_session), :authorize),
         true <- not is_nil(config[:map_cache]),
         :ok <- MapCache.manage(config[:map_cache], parsed) do
      status(conn, %{})
    else
      _ -> send_resp(conn, 403, "Map storage management unavailable")
    end
  end

  def manage(conn, _), do: send_resp(conn, 400, "Invalid map storage request")

  defp resource(path, config) do
    cached = if config[:map_cache], do: MapCache.get(config[:map_cache], path), else: :miss

    case cached do
      {:ok, body, :fresh} ->
        {:ok, body}

      {:ok, body, _} when path != "/planet" ->
        {:ok, body}

      _ ->
        refresh(path, config, cached)
    end
  end

  defp refresh(path, config, cached) do
    case fetch(path, config) do
      {:ok, 200, _, body} ->
        if config[:map_cache], do: MapCache.put(config[:map_cache], path, body)
        {:ok, body}

      _ ->
        cached_body(cached)
    end
  end

  defp cached_body({:ok, body, _}), do: {:ok, body}
  defp cached_body(_), do: {:error, :unavailable}

  @doc false
  def allowed?("/planet"), do: true

  def allowed?(path) when is_binary(path) and byte_size(path) <= 256 do
    Regex.match?(
      ~r"\A/planet/[0-9]{8}_[0-9]{6}_pt/(?:[0-9]|1[0-4])/[0-9]{1,5}/[0-9]{1,5}\.pbf\z",
      path
    ) or
      Regex.match?(
        ~r"\A/fonts/Noto Sans (?:Regular|Italic|Bold)/[0-9]{1,5}-[0-9]{1,5}\.pbf\z",
        path
      )
  end

  def allowed?(_), do: false

  defp fetch(path, config) do
    transport = config[:map_transport] || {RemoteMintTransport, nil}
    {module, context} = transport

    module.request(context, %{scheme: :https, host: "tiles.openfreemap.org", port: 443}, %{
      method: "GET",
      path: URI.encode(path, &(&1 != ?\s)),
      body: "",
      timeout_ms: 10_000,
      headers: [
        {"user-agent", "WoTExTracker/0.1 (regional offline maps; openfreemap.org)"},
        {"accept", "*/*"}
      ]
    })
  end
end
