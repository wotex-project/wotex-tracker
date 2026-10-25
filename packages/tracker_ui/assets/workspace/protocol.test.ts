import assert from "node:assert/strict"
import { test } from "node:test"
import { boundaryPoints, draggedRadius, geographicPoint, projectedPoint, protectionPoints, readScene, zoomCamera, mapScale, layoutLabels } from "./protocol.ts"

const scene = () => ({
  schema: "wtr.workspace-map.v3", revision: "1", mode: "inspect", coverage: "unconfigured", boundary: null,
  bounds: { west: 17, east: 19, south: 59, north: 60 },
  markers: [], lines: [], labels: [], route: [], attribution: null,
})

test("a map never admits widened schemas or malformed geographic frames", () => {
  assert.equal(readScene(JSON.stringify(scene())).revision, "1")
  for (const value of [
    { ...scene(), token: "private" }, { ...scene(), bounds: [] },
    { ...scene(), bounds: { west: 19, east: 17, south: 59, north: 60 } },
    { ...scene(), lines: [{ class: "road", kind: "line", path: "M 0 0 <script>" }] },
    { ...scene(), labels: [{ class: "script", text: "street", x: 1, y: 1, angle: 0 }] },
    { ...scene(), route: [{ id: "1", points: [{ latitude: 200 }] }] },
  ]) assert.throws(() => readScene(JSON.stringify(value)))
})

test("input and route budgets are independent of the renderer", () => {
  assert.throws(() => readScene(" ".repeat(524289)))
  assert.throws(() => readScene(JSON.stringify({ ...scene(), route: Array(257).fill({ id: "1", points: [] }) })))
})

test("recorded scenes require exact report times and a closed replay command", () => {
  const point = { id: "report-1", x: 720, y: 450, at: "2026-10-24 00:00:00 UTC", at_ms: 1792800000000, latitude: 59.3, longitude: 18, quality: "valid", source: "gnss" }
  const review = { identity: "recording-page-1", selected: point.id, view: "segment", command: { id: 1, type: "pause", fit: true }, gaps: [] }
  const recording = { ...scene(), schema: "wtr.workspace-map.v4", route: [{ id: "1", points: [point] }], review }
  assert.equal(readScene(JSON.stringify(recording)).review?.selected, point.id)
  for (const value of [
    { ...recording, review: { ...review, token: "private" } },
    { ...recording, review: { ...review, command: { ...review.command, type: "resume-on-connect" } } },
    { ...recording, route: [{ id: "1", points: [{ ...point, at_ms: 1.5 }] }] },
    { ...recording, route: [{ id: "1", points: [point, point] }] },
    { ...recording, review: { ...review, gaps: [{ before: point.id, reason: "invented", elapsed: 100 }] } },
  ]) assert.throws(() => readScene(JSON.stringify(value)))
})

test("map clicks preserve geographic coordinates and wrap the antimeridian", () => {
  const position = projectedPoint(59.5, 18, scene().bounds)
  const inverse = geographicPoint(position.x, position.y, scene().bounds)
  assert.ok(Math.abs(inverse.latitude - 59.5) < 1e-10)
  assert.equal(inverse.longitude, 18)
  assert.equal(geographicPoint(720, 450, { west: 179, east: 181, south: 0, north: 1 }).longitude, -180)
})

test("local zoom cannot escape its finite limits", () => {
  assert.equal(zoomCamera({ x: 0, y: 0, zoom: 16 }, 2).zoom, 16)
  assert.equal(zoomCamera({ x: 0, y: 0, zoom: 0.5 }, 0.5).zoom, 0.5)
})

