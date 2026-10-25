<script lang="ts">
  import { untrack } from "svelte"
  import type { Map as LibreMap, StyleSpecification } from "maplibre-gl"
  import workerUrl from "maplibre-gl/dist/maplibre-gl-worker.mjs?worker&url"
  import "maplibre-gl/dist/maplibre-gl.css"
  import styleDocument from "$lib/workspace/cartography-style.json"
  import Button from "$lib/primitives/button/button.svelte"
  import SelectControl from "$lib/primitives/select/select-control.svelte"
  import { assetPath, basemapCamera, type Bounds } from "$lib/workspace/basemap.ts"

  let { bounds, camera, scale, offset, vertical, fallback, projectionAvailable, onvisible }: {
    bounds: Bounds; camera: { x: number; y: number; zoom: number }; scale: number; offset: number; vertical: number
    fallback: boolean; projectionAvailable: boolean; onvisible: (visible: boolean) => void
  } = $props()
  let container: HTMLDivElement
  let map = $state.raw<LibreMap | null>(null)
  let manager = $state(false), ready = $state(false), status = $state("")
  let cache = $state<{ bytes: number; resources: number; limit_mb: number; can_manage: boolean } | null>(null)
  let limit = $state("250"), pending = $state(false), confirmClear = $state(false)
  const visible = $derived(ready)
  const target = $derived(basemapCamera(bounds, camera, scale, offset, vertical))
  $effect(() => { onvisible(visible) })
  let lastPalette = ""

  const palette = () => {
    if (!map?.isStyleLoaded()) return
    const colors = getComputedStyle(container.closest(".tracker-workspace") || container)
    const color = (name: string) => colors.getPropertyValue(name).trim()
    const signature = color("--map-land") + color("--map-label")
    if (signature === lastPalette) return
    lastPalette = signature
    for (const layer of map.getStyle().layers) {
      const id = layer.id
      if (layer.type === "background") map.setPaintProperty(id, "background-color", color("--map-land"))
      if (layer.type === "fill") {
        map.setPaintProperty(id, "fill-color", color(id.includes("water") ? "--map-water" : id.includes("building") ? "--map-building" : /park|wood|landcover/.test(id) ? "--map-park" : "--map-land"))
        if (id.includes("building")) map.setPaintProperty(id, "fill-outline-color", color("--map-building-edge"))
      }
      if (layer.type === "line") map.setPaintProperty(id, "line-color", color(id.includes("water") ? "--map-water" : /casing|rail/.test(id) ? "--map-road-edge" : "--map-road"))
      if (layer.type === "symbol") {
        map.setPaintProperty(id, "text-color", color("--map-label"))
        map.setPaintProperty(id, "text-halo-color", color("--map-land"))
      }
    }
  }

  $effect(() => {
    let cancelled = false, cleanup = () => {}
    const start = async () => {
    try {
    const { Map, setWorkerUrl } = await import("maplibre-gl")
    if (cancelled) return
    setWorkerUrl(workerUrl)
    const current = new Map({ container, interactive: false, attributionControl: false,
      center: untrack(() => target.center), zoom: untrack(() => target.zoom),
      style: { version: 8, sources: {}, layers: [] }, renderWorldCopies: true })
    map = current
    current.on("style.load", () => { lastPalette = ""; palette() })
    current.on("error", () => { status = ready ? "Some map detail is unavailable · showing loaded coverage" : fallback ? "Using bundled offline map · world coverage unavailable" : "Map coverage unavailable here · reconnect to load this area" })
    current.on("idle", () => { if (current.getSource("openmaptiles") && current.areTilesLoaded()) { palette(); ready = true; status = "Map ready · viewed areas are cached automatically" } })
    const observer = new MutationObserver(palette)
    const workspace = container.closest(".tracker-workspace")
    if (workspace) observer.observe(workspace, { attributes: true, attributeFilter: ["data-wotex-theme"] })
    const media = matchMedia("(prefers-color-scheme: dark)")
    media.addEventListener("change", palette)
    const resize = new ResizeObserver(() => current.resize())
    resize.observe(container)
    cleanup = () => { observer.disconnect(); resize.disconnect(); media.removeEventListener("change", palette); current.remove(); map = null }
    } catch { status = fallback ? "Using bundled offline map" : "World map renderer unavailable" }
    }
    untrack(() => { void start() })
    return () => { cancelled = true; cleanup() }
  })

  const load = async () => {
    if (!map) return
    const owner = map
    try {
      const response = await fetch("/map-assets/planet", { credentials: "same-origin" })
      if (!response.ok) throw new Error("Map source unavailable")
      const source = await response.json()
      if (!Array.isArray(source.tiles) || source.tiles.length !== 1 || source.maxzoom !== 14 || source.minzoom !== 0) throw new Error("Invalid map source")
      const style = structuredClone(styleDocument) as unknown as StyleSpecification
      style.glyphs = location.origin + "/map-assets/fonts/{fontstack}/{range}.pbf"
      style.sources = { openmaptiles: { type: "vector", minzoom: 0, maxzoom: 14, tiles: source.tiles.map((url: string) => location.origin + assetPath(url)) } }
      if (map === owner) { owner.setStyle(style); status = "Loading world map…" }
    } catch { status = "Map coverage unavailable here · reconnect to load this area" }
  }
  $effect(() => { if (map) untrack(() => { void load() }) })
  $effect(() => {
    if (!map) return
    const center = map.getCenter()
    if (Math.abs(center.lng - target.center[0]) > 1e-10 || Math.abs(center.lat - target.center[1]) > 1e-10 || Math.abs(map.getZoom() - target.zoom) > 1e-10)
      map.jumpTo({ center: target.center, zoom: target.zoom })
  })

  const cacheStatus = async () => {
    try {
      const response = await fetch("/map-cache", { credentials: "same-origin", cache: "no-store" })
      if (!response.ok) throw new Error()
      cache = await response.json(); limit = String(cache!.limit_mb)
    } catch { cache = null }
  }
  const manage = async (action: string) => {
    pending = true
    try {
      const response = await fetch("/map-cache", { method: "POST", credentials: "same-origin",
        headers: { "content-type": "application/x-www-form-urlencoded", "x-csrf-token": document.querySelector<HTMLMetaElement>("meta[name=csrf-token]")?.content || "" }, body: new URLSearchParams({ action }) })
      if (!response.ok) throw new Error()
      cache = await response.json(); confirmClear = false
    } catch { status = "Map storage could not be changed · administrator access required" }
    finally { pending = false }
  }
