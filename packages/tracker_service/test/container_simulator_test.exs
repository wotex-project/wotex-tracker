Code.require_file("../../../scripts/simulator/container.exs", __DIR__)
Code.require_file("../../../scripts/simulator/harness.exs", __DIR__)

defmodule Wotex.Tracker.Service.ContainerSimulatorTest do
  use ExUnit.Case, async: false
  alias Wotex.Tracker.Service.Fixtures
  alias Wotex.Tracker.Simulator.{Container, Harness}
  @moduletag :container
  @moduletag timeout: 180_000

  test "a container tracker drives real ingress, live state, protection and durable routes" do
    container = Container.start()
    on_exit(fn -> Container.stop(container) end)
    directory = Fixtures.directory()
    h = Harness.start(container, directory)
    on_exit(fn -> Harness.close(h) end)
    h = Harness.bootstrap(h)
    assert Harness.state(h)["positions"] |> hd() |> get_in(["latitude", "value"]) == 59.319232

    assert %{"outcome" => "acknowledged", "record_count" => 3} = Harness.emit(h, 1, "fragmented")
    before_duplicate = Harness.generation(h)
    assert %{"outcome" => "acknowledged"} = Harness.emit(h, 1, "duplicate")
    assert Harness.generation(h) == before_duplicate
    assert %{"outcome" => "frame_rejected"} = Harness.emit(h, 2, "invalid_crc")
    assert %{"outcome" => "login_rejected"} = Harness.emit(h, 2, "unknown_imei")
    assert %{"outcome" => "interrupted_before_frame"} = Harness.emit(h, 2, "partial")
    assert Harness.generation(h) == before_duplicate

    Harness.emit(h, 2)
    assert Harness.state(h)["positions"] == []
    Harness.emit(h, 3)

    assert get_in(h |> Harness.state() |> Map.fetch!("positions") |> hd(), ["latitude", "value"]) ==
             59.3166

    Harness.emit(h, 4)
    measurements = Harness.state(h)["measurements"]

    assert Enum.any?(
             measurements,
             &(&1["kind"] == "batteryVoltage" and &1["value"]["value"] == 2.2)
           )

    alerts = Harness.api(h, "/alerts")["items"]
    assert Enum.any?(alerts, &(get_in(&1, ["value", "event", "kind"]) == "battery.low"))
    Harness.emit(h, 5)
    recovered = Harness.state(h)
    assert get_in(hd(recovered["positions"]), ["latitude", "value"]) == 59.3159

    assert Enum.any?(
             recovered["measurements"],
             &(&1["kind"] == "batteryVoltage" and &1["value"]["value"] == 3.0)
           )

    page = Harness.api(h, "/routes/pages", Harness.history(h))
    assert length(page["records"]) == 2
    assert is_binary(page["cursor"])
    complete = Harness.api(h, "/routes/export", Harness.history(h))
    assert complete["coverage"] == "complete_for_window"
    assert complete["continuity"] == "complete_window"
    assert length(complete["records"]) == 10
    assert complete["route"]["point_count"] == 9
    assert length(complete["route"]["segments"]) == 2
    refute Map.has_key?(complete, "cursor")
    assert Enum.count(complete["records"], &(&1["fix_clock"] == "untrusted")) == 9
    assert Enum.count(complete["records"], &(&1["fix_clock"] == "unknown")) == 1

    trusted =
      Harness.api(
        h,
        "/routes/export",
        Map.merge(Harness.history(h), %{
          "event_time" => "trusted_fix",
          "to_at" => System.system_time(:millisecond) + 60_000
        })
      )

    assert trusted["route"]["point_count"] == 0
    assert trusted["route"]["rejected_count"] == 9

    generation = Harness.generation(h)
    current = Harness.state(h)
    h = Harness.restart(h)
    on_exit(fn -> Harness.close(h) end)
    assert Harness.state(h) == current
    assert Harness.emit(h, 5)["outcome"] == "acknowledged"
    assert Harness.generation(h) == generation
    assert Harness.api(h, "/routes/export", Harness.history(h)) == complete
    receipt(container, complete)
    assert Container.stop(container) == :ok
    assert {_, 1} = System.cmd("docker", ["inspect", container.name], stderr_to_stdout: true)

    IO.puts(
      "CONTAINER_SIMULATOR_PASS reports=10 points=9 segments=2 restart=true duplicate=true protection=true"
    )
  end

  test "the disposable peer is removed when its owning stdin closes" do
    container = Container.start()
    on_exit(fn -> Container.stop(container) end)
    Port.close(container.owner)
    assert removed?(container.name, 50)
  end

  defp removed?(_name, 0), do: false

  defp removed?(name, attempts) do
    case System.cmd("docker", ["inspect", name], stderr_to_stdout: true) do
      {_, 1} ->
        true

      _ ->
        Process.sleep(100)
        removed?(name, attempts - 1)
    end
  end

  defp receipt(container, complete) do
    {image, 0} =
      System.cmd("docker", ["image", "inspect", container.image, "--format", "{{.Id}}"])

    path = Path.expand("../../../_build/test/tracker-container-simulator.json", __DIR__)
    File.mkdir_p!(Path.dirname(path))

    File.write!(
      path,
      JSON.encode!(%{
        schema: "wtr.container-simulator-evidence.v1",
        evidence_class: "simulator",
        executed_at: DateTime.to_iso8601(DateTime.utc_now()),
        host: :os.type() |> elem(1),
        image: container.image,
        image_id: String.trim(image),
        reports: length(complete["records"]),
        positions: complete["route"]["point_count"],
        segments: length(complete["route"]["segments"]),
        restart: true,
        duplicate_retransmission: true,
        malformed_rejection: true,
        battery_alert: true,
        clock_trust_preserved: true,
        complete_export: true,
        physical_qualification: false
      }) <> "\n"
    )
  end
end