test("a circular boundary has equal physical scale on both axes", () => {
  const lat = 59.3193, lon = 18.0595
  const merc = (lat: number) => Math.log(Math.tan(Math.PI / 4 + lat * Math.PI / 360)) * 180 / Math.PI
  const inverse = (y: number) => (2 * Math.atan(Math.exp(y * Math.PI / 180)) - Math.PI / 2) * 180 / Math.PI
  const height = 1400 / (111320 * Math.cos(lat * Math.PI / 180))
  const bounds = { west: lon - height * 1.6 / 2, east: lon + height * 1.6 / 2, south: inverse(merc(lat) - height / 2), north: inverse(merc(lat) + height / 2) }
  const points = boundaryPoints(lat, lon, 250, bounds)
  const width = Math.max(...points.map(p => p.x)) - Math.min(...points.map(p => p.x))
  const h = Math.max(...points.map(p => p.y)) - Math.min(...points.map(p => p.y))
  assert.ok(Math.abs(width / h - 1) < 0.001)
  assert.ok(width > 300 && width < 330)
  const scale = mapScale(bounds, 1, 1)
  assert.ok(scale.width > 50 && scale.width < 150)
})

test("a draft keeps its geographic centre when the report frame changes", () => {
  const changed = { west: 16, east: 20, south: 58, north: 62 }
  const point = projectedPoint(59.5, 18, changed)
  const inverse = geographicPoint(point.x, point.y, changed)
  assert.ok(Math.abs(inverse.latitude - 59.5) < 1e-10)
  assert.equal(inverse.longitude, 18)
})

test("compact labels avoid collisions and yield to neighbourhood landmarks", () => {
  const labels = [
    { text: "Hornsgatan", class: "street", x: 130, y: 100, angle: 0 },
    { text: "Mariatorget", class: "park", x: 100, y: 100, angle: 0 },
    { text: "Söderström", class: "water", x: 100, y: 400, angle: 0 },
  ]
  assert.deepEqual(layoutLabels(labels, 0.5).map(l => l.text), ["Söderström", "Mariatorget"])
  assert.equal(layoutLabels(labels, 3).length, 3)
  assert.equal(labels[0].text, "Hornsgatan")
})

test("boundary previews admit explicit receipt states and reject ambiguous geometry", () => {
  const circle = { kind: "circle", latitude: 59.32, longitude: 18.06, radius: 250, state: "review" }
  for (const state of ["draft", "review", "saved", "unknown"]) {
    const admitted = readScene(JSON.stringify({ ...scene(), boundary: { ...circle, state } }))
    assert.equal(admitted.boundary?.state, state)
  }
  for (const boundary of [
    { ...circle, state: "active" }, { ...circle, radius: 0 }, { ...circle, latitude: 90 },
    { ...circle, latitude: 85, radius: 100000 }, { ...circle, token: "private" },
    { kind: "polygon", state: "draft", vertices: [] },
    { kind: "polygon", state: "draft", vertices: Array(65).fill({ latitude: 59, longitude: 18 }) },
  ]) assert.throws(() => readScene(JSON.stringify({ ...scene(), boundary })))
  const polygon = { kind: "polygon" as const, state: "saved" as const,
    vertices: [{ latitude: 59.3, longitude: 18 }, { latitude: 59.4, longitude: 18 }, { latitude: 59.3, longitude: 18.1 }] }
  assert.equal(readScene(JSON.stringify({ ...scene(), boundary: polygon })).boundary?.kind, "polygon")
  assert.equal(protectionPoints(polygon, scene().bounds).length, 3)
  assert.equal(protectionPoints({ ...circle, kind: "circle", state: "draft" }, scene().bounds).length, 65)
})

test("dragging a radius uses metres, including across the antimeridian", () => {
  const centre = { latitude: 59.3193, longitude: 18.0595 }
  assert.equal(draggedRadius(centre, { ...centre, latitude: centre.latitude + 250 / 111195 }), 250)
  assert.equal(draggedRadius(centre, centre), 25)
  assert.equal(draggedRadius(centre, { latitude: 60, longitude: 19 }), 5000)
  assert.equal(draggedRadius({ latitude: 0, longitude: 179.999 }, { latitude: 0, longitude: -179.999 }), 225)
})
