import { test } from "node:test"
import assert from "node:assert/strict"
import { assetPath, basemapCamera } from "./basemap.ts"

test("background map camera preserves the overlay centre and reserved panel offset", () => {
  const bounds = { west: 10, east: 20, south: 50, north: 60 }
  const base = basemapCamera(bounds, { x: 0, y: 0, zoom: 1 }, 1, 0, 0)
  assert.equal(base.center[0], 15)
  const shifted = basemapCamera(bounds, { x: 0, y: 0, zoom: 2 }, 1, -230, 0)
  assert.ok(Math.abs(shifted.center[0] - (15 + 115 / 144)) < 1e-10)
  assert.equal(shifted.center[1], base.center[1])
  assert.ok(Math.abs(shifted.zoom - base.zoom - 1) < 1e-10)
})

test("provider assets cannot select an arbitrary host, credential URL or query", () => {
  const path = "/planet/20261018_080001_pt/{z}/{x}/{y}.pbf"
  assert.equal(assetPath("https://tiles.openfreemap.org" + path), "/map-assets" + path)
  for (const url of ["https://example.com" + path, "https://tiles.openfreemap.org/planet?token=secret", "https://tiles.openfreemap.org/../../etc/passwd", "https://tiles.openfreemap.org" + path + "?x=1"]) assert.throws(() => assetPath(url))
})