</script>

<div bind:this={container} class="tracker-world-map" class:visible aria-hidden="true"></div>
<div class="tracker-map-library">
  <Button variant="secondary" onclick={() => { manager = !manager; if (manager) void cacheStatus() }}>Maps</Button>
  {#if manager}
    <section class="tracker-map-library-panel" aria-label="Map coverage and storage">
      <div class="map-library-heading"><strong>Map coverage</strong><Button variant="secondary" onclick={() => { manager = false }} aria-label="Close map settings">×</Button></div>
      <p>Maps load automatically wherever your tracker is. Viewed areas stay available offline while they remain in the app's cache.</p>
      <Button variant="secondary" onclick={() => { void load() }}>Refresh map coverage</Button>
      {#if cache}
        <p>{(cache.bytes / 1_000_000).toFixed(1)} MB used of {cache.limit_mb} MB</p>
        <label for="map-storage-limit">Map storage limit</label>
        <SelectControl id="map-storage-limit" value={limit} disabled={pending || !cache.can_manage} options={[50, 100, 250, 500].map(n => ({ value: String(n), label: `${n} MB` }))} onchange={value => { limit = value }} />
        <Button variant="secondary" disabled={pending || !cache.can_manage} onclick={() => { void manage(limit) }}>Save storage limit</Button>
        <p>Oldest cached resources are removed when the limit is reached. Areas you haven't viewed need an internet connection. The bundled map is always available.</p>
        {#if confirmClear}<p>Clear cached cartography? It will reload automatically online.</p><Button variant="danger" disabled={pending} onclick={() => { void manage("clear") }}>Clear map cache</Button><Button variant="secondary" onclick={() => { confirmClear = false }}>Cancel</Button>
        {:else}<Button variant="secondary" disabled={!cache.can_manage} onclick={() => { confirmClear = true }}>Clear cached maps…</Button>{/if}
      {:else}<p>Persistent map storage is unavailable on this host.</p>{/if}
    </section>
  {/if}
</div>
{#if visible || !fallback}<div class="tracker-world-map-status" role="status">{!projectionAvailable ? "Position is outside this map projection · read exact coordinates in the panel" : status || "Loading world map…"} · <a href="https://openfreemap.org" target="_blank" rel="noreferrer">OpenFreeMap</a> · <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noreferrer">© OpenStreetMap</a> / OpenMapTiles</div>{/if}
