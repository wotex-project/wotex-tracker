<script lang="ts">
  import { untrack } from "svelte"
  import Button from "$lib/primitives/button/button.svelte"
  import SelectControl from "$lib/primitives/select/select-control.svelte"
  import WorldMap from "$lib/workspace/world-map.svelte"
  import { createPlayback, tickPlayback, playPlayback, pausePlayback, selectPlayback, speedPlayback, continuePlayback, restartPlayback, nextDelay, playbackPosition } from "$lib/workspace/playback.ts"
  import type { Boundary, Scene } from "$lib/workspace/protocol.ts"
  import { draggedRadius, geographicPoint, protectionPoints, mapScale, layoutLabels, zoomCamera } from "$lib/workspace/protocol.ts"

  let { scene, connected, valid, onselect, onzone, onreview }: {
    scene: Scene; connected: boolean; valid: boolean; onselect: (asset: string) => void
    onzone: (zone: { latitude: number; longitude: number; radius: number }) => void
    onreview: (report: { id: string; cause: "selection" | "playback" | "pause" }) => void
  } = $props()

  let camera = $state({ x: 0, y: 0, zoom: 1 })
  let worldVisible = $state(false)
  let drag = $state<{ x: number; y: number; startX: number; startY: number } | null>(null)
  let moved = false
  let svg: SVGSVGElement
  let geography: SVGGElement
  let surfaceScale = $state(1)
  let surfaceWidth = $state(1440)
  let surfaceHeight = $state(900)
  const dockBelow = $derived(!!scene.review && surfaceWidth < 1040)
  const mapOffset = $derived(!dockBelow && surfaceWidth > 600 ? -230 / surfaceScale : 0)
  const mapVerticalOffset = $derived(dockBelow ? -65 / surfaceScale : 0)
  const scale = $derived(mapScale(scene.bounds, camera.zoom, surfaceScale))
  const markerScale = $derived(1 / (surfaceScale * camera.zoom))
  const labels = $derived(layoutLabels(scene.labels.filter((label) => camera.zoom >= 0.8 || label.class !== "street"), surfaceScale * camera.zoom))
  $effect(() => {
    const observer = new ResizeObserver(([entry]) => {
      surfaceWidth = entry.contentRect.width
      surfaceHeight = entry.contentRect.height
      surfaceScale = Math.max(0.001, entry.contentRect.width / 1440, entry.contentRect.height / 900)
    })
    observer.observe(svg)
    return () => observer.disconnect()
  })
  let reportIndex = $state(0)
  let playback = $state(createPlayback([]))
  let follow = $state(true)
  let reducedMotion = $state(false)
  let pageIdentity = "", lastCommand = -1, lastServerSelection: string | null = null
  let pendingSelections: string[] = []
  let placing = $state(false)
  let radiusDrag = false
  let zone = $state<Boundary | null>(null)
  const editable = $derived(scene.mode === "protect" && (!zone || zone.state === "draft"))
  const reports = $derived(scene.route.flatMap((segment) => segment.points.map((point) => ({ ...point, segment: segment.id }))))
  const boundary = $derived(zone ? protectionPoints(zone, scene.bounds) : [])
  const points = $derived(reports.filter(p => typeof p.at_ms === "number").map(p => ({ id: p.id, segment: p.segment, at_ms: p.at_ms!, x: p.x, y: p.y })))
  const selected = $derived(scene.review ? reports[playback.index] : reports[Math.min(reportIndex, reports.length - 1)])
  const pose = $derived(scene.review ? playbackPosition(playback, points, reducedMotion) : selected)
  const replayTime = $derived(scene.review && pose && "at_ms" in pose && typeof pose.at_ms === "number" ? new Date(pose.at_ms).toISOString().slice(11, 19) : selected?.at.split(" ")[1])
  const pageIdentityKey = $derived(scene.review?.identity)
  const playing = $derived(!!scene.review && playback.status === "playing" && connected && valid)
  const delay = $derived(nextDelay(playback, points))
  const nextGap = $derived(scene.review?.gaps.find(g => g.before === reports[playback.index + 1]?.id))
  const labelBelow = $derived(!!pose && ((pose.y - 450) * camera.zoom + 450 + camera.y + mapVerticalOffset) * surfaceScale + (surfaceHeight - 900 * surfaceScale) / 2 < 100)
  $effect(() => { zone = scene.boundary; placing = false })
  $effect(() => {
    const media = matchMedia("(prefers-reduced-motion: reduce)")
    const changed = () => { reducedMotion = media.matches }
    changed(); media.addEventListener("change", changed)
    return () => media.removeEventListener("change", changed)
  })

  const centreReport = (point: { x: number; y: number } | null | undefined = selected) => {
    if (point) camera = { ...camera, x: (720 - point.x) * camera.zoom, y: (450 - point.y) * camera.zoom }
  }
  const fitSegment = (segment: string) => {
    const line = scene.route.find(s => s.id === segment)
    if (!line) return
    fitReports(line.points)
  }
  const fitReports = (values: Scene["route"][number]["points"]) => {
    if (!values.length) return
    const xs = values.map(p => p.x), ys = values.map(p => p.y)
    const width = Math.max(...xs) - Math.min(...xs), height = Math.max(...ys) - Math.min(...ys)
    const available = Math.max(100, (!dockBelow && surfaceWidth > 600 ? surfaceWidth - 520 : surfaceWidth - 32) / surfaceScale)
    const vertical = Math.max(100, (svg.clientHeight - 170) / surfaceScale)
    const zoom = Math.max(.5, Math.min(16, available / (width + 100 / surfaceScale), vertical / (height + 100 / surfaceScale)))
    camera = { zoom, x: (720 - (Math.max(...xs) + Math.min(...xs)) / 2) * zoom, y: (450 - (Math.max(...ys) + Math.min(...ys)) / 2) * zoom }
  }

  $effect(() => {
    const width = surfaceWidth, scale = surfaceScale, identity = pageIdentityKey
    if (width && scale && identity) untrack(() => fitReports(reports))
  })

  $effect(() => {
    const review = scene.review, current = points
    untrack(() => {
      if (!review) { playback = createPlayback([]); pageIdentity = ""; lastCommand = -1; pendingSelections = []; return }
      if (review.identity !== pageIdentity) {
        pageIdentity = review.identity; lastCommand = -1; pendingSelections = []
        playback = createPlayback(current, review.selected); camera = { x: 0, y: 0, zoom: 1 }; follow = true
      }
      if (review.command.id !== lastCommand) {
        lastCommand = review.command.id; pendingSelections = []
        const index = current.findIndex(p => p.id === review.selected)
        playback = index !== playback.index || review.command.fit ? selectPlayback(playback, current, index) : pausePlayback(playback, current, performance.now())
        if (review.command.fit && selected) { if (review.view === "segment") fitSegment(selected.segment); else centreReport() }
        if (review.command.type === "play" && connected) playback = playPlayback(playback, current, performance.now())
      } else if (review.selected !== lastServerSelection) {
        const acknowledged = pendingSelections.indexOf(review.selected ?? "")
        if (acknowledged >= 0) pendingSelections.splice(0, acknowledged + 1)
        else if (review.selected !== selected?.id) playback = selectPlayback(playback, current, current.findIndex(p => p.id === review.selected))
      }
      lastServerSelection = review.selected
    })
  })

  const publish = (cause: "selection" | "playback" | "pause") => {
    const point = reports[playback.index]
    if (!point || !connected) return
    pendingSelections.push(point.id)
    if (pendingSelections.length > 128) pendingSelections.shift()
    onreview({ id: point.id, cause })
  }
  $effect(() => {
    if (!playing) return
    let alive = true, frameId = 0, lastPublishedAt = -Infinity
    const frame = (now: number) => {
      if (!alive) return
      const previous = playback.index
      playback = tickPlayback(playback, points, now)
      const location = playbackPosition(playback, points, reducedMotion)
      if (follow && location) {
        camera.x = (720 - location.x) * camera.zoom
        camera.y = (450 - location.y) * camera.zoom
      }
      if (playback.index !== previous && (now - lastPublishedAt >= 250 || playback.status !== "playing")) {
        lastPublishedAt = now
        publish("playback")
      }
      if (playback.status === "playing") frameId = requestAnimationFrame(frame)
    }
    frameId = requestAnimationFrame(frame)
    return () => { alive = false; cancelAnimationFrame(frameId) }
  })

  const pause = () => { playback = pausePlayback(playback, points, performance.now()); publish("pause") }
  const visibility = () => { if (document.hidden && scene.review) pause() }
  $effect(() => { if (!connected || !valid) untrack(() => { playback = pausePlayback(playback, points, performance.now()) }) })

  const play = () => { playback = playPlayback(playback, points, performance.now()); publish("playback") }
  const step = (offset: number) => () => { playback = selectPlayback(playback, points, Math.max(0, Math.min(points.length - 1, playback.index + offset))); if (follow) centreReport(reports[playback.index]); publish("selection") }
  const scrub = (event: Event) => { playback = selectPlayback(playback, points, Math.round(Number((event.currentTarget as HTMLInputElement).value))); if (follow) centreReport(reports[playback.index]); publish("selection") }
  const restart = () => { playback = restartPlayback(playback, points); if (follow) centreReport(reports[playback.index]); publish("selection") }
  const continueAfterGap = () => { playback = continuePlayback(playback, points, performance.now()); if (follow) centreReport(reports[playback.index]); publish("playback") }
  const selectRoute = (id: string, segment = false) => {
    if (moved || !connected || !scene.review) return
    playback = selectPlayback(playback, points, points.findIndex(p => p.id === id))
    if (segment && selected) fitSegment(selected.segment); else centreReport(reports[playback.index])
    publish("selection")
  }
  const routeKey = (event: KeyboardEvent, id: string, segment = false) => {
    if (event.key === "Enter" || event.key === " ") { event.preventDefault(); event.stopPropagation(); moved = false; selectRoute(id, segment) }
  }
  const gapReason = (reason?: string) => ({ time_gap: "Reporting gap", distance_gap: "Positions too far apart", source_association_changed: "Tracker source changed", unqualified_reports: "A report has no usable position" }[reason ?? ""] ?? "Position unavailable between reports")
  const gapDuration = (ms: number) => ms < 60_000 ? `${Math.round(ms / 1000)} s` : ms < 3_600_000 ? `${Math.round(ms / 60_000)} min` : `${Math.floor(ms / 3_600_000)} h ${Math.round(ms % 3_600_000 / 60_000)} min`

  const zoom = (factor: number) => () => camera = zoomCamera(camera, factor)

  const reset = () => { camera = { x: 0, y: 0, zoom: 1 }; follow = true }

  const start = (event: PointerEvent) => {
    if (event.button !== 0) return
    moved = false
    if ((event.target as Element).closest("[data-boundary-handle]") && editable && connected && zone?.kind === "circle") {
      radiusDrag = true
      event.preventDefault()
      svg.setPointerCapture(event.pointerId)
      return
    }
    if ((event.target as Element).closest("[data-marker]")) return
    drag = { x: event.clientX, y: event.clientY, startX: camera.x, startY: camera.y }
    svg.setPointerCapture(event.pointerId)
  }

  const place = (event: MouseEvent) => {
    const marker = (event.target as Element).closest("[data-asset]")
    if (marker && !moved && !placing && connected) {
      onselect(marker.getAttribute("data-asset")!)
      return
    }
    if (moved || !placing || !connected || !editable) return
    const matrix = geography.getScreenCTM()
    if (!matrix) return
    const position = new DOMPoint(event.clientX, event.clientY).matrixTransform(matrix.inverse())
    zone = { kind: "circle", state: "draft", ...geographicPoint(position.x, position.y, scene.bounds), radius: zone?.kind === "circle" ? Math.max(25, Math.min(5000, zone.radius)) : 100 }
    onzone({ latitude: zone.latitude, longitude: zone.longitude, radius: zone.radius })
    placing = false
  }

  const beginPlace = () => placing = true

  const centreBoundary = () => {
    if (!boundary.length) return
    const x = (Math.min(...boundary.map(p => p.x)) + Math.max(...boundary.map(p => p.x))) / 2
    const y = (Math.min(...boundary.map(p => p.y)) + Math.max(...boundary.map(p => p.y))) / 2
    camera = { ...camera, x: (720 - x) * camera.zoom, y: (450 - y) * camera.zoom }
  }

  const review = (event: Event) => {
    reportIndex = Number((event.currentTarget as HTMLInputElement).value)
    const point = reports[reportIndex]
    if (point) camera = { ...camera, x: (720 - point.x) * camera.zoom, y: (450 - point.y) * camera.zoom }
  }

  const routePath = (points: { x: number; y: number }[]) => points.map((p, i) => `${i ? "L" : "M"} ${p.x} ${p.y}`).join(" ")

  const move = (event: PointerEvent) => {
    if (radiusDrag && zone?.kind === "circle") {
      const matrix = geography.getScreenCTM()
      if (!matrix) return
      const p = new DOMPoint(event.clientX, event.clientY).matrixTransform(matrix.inverse())
      zone = { ...zone, radius: draggedRadius(zone, geographicPoint(p.x, p.y, scene.bounds)) }
      moved = true
      return
    }
    if (!drag) return
    follow = false
    const scale = 1 / surfaceScale
    moved ||= Math.abs(event.clientX - drag.x) + Math.abs(event.clientY - drag.y) > 5
    camera = { ...camera,
      x: Math.max(-20000, Math.min(20000, drag.startX + (event.clientX - drag.x) * scale)),
      y: Math.max(-20000, Math.min(20000, drag.startY + (event.clientY - drag.y) * scale)) }
  }

  const stop = () => {
    if (radiusDrag && connected && zone?.kind === "circle") onzone({ latitude: zone.latitude, longitude: zone.longitude, radius: zone.radius })
    radiusDrag = false
    drag = null
  }

  const cancel = () => { radiusDrag = false; drag = null; zone = scene.boundary }

  const select = (asset: string) => (event: MouseEvent) => { event.stopPropagation(); if (connected) onselect(asset) }

  const wheel = (event: WheelEvent) => {
    event.preventDefault()
    camera = zoomCamera(camera, event.deltaY < 0 ? 1.15 : 1 / 1.15)
  }

  const keys = (event: KeyboardEvent) => {
    const offsets: Record<string, [number, number]> = {
      ArrowLeft: [50, 0], ArrowRight: [-50, 0], ArrowUp: [0, 50], ArrowDown: [0, -50],
    }
    const offset = offsets[event.key]
    if (offset) { event.preventDefault(); follow = false; camera = { ...camera, x: Math.max(-20000, Math.min(20000, camera.x + offset[0])), y: Math.max(-20000, Math.min(20000, camera.y + offset[1])) } }
    if (event.key === "Escape") reset()
  }
