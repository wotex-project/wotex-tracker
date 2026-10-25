import assert from "node:assert/strict"
import { test } from "node:test"
import { continuePlayback, createPlayback, nextDelay, pausePlayback, playPlayback, playbackPosition, restartPlayback, selectPlayback, speedPlayback, tickPlayback } from "./playback.ts"

const points = [
  { id: "A0", segment: "0", at_ms: 0 }, { id: "G0", segment: "0", at_ms: 30_000 }, { id: "A1", segment: "0", at_ms: 60_000 },
  { id: "C0", segment: "1", at_ms: 180_000 }, { id: "D0", segment: "2", at_ms: 2_040_000 }, { id: "E0", segment: "2", at_ms: 2_040_000 },
]

test("the 60× replay selects exact reports after two 500 ms intervals", () => {
  let state = speedPlayback(createPlayback(points), points, 60, 100)
  state = playPlayback(state, points, 100)
  state = tickPlayback(state, points, 599)
  assert.equal(state.index, 0)
  state = tickPlayback(state, points, 600)
  assert.equal(state.index, 1)
  assert.equal(state.status, "playing")
  state = tickPlayback(state, points, 1100)
  assert.equal(state.index, 2)
  assert.equal(state.status, "gap")
  assert.equal(state.virtualAt, 60_000)
  assert.equal(tickPlayback(state, points, 999_999).index, 2)
  assert.equal(playPlayback(state, points, 1200).status, "gap")
  state = continuePlayback(state, points, 1200)
  assert.equal(state.index, 3)
  assert.equal(state.virtualAt, 180_000)
  assert.equal(tickPlayback(state, points, 1200).status, "gap")
})

const locations = points.map((point, i) => ({ ...point, x: i * 30, y: i * 60 }))

test("the visual marker advances continuously while report selection stays exact", () => {
  const playing = playPlayback(speedPlayback(createPlayback(points), points, 60, 100), points, 100)
  const halfway = tickPlayback(playing, points, 350)
  assert.equal(halfway.index, 0)
  assert.deepEqual(playbackPosition(halfway, locations), { x: 15, y: 30, fraction: .5, estimated: true, at_ms: 15_000 })
  const report = tickPlayback(halfway, points, 600)
  assert.equal(report.index, 1)
  assert.deepEqual(playbackPosition(report, locations), { x: 30, y: 60, fraction: 0, estimated: false, at_ms: 30_000 })
})

test("pause and speed changes keep the visual position and do not restart a transition", () => {
  let state = playPlayback(createPlayback(points), points, 100)
  state = pausePlayback(state, points, 15_100)
  const frozen = playbackPosition(state, locations)
  assert.equal(frozen?.x, 15)
  assert.deepEqual(playbackPosition(tickPlayback(state, points, 99_999), locations), frozen)
  state = playPlayback(speedPlayback(state, points, 10, 20_000), points, 20_000)
  assert.deepEqual(playbackPosition(state, locations), frozen)
  assert.equal(playbackPosition(tickPlayback(state, points, 20_750), locations)?.x, 22.5)
})

test("gaps, equal timestamps, ending and reduced motion never create a connecting animation", () => {
  let state = tickPlayback(playPlayback(createPlayback(points), points, 0), points, 100_000)
  assert.equal(state.status, "gap")
  assert.deepEqual(playbackPosition(state, locations), { x: 60, y: 120, fraction: 0, estimated: false, at_ms: 60_000 })
  state = continuePlayback(state, points, 100_000)
  assert.equal(playbackPosition(state, locations)?.x, 90)
  state = playPlayback(selectPlayback(state, points, 4), points, 100_000)
  state = tickPlayback(state, points, 100_001)
  assert.equal(playbackPosition(state, locations)?.x, 150)
  assert.equal(playbackPosition(state, locations)?.estimated, false)
  const halfway = tickPlayback(playPlayback(createPlayback(points), points, 0), points, 15_000)
  assert.equal(playbackPosition(halfway, locations, true)?.x, 0)
  assert.equal(playbackPosition(halfway, locations, true)?.estimated, false)
  assert.equal(playbackPosition(halfway, locations, true)?.at_ms, 0)
  assert.equal(playbackPosition(createPlayback([]), []), null)
})

test("pause and speed changes preserve accumulated elapsed time without shortening waits", () => {
  let state = playPlayback(createPlayback(points), points, 1000)
  state = tickPlayback(state, points, 11_000)
  assert.equal(state.index, 0)
  assert.equal(nextDelay(state, points), 20_000)
  state = pausePlayback(state, points, 16_000)
  assert.equal(state.virtualAt, 15_000)
  assert.equal(tickPlayback(state, points, 100_000), state)
  state = speedPlayback(state, points, 10, 100_000)
  state = playPlayback(state, points, 100_000)
  state = tickPlayback(state, points, 101_499)
  assert.equal(state.index, 0)
  state = tickPlayback(state, points, 101_500)
  assert.equal(state.index, 1)
  state = speedPlayback(state, points, 60, 102_000)
  assert.equal(state.virtualAt, 35_000)
  assert.ok(nextDelay(state, points)! > 416 && nextDelay(state, points)! < 417)
})

test("selection, stepping and restart remain paused; equal-time reports stay selectable", () => {
  let state = selectPlayback(createPlayback(points), points, 4)
  assert.equal(state.status, "paused")
  state = playPlayback(state, points, 0)
  state = tickPlayback(state, points, 0)
  assert.equal(state.status, "ended")
  assert.equal(state.index, 5)
  state = restartPlayback(state, points)
  assert.equal(state.index, 4)
  assert.equal(state.status, "paused")
  assert.equal(selectPlayback(state, points, 5).index, 5)
  const replay = playPlayback({ ...state, status: "ended", index: 5 }, points, 20)
  assert.equal(replay.index, 4)
  assert.equal(replay.status, "playing")
})

test("empty data, invalid selection and monotonic clock anomalies cannot invent a report", () => {
  const empty = createPlayback([])
  assert.equal(empty.status, "empty")
  assert.equal(playPlayback(empty, [], 0), empty)
  assert.equal(restartPlayback(empty, []), empty)
  assert.equal(continuePlayback(empty, [], 0), empty)
  assert.equal(nextDelay(empty, []), null)
  assert.equal(createPlayback(points, "missing").status, "empty")
  assert.equal(selectPlayback(createPlayback(points), points, -1).status, "empty")
  const playing = playPlayback(createPlayback(points), points, 1000)
  assert.equal(tickPlayback(playing, points, 999), playing)
  assert.equal(tickPlayback(playing, points, NaN), playing)
  assert.equal(playPlayback(playing, points, 2000), playing)
})
