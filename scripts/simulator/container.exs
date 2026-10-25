defmodule Wotex.Tracker.Simulator.Container do
  @moduledoc false
  @directory __DIR__

  def start do
    digest =
      for file <- ~w(Dockerfile peer.exs), into: "", do: File.read!(Path.join(@directory, file))

    tag =
      "wotex-tracker-simulator:" <>
        binary_part(Base.encode16(:crypto.hash(:sha256, digest), case: :lower), 0, 16)

    command!(~w(build --quiet --tag) ++ [tag, @directory])
    name = "wotex-tracker-simulator-" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
    host = host()

    arguments =
      ~w(run --rm --interactive --name) ++
        [name] ++
        host.arguments ++
        ~w(--read-only --tmpfs /tmp:rw,nosuid,noexec,size=16m --cap-drop ALL --security-opt no-new-privileges --pids-limit 64 --memory 256m --cpus 1) ++
        [tag]

    port =
      Port.open({:spawn_executable, System.find_executable("docker")}, [
        :binary,
        :exit_status,
        :stderr_to_stdout,
        args: arguments
      ])

    try do
      ready(port, System.monotonic_time(:millisecond) + 30_000, "")
      %{name: name, owner: port, image: tag, bind_ip: host.ip}
    rescue
      error ->
        stop(%{name: name, owner: port})
        reraise error, __STACKTRACE__
    end
  end

  defp ready(port, deadline, buffer) do
    receive do
      {^port, {:data, bytes}} ->
        buffer = buffer <> bytes

        cond do
          byte_size(buffer) > 16_384 -> raise("Simulator startup output exceeded its bound")
          String.contains?(buffer, "TRACKER_SIMULATOR_READY") -> :ok
          true -> ready(port, deadline, buffer)
        end

      {^port, {:exit_status, code}} ->
        raise("Simulator exited during startup: #{code}")
    after
      max(0, deadline - System.monotonic_time(:millisecond)) ->
        raise("Simulator readiness deadline exceeded")
    end
  end

  def send(container, port, step, start, mode \\ "normal") do
    command!([
      "exec",
      container.name,
      "elixir",
      "/simulator/peer.exs",
      "host.docker.internal",
      to_string(port),
      to_string(step),
      to_string(start),
      mode
    ])
    |> :json.decode()
  end

  def stop(container) do
    System.cmd("docker", ["rm", "--force", container.name], stderr_to_stdout: true)
    if Port.info(container.owner), do: Port.close(container.owner)
    :ok
  end

  defp host do
    case :os.type() do
      {:unix, :darwin} ->
        %{ip: {127, 0, 0, 1}, arguments: []}

      {:unix, :linux} ->
        gateway =
          command!(~w(network inspect bridge --format) ++ ["{{(index .IPAM.Config 0).Gateway}}"])

        {:ok, ip} = :inet.parse_strict_address(String.to_charlist(String.trim(gateway)))
        %{ip: ip, arguments: ["--add-host", "host.docker.internal:host-gateway"]}

      _ ->
        raise("Container simulator supports Docker on Linux and macOS")
    end
  end

  defp command!(arguments) do
    case System.cmd("docker", arguments, stderr_to_stdout: true) do
      {output, 0} ->
        String.trim(output)

      {output, code} ->
        raise("Simulator Docker command failed (#{code}): " <> String.slice(output, 0, 4000))
    end
  end
end
