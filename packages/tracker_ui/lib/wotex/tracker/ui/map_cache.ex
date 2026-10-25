defmodule Wotex.Tracker.UI.MapCache do
  @moduledoc "Bounded host-owned disk cache for public cartography, independent of browser storage."
  use GenServer
  @limits [50, 100, 250, 500]

  def start_link(options),
    do: GenServer.start_link(__MODULE__, options, Keyword.take(options, [:name]))

  def get(server, path), do: GenServer.call(server, {:get, key(path)})
  def put(server, path, bytes), do: GenServer.call(server, {:put, key(path), bytes})
  def status(server), do: GenServer.call(server, :status)
  def manage(server, action), do: GenServer.call(server, {:manage, action})

  @impl true
  def init(options) do
    directory = Keyword.fetch!(options, :directory)

    with true <- Path.type(directory) == :absolute,
         :ok <- File.mkdir_p(directory),
         {:ok, %{type: :directory}} <- File.lstat(directory),
         :ok <- File.chmod(directory, 0o700) do
      limit = read_limit(directory)

      state = %{directory: directory, limit: limit * 1_000_000}
      prune(state)
      {:ok, state}
    else
      _ -> {:stop, :invalid_map_cache}
    end
  end

  @impl true
  def handle_call({:get, key}, _, state) do
    path = Path.join(state.directory, key)

    result =
      with {:ok, %{type: :regular, size: size, mtime: at}} when size <= 4_000_000 <-
             File.lstat(path, time: :posix),
           {:ok, bytes} <- File.read(path) do
        # An immutable dated tile or glyph remains usable offline. The TileJSON
        # pointer is refreshed daily online, with the cached version as fallback.
        {:ok, bytes, if(System.system_time(:second) - at <= 86_400, do: :fresh, else: :stale)}
      else
        _ -> :miss
      end

    {:reply, result, state}
  end

  def handle_call({:put, key, bytes}, _, state)
      when is_binary(bytes) and byte_size(bytes) <= 4_000_000 do
    path = Path.join(state.directory, key)
    temporary = path <> "." <> Base.encode16(:crypto.strong_rand_bytes(8)) <> ".tmp"

    result =
      with :ok <- File.write(temporary, bytes, [:binary, :sync, :exclusive]),
           :ok <- File.chmod(temporary, 0o600),
           :ok <- File.rename(temporary, path),
           do: prune(state, path)

    File.rm(temporary)
    {:reply, result, state}
  end

  def handle_call({:put, _, _}, _, state), do: {:reply, {:error, :cache_limit}, state}

  def handle_call(:status, _, state) do
    entries = entries(state)

    {:reply,
     {:ok,
      %{
        "bytes" => Enum.sum(Enum.map(entries, & &1.size)),
        "resources" => length(entries),
        "limit_mb" => div(state.limit, 1_000_000),
        "policy" => "automatic_viewed_areas"
      }}, state}
  end

  def handle_call({:manage, "clear"}, _, state) do
    Enum.each(entries(state), &File.rm(&1.path))
    {:reply, :ok, state}
  end

  def handle_call({:manage, limit}, _, state) when limit in @limits do
    case File.write(Path.join(state.directory, "limit"), Integer.to_string(limit), [:sync]) do
      :ok ->
        next = %{state | limit: limit * 1_000_000}
        prune(next)
        {:reply, :ok, next}

      error ->
        {:reply, error, state}
    end
  end

  def handle_call({:manage, _}, _, state), do: {:reply, {:error, :invalid_request}, state}

  defp key(path), do: Base.encode16(:crypto.hash(:sha256, path), case: :lower) <> ".map"

  defp read_limit(directory) do
    with {:ok, value} <- File.read(Path.join(directory, "limit")),
         {n, ""} when n in @limits <- Integer.parse(value),
         do: n,
         else: (_ -> 250)
  end

  defp entries(state) do
    case File.ls(state.directory) do
      {:ok, names} ->
        Enum.flat_map(names, &entry(state.directory, &1))

      _ ->
        []
    end
  end

  defp entry(directory, name) do
    path = Path.join(directory, name)

    with true <- Regex.match?(~r/\A[0-9a-f]{64}\.map\z/, name),
         {:ok, %{type: :regular, size: size, mtime: at}} <- File.lstat(path, time: :posix) do
      [%{path: path, size: size, at: at}]
    else
      _ -> []
    end
  end

  defp prune(state, keep \\ nil) do
    entries = entries(state)

    _ =
      Enum.reduce(
        Enum.sort_by(entries, &{if(&1.path == keep, do: 1, else: 0), &1.at, &1.path}),
        {Enum.sum(Enum.map(entries, & &1.size)), length(entries)},
        fn entry, {total, count} ->
          if total > state.limit or count > 10_000 do
            File.rm(entry.path)
            {total - entry.size, count - 1}
          else
            {total, count}
          end
        end
      )

    :ok
  end
end