</script>

<svelte:document onvisibilitychange={visibility} />
<svelte:window onpagehide={pause} />
<div class="tracker-geography" data-connected={connected} data-valid={valid} data-review={!!scene.review} data-world={worldVisible}>
  <WorldMap bounds={scene.bounds} {camera} scale={surfaceScale} offset={mapOffset} vertical={mapVerticalOffset} fallback={scene.coverage === "available"} projectionAvailable={scene.coverage !== "projection_unavailable"} onvisible={value => { worldVisible = value }} />
  <!-- svelte-ignore a11y_no_noninteractive_tabindex, a11y_no_noninteractive_element_interactions (keyboard pan has an exact coordinate alternative) -->
  <svg bind:this={svg} viewBox="0 0 1440 900" preserveAspectRatio="xMidYMid slice"
    role="application" aria-roledescription="interactive map" aria-label="Tracker map. Arrow keys pan; Escape resets the view." tabindex="0"
    onpointerdown={start} onpointermove={move} onpointerup={stop} onpointercancel={cancel}
    onwheel={wheel} onkeydown={keys} onclick={place}>
    <title>Last reported tracker positions</title>
    <g bind:this={geography} transform={`translate(${camera.x + mapOffset} ${camera.y + mapVerticalOffset}) translate(720 450) scale(${camera.zoom}) translate(-720 -450)`}>
      {#if !worldVisible}
      {#each scene.lines as line, index (index)}
        {#if !["road", "major_road", "path", "rail"].includes(line.class)}
        <path d={line.path} class={`geography-${line.class}`} fill-rule="evenodd" vector-effect="non-scaling-stroke" />
        {/if}
      {/each}
      {#each scene.lines.filter(line => ["road", "major_road"].includes(line.class)) as line, index (index)}
        <path d={line.path} class={`geography-casing geography-casing-${line.class}`} vector-effect="non-scaling-stroke" />
      {/each}
      {#each scene.lines.filter(line => ["road", "major_road", "path", "rail"].includes(line.class)) as line, index (index)}
        <path d={line.path} class={`geography-${line.class}`} vector-effect="non-scaling-stroke" />
      {/each}
      {#each labels as label, index (index)}
          <g transform={`translate(${label.x} ${label.y}) rotate(${label.angle}) scale(${markerScale})`} aria-hidden="true">
            <text text-anchor="middle" dominant-baseline="middle" class={`geography-label geography-label-${label.class}`}>{label.text}</text>
          </g>
      {/each}
      {/if}
      {#each scene.route as segment (segment.id)}
        <path d={routePath(segment.points)} class="geography-route-casing" vector-effect="non-scaling-stroke" data-active={!scene.review || segment.id === selected?.segment} />
        <path d={routePath(segment.points)} class="geography-route" vector-effect="non-scaling-stroke" data-active={!scene.review || segment.id === selected?.segment} />
        {#if scene.review}
          <path d={routePath(segment.points)} class="geography-route-hit" role="button" tabindex="0" aria-label={`Select movement segment ${Number(segment.id) + 1}`}
            vector-effect="non-scaling-stroke" onclick={event => { event.stopPropagation(); selectRoute(segment.points[0].id, true) }}
            onkeydown={event => routeKey(event, segment.points[0].id, true)} />
        {/if}
        {#each segment.points as point, index (index)}
          {#if index === segment.points.length - 1 && index > 0}
            <rect x={point.x - 3.5 * markerScale} y={point.y - 3.5 * markerScale} width={7 * markerScale} height={7 * markerScale} rx={markerScale}
              class="geography-waypoint" data-active={!scene.review || segment.id === selected?.segment}><title>End of reported segment</title></rect>
          {:else}
            <circle cx={point.x} cy={point.y} r={(index === 0 ? 4.5 : 2.5) * markerScale} class="geography-waypoint" data-active={!scene.review || segment.id === selected?.segment} />
          {/if}
          {#if scene.review}
            <circle cx={point.x} cy={point.y} r={9 * markerScale} class="geography-report-hit" role="button" tabindex="0" aria-label={`Select report at ${point.at}`}
              onclick={event => { event.stopPropagation(); selectRoute(point.id) }} onkeydown={event => routeKey(event, point.id)} />
          {/if}
        {/each}
      {/each}
      {#if selected && pose}
        <g transform={`translate(${pose.x} ${pose.y}) scale(${markerScale})`} class="geography-replay-marker" data-estimated={"estimated" in pose && pose.estimated}>
          <circle r="20" class="geography-replay-halo" /><circle r="20" class="geography-replay-pulse" /><circle r="12" class="geography-marker-dot" /><circle r="4" class="geography-pin-icon" />
          <rect x="-43" y={labelBelow ? 20 : -42} width="86" height="22" rx="4" class="replay-time-chip" />
          <text x="0" y={labelBelow ? 35 : -27} text-anchor="middle" class="geography-replay-time">{replayTime ?? "Reported"} UTC</text>
          <title>{"estimated" in pose && pose.estimated ? "Estimated between reports · " : ""}{selected.at} · {selected.source} · {selected.quality}</title>
        </g>
      {/if}
      {#if zone && boundary.length}
        <path d={routePath(boundary) + " Z"} class="geography-zone" data-state={zone.state} vector-effect="non-scaling-stroke" />
        {#if zone.kind === "circle"}
        <g transform={`translate(${boundary[16].x} ${boundary[16].y}) scale(${markerScale})`} aria-hidden="true">
          {#if editable}<circle r="16" fill="transparent" data-boundary-handle />{/if}
          <circle r="5" class="geography-zone-handle" data-boundary-handle={editable || undefined} />
          <rect x="10" y="-11" width="58" height="22" rx="4" class="geography-zone-caption" />
          <text x="39" y="1" text-anchor="middle" dominant-baseline="middle" class="geography-zone-label">{zone.radius} m</text>
        </g>
        {/if}
      {/if}
      {#each scene.markers as item (item.id)}
        <g transform={`translate(${item.x} ${item.y}) scale(${markerScale})`} data-marker={item.id} data-asset={item.asset}>
          <circle r="23" class="geography-marker-halo" />
          <circle r="23" class="geography-replay-pulse" />
          <circle r="16" class="geography-pin" />
          <circle r="5" class="geography-pin-icon" />
          <foreignObject x="-80" y="-56" width="160" height="32">
            <Button unstyled class="geography-marker-label" onclick={select(item.asset)} disabled={!connected}
              aria-label={`${item.title}: ${item.source}, ${item.latitude}, ${item.longitude}`}>
              {item.title}
            </Button>
          </foreignObject>
          <title>{item.title} · {item.reported} · {item.source} · {item.quality}</title>
        </g>
      {/each}
    </g>
  </svg>
  {#if (editable || zone) && scene.coverage !== "projection_unavailable"}
    <div class="tracker-map-journey">
      {#if zone}<p class="tracker-boundary-state" role="status">{({draft: "Draft boundary", review: "Reviewing this boundary", saved: "Saved definition", unknown: "Save outcome unknown"})[zone.state]}</p>{/if}
      {#if editable}<Button variant="secondary" disabled={!connected} onclick={beginPlace}>{placing ? "Choose a centre on the map" : zone ? "Move boundary" : "Place a boundary"}</Button>{/if}
      {#if zone}<Button variant="secondary" onclick={centreBoundary}>Centre on boundary</Button>{/if}
      {#if zone?.kind === "circle" && editable}<p>Drag the round handle to resize, or enter an exact radius in the panel.</p>{/if}
      {#if zone?.state === "saved"}<p>Service definition saved. Tracker position and device contact are unconfirmed.</p>{/if}
      {#if zone?.state === "unknown"}<p>Check the receipt in the panel before trying again.</p>{/if}
    </div>
  {/if}
  {#if scene.review}
    <section class="tracker-replay" aria-label="Route replay" data-state={playback.status}>
      <div class="replay-header"><strong>Replay</strong><span>{selected ? `${selected.at} · Position ${playback.index + 1}/${reports.length}` : "No eligible report selected"}</span></div>
      <div class="replay-transport">
        <Button unstyled class="replay-icon" aria-label="Restart segment" disabled={!selected || !connected} onclick={restart}>↺</Button>
        <Button unstyled class="replay-icon" aria-label="Previous report" disabled={playback.index <= 0 || !connected} onclick={step(-1)}>‹</Button>
        <Button unstyled class="replay-play" aria-label={playing ? "Pause replay" : playback.status === "ended" ? "Replay segment" : "Play replay"}
          disabled={!selected || !connected || !valid || playback.status === "gap"} onclick={playing ? pause : play}>{playing ? "Ⅱ" : "▶"}</Button>
        <Button unstyled class="replay-icon" aria-label="Next report" disabled={playback.index < 0 || playback.index >= points.length - 1 || !connected} onclick={step(1)}>›</Button>
        <input id="replay-position" type="range" aria-label="Replay report" min="0" max={Math.max(0, reports.length - 1)} step="any" value={Math.max(0, playback.index + (scene.review && pose && "fraction" in pose ? pose.fraction : 0))} disabled={!selected || !connected}
          aria-valuetext={selected ? selected.at : "No eligible report selected"} oninput={scrub} />
        <div class="replay-speed"><label class="sr-only" for="replay-speed">Replay speed</label><SelectControl id="replay-speed" value={String(playback.speed)} options={[{value:"1",label:"1×"},{value:"10",label:"10×"},{value:"60",label:"60×"}]}
          disabled={!selected || !connected} onchange={value => { playback = speedPlayback(playback, points, Number(value) as 1 | 10 | 60, performance.now()) }} /></div>
        <Button unstyled class="replay-follow" aria-pressed={follow} disabled={!selected} onclick={() => { follow = !follow; if (follow) centreReport(pose ?? selected) }}>Follow</Button>
      </div>
      <div class="replay-footer">
        <p role="status">{playback.status === "gap" ? `${gapReason(nextGap?.reason)}${nextGap ? ` · ${gapDuration(nextGap.elapsed)}` : ""}` : playback.status === "ended" ? "End of this segment" : playing ? reducedMotion ? "Playing recorded reports" : "Smooth replay · estimated between reports" : pose && "estimated" in pose && pose.estimated ? "Paused · estimated between reports" : "Paused at recorded report"}</p>
        {#if playback.status === "gap"}<Button variant="secondary" disabled={!connected} onclick={continueAfterGap}>Continue after gap →</Button>
        {:else if playing && delay !== null}<span>Next report in {(delay / 1000).toFixed(1)} s</span>{/if}
      </div>
    </section>
  {:else if reports.length && selected}
    <section class="tracker-time-review" aria-label="Review reported positions">
      <label for="report-position">{selected.at} · Report {reportIndex + 1} of {reports.length}</label>
      <input id="report-position" type="range" min="0" max={reports.length - 1} value={reportIndex} oninput={review} />
      <p>{selected.source} · {selected.quality} · Segment {Number(selected.segment) + 1}. Between reports, position is unknown.</p>
    </section>
  {/if}
  <div class="tracker-map-controls" aria-label="Map view">
    <Button unstyled aria-label="Zoom in" onclick={zoom(1.5)}>+</Button>
    <Button unstyled aria-label="Zoom out" onclick={zoom(1 / 1.5)}>−</Button>
    <Button unstyled aria-label="Fit reported positions" onclick={reset}>↗</Button>
  </div>
  <div class="tracker-map-scale" class:has-timeline={reports.length > 0}>
    <svg width="160" height="32" viewBox="0 0 160 32" role="img" aria-label={"Map scale: " + scale.label}>
      <text x="0" y="11">{scale.label}</text><path d={`M 0 20 V 25 H ${scale.width} V 20`} />
    </svg>
  </div>
  <div class="tracker-map-north" aria-label="North">N<span>↑</span></div>
  <div class="tracker-map-attribution">
    {#if scene.attribution}{scene.attribution}
      {#if scene.attribution.includes("OpenStreetMap")} · <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noreferrer">Map licence</a>{/if}
    {:else}Geographic context not configured{/if}
    {#if scene.coverage === "outside_coverage"} · Map coverage unavailable{/if}
    {#if scene.coverage === "projection_unavailable"} · Outside this map projection. Read exact coordinates in the panel.{/if}
    {#if !connected} · Reconnecting{/if}
  </div>
</div>
