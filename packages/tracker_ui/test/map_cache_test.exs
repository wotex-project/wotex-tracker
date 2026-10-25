defmodule Wotex.Tracker.UI.MapCacheTest do
  use ExUnit.Case, async: true
  alias Wotex.Tracker.UI.{MapAssetsController, MapCache}

  test "map resources persist across restart and clearing does not remove the quota" do
    directory = Path.expand("_build/test/map-cache-#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf!(directory) end)
    cache = start_supervised!({MapCache, directory: directory})
    assert :miss = MapCache.get(cache, "/planet")
    assert :ok = MapCache.put(cache, "/planet", "public-cartography")
    assert :ok = MapCache.manage(cache, 50)
    assert {:ok, %{"bytes" => 18, "resources" => 1, "limit_mb" => 50}} = MapCache.status(cache)
    stop_supervised!(MapCache)
    cache = start_supervised!({MapCache, directory: directory})
    assert {:ok, "public-cartography", :fresh} = MapCache.get(cache, "/planet")
    assert :ok = MapCache.manage(cache, "clear")
    assert {:ok, %{"bytes" => 0, "resources" => 0, "limit_mb" => 50}} = MapCache.status(cache)
    assert {:error, :invalid_request} = MapCache.manage(cache, 999_999)
  end

  test "the provider boundary rejects arbitrary paths and cache entries have a finite body limit" do
    assert MapAssetsController.allowed?("/planet")
    assert MapAssetsController.allowed?("/planet/20261018_080001_pt/14/101/102.pbf")
    assert MapAssetsController.allowed?("/fonts/Noto Sans Regular/0-255.pbf")

    for path <- [
          "https://example.com/planet",
          "/../../secret",
          "/planet?key=secret",
          "/fonts/Other/0-255.pbf",
          "/planet/20261018_080001_pt/99/1/2.pbf"
        ],
        do: refute(MapAssetsController.allowed?(path))

    directory = Path.expand("_build/test/map-cache-#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf!(directory) end)
    cache = start_supervised!({MapCache, directory: directory})
    assert {:error, :cache_limit} = MapCache.put(cache, "/planet", :binary.copy(<<0>>, 4_000_001))
  end

  test "automatic eviction bounds disk use and an old map remains available after restart" do
    directory = Path.expand("_build/test/map-cache-#{System.unique_integer([:positive])}")
    on_exit(fn -> File.rm_rf!(directory) end)
    File.mkdir_p!(directory)
    File.write!(Path.join(directory, "limit"), "invalid")
    cache = start_supervised!({MapCache, directory: directory})
    assert {:ok, %{"limit_mb" => 250}} = MapCache.status(cache)
    :ok = MapCache.manage(cache, 50)
    bytes = :binary.copy(<<0>>, 2_000_000)
    for n <- 1..26, do: assert(:ok == MapCache.put(cache, "/tile/#{n}", bytes))
    assert {:ok, %{"bytes" => 50_000_000, "resources" => 25}} = MapCache.status(cache)
    :ok = MapCache.put(cache, "/planet", "cached source")
    for path <- Path.wildcard(Path.join(directory, "*.map")), do: File.touch!(path, 1)
    assert {:ok, "cached source", :stale} = MapCache.get(cache, "/planet")
    File.write!(Path.join(directory, "unrelated"), "preserved")
    :ok = MapCache.manage(cache, "clear")
    assert File.read!(Path.join(directory, "unrelated")) == "preserved"
  end
end
