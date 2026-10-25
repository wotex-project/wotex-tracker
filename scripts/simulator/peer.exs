defmodule Wotex.Tracker.Simulator.Peer do
  @moduledoc false
  import Bitwise

  # Independent synthetic wire producer. No Tracker module, decoder or fixture
  # is loaded into this container, including for CRC and record construction.
  @imei "123456789012345"
  @route [
    {59.319232, 18.056722},
    {59.319232, 18.058000},
    {59.319232, 18.059000},
    {59.318100, 18.059000},
    {59.317800, 18.059000},
    {59.317400, 18.059000},
    {59.317000, 18.059000},
    {59.316600, 18.059000},
    {59.316200, 18.059000},
    {59.315900, 18.059000}
  ]

  def main([]) do
    IO.puts("TRACKER_SIMULATOR_READY")
    # EOF terminates the container if its owning Docker client disappears.
    Stream.repeatedly(fn -> IO.read(:stdio, :line) end)
    |> Enum.take_while(&(&1 != :eof))
  end

  def main([host, port, step, started, mode]) do
    port = String.to_integer(port)
    step = String.to_integer(step)
    started = String.to_integer(started)
    true = port in 1..65_535 and step in 0..365 and started > 0
    true = mode in ~w(normal fragmented duplicate invalid_crc unknown_imei partial)
    points = reports(step, started)
    frame = frame(points)

    {:ok, socket} =
      :gen_tcp.connect(String.to_charlist(host), port, [:binary, active: false], 5000)

    try do
      imei = if mode == "unknown_imei", do: "123456789012346", else: @imei
      send_bytes(socket, <<15::16, imei::binary>>, mode)
      {:ok, login} = :gen_tcp.recv(socket, 1, 5000)
      result = exchange(socket, login, frame, length(points), mode)

      IO.puts(
        :json.encode(%{
          evidence_class: "simulator",
          step: step,
          outcome: result,
          record_count: length(points),
          frame_sha256: Base.encode16(:crypto.hash(:sha256, frame), case: :lower)
        })
      )
    after
      :gen_tcp.close(socket)
    end
  end

  defp exchange(_socket, <<0>>, _frame, _count, "unknown_imei"), do: "login_rejected"

  defp exchange(socket, <<1>>, frame, count, mode) do
    case mode do
      "invalid_crc" ->
        size = byte_size(frame) - 1
        <<prefix::binary-size(^size), last>> = frame
        :ok = :gen_tcp.send(socket, <<prefix::binary, bxor(last, 1)>>)
        {:error, :closed} = :gen_tcp.recv(socket, 4, 5000)
        "frame_rejected"

      "partial" ->
        :ok = :gen_tcp.send(socket, binary_part(frame, 0, 20))
        "interrupted_before_frame"

      _ ->
        send_bytes(socket, frame, mode)
        {:ok, <<^count::32>>} = :gen_tcp.recv(socket, 4, 5000)

        if mode == "duplicate" do
          :ok = :gen_tcp.send(socket, frame)
          {:ok, <<^count::32>>} = :gen_tcp.recv(socket, 4, 5000)
        end

        "acknowledged"
    end
  end

  defp send_bytes(socket, bytes, "fragmented") do
    for <<byte <- bytes>> do
      :ok = :gen_tcp.send(socket, <<byte>>)
      Process.sleep(1)
    end
  end

  defp send_bytes(socket, bytes, _), do: :ok = :gen_tcp.send(socket, bytes)

  defp reports(0, start), do: [point(0, start, 0, 3200)]
  defp reports(1, start), do: Enum.map(1..3, &point(&1, start, &1 * 60_000, 3100))
  defp reports(2, start), do: [Map.put(point(4, start, 240_000, 3000), :missing, true)]
  defp reports(3, start), do: Enum.map(5..7, &point(&1, start, (&1 + 30) * 60_000, 2900))
  defp reports(4, start), do: [point(8, start, 38 * 60_000, 2200)]
  defp reports(5, start), do: [point(9, start, 39 * 60_000, 3000)]

  defp reports(step, now),
    do: [
      point(rem(step - 6, length(@route)), now, 0, if(rem(step, 20) > 15, do: 2200, else: 3100))
    ]

  defp point(index, start, offset, battery) do
    {latitude, longitude} = Enum.at(@route, index)

    %{
      at: start + offset,
      latitude: latitude,
      longitude: longitude,
      battery: battery,
      motion: index != 0
    }
  end

  defp frame(points) do
    records =
      Enum.map_join(points, fn point ->
        latitude = round(point.latitude * 10_000_000)
        longitude = round(point.longitude * 10_000_000)
        satellites = if Map.get(point, :missing, false), do: 0, else: 9
        motion = if point.motion, do: 1, else: 0

        io =
          <<0::16, 2::16, 1::16, 240::16, motion, 1::16, 67::16, point.battery::16, 0::16, 0::16,
            0::16>>

        <<point.at::64, 0, longitude::signed-32, latitude::signed-32, 12::16, 90::16, satellites,
          12::16, io::binary>>
      end)

    data = <<0x8E, length(points), records::binary, length(points)>>

    crc = Enum.reduce(:binary.bin_to_list(data), 0, &crc_byte/2)

    <<0::32, byte_size(data)::32, data::binary, crc::32>>
  end

  defp crc_byte(byte, crc) do
    Enum.reduce(1..8, bxor(crc, byte), fn _, n ->
      if band(n, 1) == 1, do: bxor(bsr(n, 1), 0xA001), else: bsr(n, 1)
    end)
  end
end

Wotex.Tracker.Simulator.Peer.main(System.argv())
