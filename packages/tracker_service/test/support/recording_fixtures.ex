defmodule Wotex.Tracker.Service.RecordingFixtures do
  @moduledoc false
  import Bitwise
  alias Wotex.Tracker.{Catalogue, Model, Observation}
  alias Wotex.Tracker.Protocols.Teltonika.{TAT140, TAT140Import}
  alias Wotex.Tracker.Service
  alias Wotex.Tracker.Service.{Fixtures, Identifier}

  def service(options \\ []) do
    c = Fixtures.service(options)
    {:ok, profile} = TAT140.profile()
    {:ok, catalogue} = Catalogue.new([profile])

    path =
      Application.app_dir(
        :wotex_tracker,
        "priv/thing_models/cellular-asset-tracker-1.2.0.tm.json"
      )

    {:ok, document} = path |> File.read!() |> Wotex.JSON.decode()
    {:ok, model} = Model.new(document, profile.model)

    input = %{
      store: c.store,
      credentials: c.credentials,
      base_url: c.service.base_url,
      catalogue: catalogue,
      model: model,
      decoders: [{TAT140.revision(), {:records, &TAT140Import.run/2}}]
    }

    {:ok, configured} = Service.new(input)
    Map.merge(c, %{service: configured, configuration: input})
  end

  # Synthetic Codec 8E: GPS plus zero IO entries. No fixture clock is promoted
  # to trusted, and framing/CRC are independent of the production encoder/parser.
  def frame(points) do
    records =
      Enum.map_join(points, fn point ->
        timestamp = point.at
        longitude = round(Map.get(point, :longitude, 18.0595) * 10_000_000)
        latitude = round(Map.get(point, :latitude, 59.3193) * 10_000_000)
        satellites = if Map.get(point, :missing, false), do: 0, else: 9

        io =
          case Map.get(point, :battery_mv) do
            n when is_integer(n) ->
              <<0::16, 1::16, 0::16, 1::16, 67::16, n::16, 0::16, 0::16, 0::16>>

            nil ->
              <<0::16, 0::16, 0::16, 0::16, 0::16, 0::16, 0::16>>
          end

        <<timestamp::64, 0, longitude::signed-32, latitude::signed-32, 12::16, 90::16, satellites,
          12::16, io::binary>>
      end)

    data = <<0x8E, length(points), records::binary, length(points)>>

    crc = Enum.reduce(:binary.bin_to_list(data), 0, &crc_byte/2)

    <<0::32, byte_size(data)::32, data::binary, crc::32>>
  end

  defp crc_byte(byte, crc),
    do:
      Enum.reduce(1..8, bxor(crc, byte), fn _, n ->
        if band(n, 1) == 1, do: bxor(bsr(n, 1), 0xA001), else: bsr(n, 1)
      end)

  def submit(c, id, generation, points, options \\ []) do
    received = Keyword.get(options, :received, c.now + 60_000)

    {:ok, observation} =
      Observation.new(%{
        id: id,
        observed_at: received,
        ingress: "cellular",
        source: %{"adapter" => "teltonika-tcp", "device" => "synthetic-tracker"},
        addressing: %{
          "identity_digest" => Keyword.get(options, :source, String.duplicate("a", 64))
        },
        payload: {:bytes, frame(points)},
        radio: %{},
        transport: %{"codec" => 0x8E, "record_count" => length(points)},
        provenance: %{
          "protocol" => "teltonika-codec8-extended",
          "configured_profile" => TAT140.configured_profile(),
          "identity_assurance" => "configured-routing-identifier",
          "kind" => "synthetic-test"
        }
      })

    {:ok, document} = Observation.to_map(observation)

    Service.submit(
      c.service,
      Keyword.get(options, :token, c.admin),
      c.scope,
      Keyword.get(options, :operation, Identifier.uuid()),
      %{"observation" => document, "expected_generation" => generation},
      Keyword.get(options, :now, c.now)
    )
  end

  def enroll(c, observation, generation) do
    Service.enroll(
      c.service,
      c.admin,
      c.scope,
      Identifier.uuid(),
      %{
        "observation_id" => observation,
        "title" => "Synthetic tracker",
        "owner_confirmed" => true,
        "expected_generation" => generation
      },
      c.now
    )
  end

  def associate(c, thing, observation, generation) do
    Service.associate(
      c.service,
      c.admin,
      c.scope,
      Identifier.uuid(),
      %{
        "thing_id" => thing,
        "observation_id" => observation,
        "owner_confirmed" => true,
        "expected_generation" => generation
      },
      c.now
    )
  end
end
