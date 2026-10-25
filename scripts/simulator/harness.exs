defmodule Wotex.Tracker.Simulator.Harness do
  @moduledoc false
  alias Wotex.Tracker.Protocols.Teltonika.{TAT140, TCPSession}
  alias Wotex.Tracker.Service.Cellular.Server, as: Cellular
  alias Wotex.Tracker.Service.Credentials
  alias Wotex.Tracker.Service.HTTP.{Config, Server}
  alias Wotex.Tracker.Simulator.Container

  def start(container, directory) do
    for app <- [:inets, :ssl, :wotex_tracker_service], do: Application.ensure_all_started(app)
    File.mkdir_p!(directory)
    File.chmod!(directory, 0o700)
    token = Credentials.generate_token()
    ingest = Credentials.generate_token()
    credentials = credentials(token, ingest)
    key = :crypto.strong_rand_bytes(32)
    {:ok, digest} = TCPSession.identity_digest("123456789012345", key)

    options = [
      directory: directory,
      credentials: credentials,
      ip: {127, 0, 0, 1},
      port: 0,
      public_origin: :listener,
      exposure: :loopback,
      contract: :teltonika_tat140_codec8e,
      cellular_ingress: :configured
    ]

    {:ok, config} = Config.new(options)

    cellular_options = [
      identity_key: key,
      ip: container.bind_ip,
      port: 0,
      devices: [
        %{
          identity_digest: digest,
          token: ingest,
          scope: "simulator",
          id: "synthetic-tat140",
          profile: TAT140.configured_profile()
        }
      ]
    ]

    open(%{
      container: container,
      directory: directory,
      options: options,
      config: config,
      cellular_options: cellular_options,
      token: token,
      scope: "simulator",
      started: System.system_time(:millisecond) - 40 * 60_000
    })
  end

  defp open(h) do
    {:ok, server} = Server.start_link(h.options)
    provider = fn -> Server.context(server, h.config) end
    {:ok, cellular} = Cellular.start_link(Keyword.put(h.cellular_options, :service, provider))
    {:ok, {_, api_port}} = Server.listener_info(server)
    {:ok, {_, tcp_port}} = Cellular.listener_info(cellular)

    Map.merge(h, %{
      server: server,
      cellular: cellular,
      tcp_port: tcp_port,
      api_origin: "http://127.0.0.1:#{api_port}"
    })
  end

  def restart(h) do
    close(h)
    open(h)
  end

  def close(h) do
    for pid <- [h.cellular, h.server], Process.alive?(pid) do
      Supervisor.stop(pid)
    end

    :ok
  catch
    :exit, _ -> :ok
  end

  def bootstrap(h) do
    %{"outcome" => "acknowledged"} = emit(h, 0)
    %{"items" => [%{"id" => observation}], "generation" => generation} = api(h, "/observations")

    enrolled =
      api(h, "/enrollments", %{
        "observation_id" => observation,
        "title" => "Simulated bike",
        "owner_confirmed" => true,
        "expected_generation" => generation
      })

    thing = enrolled["data"]["thing_id"]

    materialized =
      api(h, "/materialisations", %{
        "thing_id" => thing,
        "expected_generation" => enrolled["generation"]
      })

    api(h, "/policies", %{
      "id" => "simulator-battery",
      "kind" => "battery",
      "thing_id" => thing,
      "expected_generation" => materialized["generation"],
      "parameters" => %{
        "measurement_kind" => "batteryVoltage",
        "unit" => "V",
        "low_threshold" => 2.5,
        "clear_threshold" => 2.8,
        "maximum_age_ms" => 3_600_000,
        "future_skew_ms" => 1000,
        "accept_suspect" => false
      }
    })

    Map.put(h, :thing, thing)
  end

  def emit(h, step, mode \\ "normal", at \\ nil),
    do: Container.send(h.container, h.tcp_port, step, at || h.started, mode)

  def state(h), do: api(h, "/state/" <> URI.encode_www_form(h.thing))["value"]
  def generation(h), do: api(h, "/observations")["generation"]

  def history(h) do
    %{
      "schema" => "wtr.route-history-request.v2",
      "thing_id" => h.thing,
      "from_at" => h.started,
      "to_at" => h.started + 40 * 60_000,
      "event_time" => "reported_fix",
      "qualities" => ["valid"],
      "max_gap_ms" => 1_800_000,
      "max_gap_m" => 10_000,
      "page_size" => 2,
      "direction" => "forward",
      "cursor" => nil
    }
  end

  def api(h, path, body \\ nil) do
    headers = [{~c"authorization", String.to_charlist("Bearer " <> h.token)}]
    url = String.to_charlist(h.api_origin <> "/api/v1/scopes/" <> h.scope <> path)

    request =
      if body do
        {url, [{~c"idempotency-key", String.to_charlist(operation())} | headers],
         ~c"application/json", JSON.encode!(body)}
      else
        {url, headers}
      end

    {:ok, {{_, status, _}, _, bytes}} =
      :httpc.request(
        if(body, do: :post, else: :get),
        request,
        [timeout: 10_000, autoredirect: false],
        body_format: :binary
      )

    unless status == 200, do: raise("Simulator API #{path} failed (#{status}): #{bytes}")
    JSON.decode!(bytes)["data"]
  end

  defp operation do
    <<a::binary-size(8), b::binary-size(4), rest::binary>> =
      Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)

    <<_::binary-size(1), c::binary-size(3), _::binary-size(1), d::binary-size(3), e::binary>> =
      rest

    Enum.join([a, b, "4" <> c, "8" <> d, e], "-")
  end

  defp credentials(token, ingest) do
    entries =
      for {id, bearer, grants} <- [
            {"owner", token, ~w(read raw ingest enroll admin)},
            {"device", ingest, ~w(ingest)}
          ] do
        {:ok, digest} = Credentials.token_digest(bearer)

        %{
          id: id,
          principal: id,
          token_sha256: digest,
          grants: %{"simulator" => grants},
          expires_at: System.system_time(:millisecond) + 86_400_000
        }
      end

    {:ok, credentials} =
      Credentials.new(%{
        instance_id: "container-simulator",
        secret_key: :crypto.strong_rand_bytes(32),
        entries: entries
      })

    credentials
  end
end
