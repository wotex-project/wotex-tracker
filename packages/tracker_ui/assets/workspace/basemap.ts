export type Bounds = { west: number; east: number; south: number; north: number }
const latitude = (n: number) => Math.log(Math.tan(Math.PI / 4 + n * Math.PI / 360))

export function basemapCamera(bounds: Bounds, camera: { x: number; y: number; zoom: number }, scale: number, offset: number, vertical: number) {
  const x = 720 - (camera.x + offset) / camera.zoom
  const y = 450 - (camera.y + vertical) / camera.zoom
  const northing = latitude(bounds.north) - y / 900 * (latitude(bounds.north) - latitude(bounds.south))
  return {
    center: [bounds.west + x / 1440 * (bounds.east - bounds.west), (Math.atan(Math.exp(northing)) * 2 - Math.PI / 2) * 180 / Math.PI] as [number, number],
    zoom: Math.log2(360 * 1440 * scale * camera.zoom / (512 * (bounds.east - bounds.west)))
  }
}

export function assetPath(url: string) {
  const parsed = new URL(url, "https://tiles.openfreemap.org")
  const path = decodeURI(parsed.pathname)
  if (parsed.origin !== "https://tiles.openfreemap.org" || parsed.username || parsed.password || parsed.search || parsed.hash ||
      !(/^\/planet\/[0-9]{8}_[0-9]{6}_pt\/(?:\{z\}|\d{1,2})\/(?:\{x\}|\d{1,5})\/(?:\{y\}|\d{1,5})\.pbf$/.test(path) ||
        /^\/fonts\/Noto Sans (?:Regular|Italic|Bold)\/(?:\{range\}|\d{1,5}-\d{1,5})\.pbf$/.test(path))) throw new Error("Unsupported map resource")
  return "/map-assets" + path
}
