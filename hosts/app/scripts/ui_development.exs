defmodule Wotex.Tracker.Host.UIDevelopment do
  @moduledoc false

  import Bitwise

  alias Wotex.Tracker.Observation
  alias Wotex.Tracker.Protocols.Teltonika.{ATC700, Codec8Extended, TAT140}
  alias Wotex.Tracker.Host.{Browser, BrowserConfig, Supervisor}
  alias Wotex.Tracker.Service
  alias Wotex.Tracker.Service.{Credentials, Identifier}
  alias Wotex.Tracker.Service.HTTP.{Config, Server}
  alias Wotex.Tracker.UI.MapPack

  def run do
    ensure_apps!()
    port = available_port!()
    origin = "http://127.0.0.1:#{port}"
    directory = development_directory!()
    token = Credentials.generate_token()
    credentials = credentials!(token)
    device = development_device!()
    {:ok, map_pack} = MapPack.new(development_map_pack())

    service_options = [
      directory: directory,
      credentials: credentials,
      ip: {127, 0, 0, 1},
      port: 0,
      public_origin: :listener,
      exposure: :loopback,
      contract: device.contract,
      cellular_ingress: :configured
    ]

    browser = %BrowserConfig{
      ip: {127, 0, 0, 1},
      port: port,
      public_origin: origin,
      exposure: :loopback,
      tls: nil,
      secret_key_base: Base.encode64(:crypto.strong_rand_bytes(64)),
      prompt: nil,
      map_pack: map_pack,
      map_cache_directory: Path.join(directory, "map-cache")
    }

    {:ok, host} =
      Supervisor.start_link(service: service_options, browser: browser, native_resource: nil)

    {:ok, api} = Server.child(host, Server)
    {:ok, config} = Config.new(service_options)
    {:ok, service} = Server.context(api, config)
    thing = seed!(service, token, device)
    {:ok, {{127, 0, 0, 1}, ^port}} = Browser.Endpoint.server_info(:http)

    IO.puts("WOTEX_UI_ORIGIN=#{origin}")
    IO.puts("WOTEX_UI_SCOPE=workshop")
    IO.puts("WOTEX_UI_TOKEN=#{token}")
    IO.puts("WOTEX_UI_THING=#{thing}")
    IO.puts("WOTEX_UI_DEVICE=#{device.name}")

    IO.puts(
      "WOTEX_UI_PROVISIONING=#{origin}/assets/#{URI.encode(thing, &URI.char_unreserved?/1)}/provisioning?device=#{device.name}"
    )

    IO.puts("WOTEX_UI_READY=1")

    receive do
      :stop -> :ok
    end
  end

  defp ensure_apps! do
    for application <- [:inets, :ssl, :wotex_tracker_service, :wotex_tracker_ui] do
      {:ok, _} = Application.ensure_all_started(application)
    end
  end

  defp available_port! do
    {:ok, socket} =
      :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}, reuseaddr: false])

    {:ok, {{127, 0, 0, 1}, port}} = :inet.sockname(socket)
    :ok = :gen_tcp.close(socket)
    port
  end

  defp development_directory! do
    nonce = Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)

    path =
      Path.expand(
        "_build/ui-development/#{nonce}",
        File.cwd!()
      )

    :ok = File.mkdir_p(path)
    :ok = File.chmod(path, 0o700)
    System.at_exit(fn _ -> File.rm_rf(path) end)
    path
  end

  defp credentials!(token) do
    {:ok, digest} = Credentials.token_digest(token)

    {:ok, credentials} =
      Credentials.new(%{
        instance_id: "ui-development",
        secret_key: :crypto.strong_rand_bytes(32),
        entries: [
          %{
            id: "development-owner",
            principal: "development-owner",
            token_sha256: digest,
            grants: %{"workshop" => ~w(read raw ingest enroll admin)},
            expires_at: System.system_time(:millisecond) + 86_400_000
          }
        ]
      })

    credentials
  end

  defp development_map_pack do
    :wotex_tracker_ui
    |> Application.app_dir("priv/maps/stockholm-sodermalm.json")
    |> File.read!()
    |> Jason.decode!()
  end

  # Only the disposable development fixture is relocated to the example map.
  defp map_fixture(frame, points) do
    {:ok, packet} = Codec8Extended.decode_frame(frame)
    last = List.last(points)

    points =
      Enum.map(0..(packet.record_count - 1), fn index ->
        Enum.at(points, index) || %{last | at: last.at + (index - length(points) + 1) * 1000}
      end)

    size = byte_size(frame) - 12
    <<header::binary-size(8), data::binary-size(^size), _crc::32>> = frame

    data =
      packet.records
      |> Enum.with_index()
      |> Enum.reduce(data, fn {record, index}, data ->
        priority = %{low: 0, high: 1, panic: 2}[record.priority]
        gps = record.gps

        point = Enum.at(points, index)

        old =
          <<record.timestamp_ms::64, priority, gps.longitude_raw::signed-32,
            gps.latitude_raw::signed-32, gps.altitude_m::signed-16, gps.angle_deg::16,
            gps.satellites, gps.speed_km_h::16>>

        longitude = round(point.longitude * 10_000_000)
        latitude = round(point.latitude * 10_000_000)
        satellites = if Map.get(point, :missing, false), do: 0, else: gps.satellites

        updated =
          <<point.at::64, priority, longitude::signed-32, latitude::signed-32,
            gps.altitude_m::signed-16, gps.angle_deg::16, satellites, gps.speed_km_h::16>>

        :binary.replace(data, old, updated)
      end)

    crc =
      Enum.reduce(:binary.bin_to_list(data), 0, fn byte, crc ->
        Enum.reduce(1..8, bxor(crc, byte), fn _, value ->
          if band(value, 1) == 1, do: bxor(bsr(value, 1), 0xA001), else: bsr(value, 1)
        end)
      end)

    <<header::binary, data::binary, crc::32>>
  end

  defp development_device! do
    case System.get_env("WOTEX_UI_DEVICE", "tat140") do
      "tat140" ->
        %{
          name: "tat140",
          contract: :teltonika_tat140_codec8e,
          fixture: "tat140_ble_sensor.json",
          observation_id: "ui-development-tat140",
          source_device: "development-tat140",
          configured_profile: TAT140.configured_profile(),
          title: "Cargo bike tracker"
        }

      "atc700" ->
        %{
          name: "atc700",
          contract: :teltonika_atc700_codec8e,
          fixture: "atc700_demo.json",
          observation_id: "ui-development-atc700",
          source_device: "development-atc700",
          configured_profile: ATC700.configured_profile(),
          title: "Development ATC700"
        }

      _ ->
        raise "WOTEX_UI_DEVICE accepts only tat140 or atc700"
    end
  end

  defp seed!(service, token, device) do
    now = System.system_time(:millisecond)

    fixture_path =
      Path.expand("../../../test/fixtures/teltonika/#{device.fixture}", __DIR__)

    {:ok, fixture} = fixture_path |> File.read!() |> Wotex.JSON.decode()
    [vector] = fixture["vectors"]
    frame = Base.decode16!(vector["hex"])
    {:ok, packet} = Codec8Extended.decode_frame(frame)
    [first | remaining] = development_reports(now) |> Enum.chunk_every(packet.record_count)
    imported = submit_fixture!(service, token, device, frame, first, 0, "0", now)

    {:ok, enrolled} =
      Service.enroll(
        service,
        token,
        "workshop",
        Identifier.uuid(),
        %{
          "observation_id" => imported["data"]["observation_id"],
          "title" => device.title,
          "owner_confirmed" => true,
          "expected_generation" => imported["generation"]
        },
        now
      )

    thing = enrolled["data"]["thing_id"]

    {:ok, provisioned} =
      Service.materialize(
        service,
        token,
        "workshop",
        Identifier.uuid(),
        %{"thing_id" => thing, "expected_generation" => enrolled["generation"]},
        now
      )

    remaining
    |> Enum.with_index(1)
    |> Enum.reduce(provisioned["generation"], fn {points, index}, generation ->
      submit_fixture!(service, token, device, frame, points, index, generation, now)["generation"]
    end)

    thing
  end

  defp submit_fixture!(service, token, device, frame, points, index, generation, now) do
    frame = map_fixture(frame, points)
    {:ok, packet} = Codec8Extended.decode_frame(frame)
    received = Enum.max(Enum.map(packet.records, & &1.timestamp_ms)) + 5000

    {:ok, observation} =
      Observation.new(%{
        id: device.observation_id <> "-" <> to_string(index),
        observed_at: received,
        ingress: "cellular",
        source: %{"adapter" => "teltonika-tcp", "device" => device.source_device},
        addressing: %{"identity_digest" => String.duplicate("a", 64)},
        payload: {:bytes, frame},
        radio: %{},
        transport: %{"codec" => 0x8E, "record_count" => packet.record_count},
        provenance: %{
          "protocol" => "teltonika-codec8-extended",
          "configured_profile" => device.configured_profile,
          "identity_assurance" => "configured-routing-identifier",
          "kind" => "synthetic-map-development"
        }
      })

    {:ok, observation_document} = Observation.to_map(observation)

    {:ok, imported} =
      Service.submit(
        service,
        token,
        "workshop",
        Identifier.uuid(),
        %{"observation" => observation_document, "expected_generation" => generation},
        now
      )

    imported
  end

  # Synthetic movement follows these vertices from the attributed local pack.
  # It demonstrates cartography and gaps; it is not a road-matching algorithm or
  # a physical capture. Device clocks retain their untrusted profile status.
  defp development_reports(now) do
    path = [
      [59.319232, 18.056722],
      [59.319536, 18.059388],
      [59.319128, 18.059598],
      [59.318636, 18.059828],
      [59.31845, 18.059973],
      [59.314571, 18.061867]
    ]

    yesterday = sample_path(path, 8, now - 86_400_000 - 480_000)

    outward =
      sample_path(path, 16, now - 90 * 60_000) |> List.update_at(8, &Map.put(&1, :missing, true))

    homeward = sample_path(Enum.reverse(path), 8, now - 8 * 60_000)
    yesterday ++ outward ++ homeward
  end

  defp sample_path(path, count, start) do
    edges =
      Enum.chunk_every(path, 2, 1, :discard)
      |> Enum.map(fn [[a, b], [c, d]] ->
        {[[a, b], [c, d]], :math.sqrt(:math.pow(c - a, 2) + :math.pow((d - b) * 0.51, 2))}
      end)

    total = Enum.reduce(edges, 0, fn {_edge, length}, sum -> sum + length end)

    Enum.map(0..(count - 1), fn index ->
      [latitude, longitude] = along(edges, total * index / (count - 1))
      %{latitude: latitude, longitude: longitude, at: start + index * 60_000}
    end)
  end

  defp along([{[[a, b], [c, d]], length} | rest], offset) do
    if offset > length and rest != [],
      do: along(rest, offset - length),
      else: [a + (c - a) * min(1, offset / length), b + (d - b) * min(1, offset / length)]
  end
end

Wotex.Tracker.Host.UIDevelopment.run()
