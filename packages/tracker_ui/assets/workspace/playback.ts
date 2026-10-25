export interface PlaybackPoint { id: string; segment: string; at_ms: number }
export interface PlaybackLocation extends PlaybackPoint { x: number; y: number }
export type PlaybackStatus = "empty" | "ready" | "playing" | "paused" | "gap" | "ended"
export interface Playback {
  status: PlaybackStatus; index: number; speed: 1 | 10 | 60
  virtualAt: number; clockAt: number | null
}

export const createPlayback = (points: PlaybackPoint[], selected?: string | null): Playback => {
  const index = selected ? points.findIndex(p => p.id === selected) : points.length ? 0 : -1
  return { status: index < 0 ? "empty" : "ready", index, speed: 1, virtualAt: points[index]?.at_ms ?? 0, clockAt: null }
}

export const tickPlayback = (state: Playback, points: PlaybackPoint[], now: number): Playback => {
  if (state.status !== "playing" || state.clockAt === null || !Number.isFinite(now) || now < state.clockAt) return state
  if (!points[state.index]) return { ...state, status: "empty", index: -1, virtualAt: 0, clockAt: null }
  const target = state.virtualAt + (now - state.clockAt) * state.speed
  let index = state.index
  while (points[index + 1] && points[index + 1].segment === points[index].segment && points[index + 1].at_ms <= target) index++
  const next = points[index + 1]
  if (!next || next.segment !== points[index].segment) return {
    ...state, index, virtualAt: points[index].at_ms, clockAt: null, status: next ? "gap" : "ended",
  }
  return { ...state, index, virtualAt: target, clockAt: now }
}

export const playPlayback = (state: Playback, points: PlaybackPoint[], now: number): Playback => {
  if (state.status === "empty" || state.status === "gap" || state.status === "playing" || !Number.isFinite(now)) return state
  if (state.status === "ended") {
    const index = points.findIndex(p => p.segment === points[state.index].segment)
    return { ...state, status: "playing", index, virtualAt: points[index].at_ms, clockAt: now }
  }
  return { ...state, status: "playing", clockAt: now }
}

export const pausePlayback = (state: Playback, points: PlaybackPoint[], now: number): Playback => {
  const current = tickPlayback(state, points, now)
  return current.status === "playing" || current.status === "ready" ? { ...current, status: "paused", clockAt: null } : current
}

export const selectPlayback = (state: Playback, points: PlaybackPoint[], index: number): Playback => {
  if (!Number.isInteger(index) || !points[index]) return { ...state, status: "empty", index: -1, virtualAt: 0, clockAt: null }
  return { ...state, status: "paused", index, virtualAt: points[index].at_ms, clockAt: null }
}

export const speedPlayback = (state: Playback, points: PlaybackPoint[], speed: 1 | 10 | 60, now: number): Playback =>
  [1, 10, 60].includes(speed) ? { ...tickPlayback(state, points, now), speed } : state

export const continuePlayback = (state: Playback, points: PlaybackPoint[], now: number): Playback => {
  if (state.status !== "gap" || !points[state.index + 1]) return state
  const next = selectPlayback(state, points, state.index + 1)
  return playPlayback(next, points, now)
}

export const restartPlayback = (state: Playback, points: PlaybackPoint[]): Playback => {
  if (!points[state.index]) return state
  const first = points.findIndex(p => p.segment === points[state.index].segment)
  return selectPlayback(state, points, first)
}

export const nextDelay = (state: Playback, points: PlaybackPoint[]): number | null => {
  const next = points[state.index + 1]
  if (!next || !points[state.index] || next.segment !== points[state.index].segment) return null
  return Math.max(0, next.at_ms - state.virtualAt) / state.speed
}

/** Presentation only: never interpolates across segments or creates a report. */
export const playbackPosition = (state: Playback, points: PlaybackLocation[], reducedMotion = false) => {
  const current = points[state.index]
  if (!current) return null
  const next = points[state.index + 1]
  const elapsed = next ? next.at_ms - current.at_ms : 0
  const fraction = !reducedMotion && (state.status === "playing" || state.status === "paused") &&
    next?.segment === current.segment && elapsed > 0 && Number.isFinite(state.virtualAt)
    ? Math.max(0, Math.min(1, (state.virtualAt - current.at_ms) / elapsed)) : 0
  return {
    x: current.x + ((next?.x ?? current.x) - current.x) * fraction,
    y: current.y + ((next?.y ?? current.y) - current.y) * fraction,
    fraction, estimated: fraction > 0 && fraction < 1,
    at_ms: !reducedMotion && Number.isFinite(state.virtualAt) ? state.virtualAt : current.at_ms,
  }
}
