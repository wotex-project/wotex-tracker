Code.require_file("../../../scripts/simulator/container.exs", __DIR__)
Code.require_file("../../../scripts/simulator/harness.exs", __DIR__)

defmodule Wotex.Tracker.Host.TrackerSimulator do
  @moduledoc false
  alias Wotex.Tracker.Host.{Browser, BrowserConfig}
  alias Wotex.Tracker.Service.HTTP.Server
  alias Wotex.Tracker.Simulator.{Container, Harness}
  alias Wotex.Tracker.UI.MapPack

  def main(arguments) do
    {options, [], []} =
      OptionParser.parse(arguments, strict: [reports: :integer, interval_ms: :integer])

    reports = Keyword.get(options, :reports, 300)
    interval = Keyword.get(options, :interval_ms, 2000)
    true = reports in 1..360 and interval in 500..30_000
    {:ok, _} = Application.ensure_all_started(:wotex_tracker_ui)
    container = Container.start()
    System.at_exit(fn _ -> Container.stop(container) end)
    directory = Path.expand("_build/tracker-simulator/" <> container.name)
    h = Harness.start(container, directory)

    System.at_exit(fn _ ->
      Harness.close(h)
      File.rm_rf(directory)
    end)

    h = Harness.bootstrap(h)

    {:ok, pack} =
      MapPack.new(
        Jason.decode!(
          File.read!(Application.app_dir(:wotex_tracker_ui, "priv/maps/stockholm-sodermalm.json"))
        )
      )

    port = available_port()
    origin = "http://127.0.0.1:#{port}"

    browser = %BrowserConfig{
      ip: {127, 0, 0, 1},
      port: port,
      public_origin: origin,
      exposure: :loopback,
      tls: nil,
      secret_key_base: Base.encode64(:crypto.strong_rand_bytes(64)),
      map_pack: pack,
      map_cache_directory: Path.join(directory, "map-cache")
    }

    provider = fn -> Server.context(h.server, h.config) end
    {:ok, _browser} = Browser.start_link({browser, provider, fn -> {:ok, h.server} end})

    IO.puts(
      "\nTRACKER_SIMULATOR_URL=#{origin}\nTRACKER_SIMULATOR_SCOPE=#{h.scope}\nTRACKER_SIMULATOR_TOKEN=#{h.token}"
    )

    IO.puts("TRACKER_SIMULATOR_CONTAINER=#{container.name}\nTRACKER_SIMULATOR_READY=1")

    IO.puts(
      "Synthetic TAT140 reports · #{reports} live reports at #{interval} ms · Ctrl+C to stop"
    )

    for step <- 1..5 do
      Harness.emit(h, step)
      Process.sleep(interval)
    end

    for step <- 6..(reports + 5) do
      Harness.emit(h, step, "normal", System.system_time(:millisecond))
      Process.sleep(interval)
    end

    IO.puts("Finite route complete; service and browser remain available until stopped.")

    receive do
      :stop -> :ok
    end
  end

  defp available_port do
    {:ok, socket} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])
    {:ok, {_, port}} = :inet.sockname(socket)
    :gen_tcp.close(socket)
    port
  end
end

Wotex.Tracker.Host.TrackerSimulator.main(System.argv())
