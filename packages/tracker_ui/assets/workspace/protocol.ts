export interface Marker {
  id: string
  asset: string
  title: string
  x: number
  y: number
  latitude: number
  longitude: number
  source: string
  quality: string
  reported: string
}

export interface Scene {
  schema: "wtr.workspace-map.v3" | "wtr.workspace-map.v4"
  revision: string
  markers: Marker[]
  lines: { class: string; kind: "line" | "area"; path: string }[]
  labels: { text: string; class: string; x: number; y: number; angle: number }[]
  attribution: string | null
  coverage: "available" | "outside_coverage" | "unconfigured" | "projection_unavailable"
  mode: "inspect" | "review" | "protect"
  boundary: Boundary | null
  review?: Review | null
  bounds: { west: number; east: number; south: number; north: number }
  route: { id: string; points: Report[] }[]
}

export type Boundary = { state: "draft" | "review" | "saved" | "unknown" } & (
  { kind: "circle"; latitude: number; longitude: number; radius: number } |
  { kind: "polygon"; vertices: { latitude: number; longitude: number }[] }
)

export interface Report {
  id: string; x: number; y: number; latitude: number; longitude: number
  at: string; at_ms?: number | null; source: string; quality: string
}

export interface Review {
  identity: string; selected: string | null; view: "segment" | "report"
  command: { id: number; type: "play" | "pause"; fit: boolean }
  gaps: { before: string; reason: string; elapsed: number }[]
}

const bounded = (value: unknown, length: number): value is string =>
  typeof value === "string" && new TextEncoder().encode(value).length <= length

const number = (value: unknown): value is number =>
  typeof value === "number" && Number.isFinite(value)

const marker = (value: Marker) =>
  value && bounded(value.id, 256) && bounded(value.asset, 128) && bounded(value.title, 512) &&
  number(value.x) && number(value.y) && number(value.latitude) && number(value.longitude) &&
  Math.abs(value.latitude) <= 90 && Math.abs(value.longitude) <= 180 &&
  bounded(value.source, 128) && bounded(value.quality, 128) && bounded(value.reported, 128)

const report = (value: Report) => value && bounded(value.id, 256) &&
  number(value.x) && number(value.y) && number(value.latitude) && Math.abs(value.latitude) <= 90 &&
  number(value.longitude) && Math.abs(value.longitude) <= 180 && bounded(value.at, 128) &&
  bounded(value.source, 128) && bounded(value.quality, 128)

const coordinate = (value: { latitude: number; longitude: number }) => value &&
  number(value.latitude) && Math.abs(value.latitude) <= 85.05112878 &&
  number(value.longitude) && Math.abs(value.longitude) <= 180

const boundary = (value: Boundary | null) => value === null || (value &&
  ["draft", "review", "saved", "unknown"].includes(value.state) && (
    value.kind === "circle" && Object.keys(value).sort().join(",") === "kind,latitude,longitude,radius,state" &&
      coordinate(value) && number(value.radius) && value.radius > 0 && value.radius <= 1000000 &&
      Math.abs(value.latitude) + value.radius / 111195 <= 85.05112878 ||
    value.kind === "polygon" && Object.keys(value).sort().join(",") === "kind,state,vertices" &&
      Array.isArray(value.vertices) && value.vertices.length >= 3 && value.vertices.length <= 64 &&
      value.vertices.every((point) => coordinate(point) && Object.keys(point).sort().join(",") === "latitude,longitude")
  ))

export const readScene = (source: string): Scene => {
  if (new TextEncoder().encode(source).length > 524288) throw new Error("Map exceeds its budget")
  const value: Scene = JSON.parse(source)
  const version4 = value?.schema === "wtr.workspace-map.v4"
  const expected = "attribution,boundary,bounds,coverage,labels,lines,markers,mode," + (version4 ? "review," : "") + "revision,route,schema"
  if (!value || !["wtr.workspace-map.v3", "wtr.workspace-map.v4"].includes(value.schema) || !bounded(value.revision, 128) ||
    Object.keys(value).sort().join(",") !== expected ||
    (version4 && !review(value.review)) ||
    !boundary(value.boundary) ||
    !["inspect", "review", "protect"].includes(value.mode) || !value.bounds ||
    Object.keys(value.bounds).sort().join(",") !== "east,north,south,west" ||
    !Object.values(value.bounds).every(number) || value.bounds.east <= value.bounds.west ||
    value.bounds.north <= value.bounds.south ||
    !Array.isArray(value.markers) || value.markers.length > 3200 || !value.markers.every(marker) ||
    new Set(value.markers.map((item) => item.id)).size !== value.markers.length ||
    !Array.isArray(value.lines) || value.lines.length > 1024 ||
    !value.lines.every((line) => ["road", "major_road", "water", "boundary", "water_area", "park", "building", "path", "rail"].includes(line.class) && ["area", "line"].includes(line.kind) &&
      bounded(line.path, 131072) && /^[MLZ0-9., eE+\-]+$/.test(line.path)) ||
    !Array.isArray(value.labels) || value.labels.length > 128 ||
    !value.labels.every((label) => bounded(label.text, 128) && ["street", "place", "water", "park"].includes(label.class) && number(label.x) && number(label.y) && number(label.angle) && Math.abs(label.angle) <= 90) ||
    !["available", "outside_coverage", "unconfigured", "projection_unavailable"].includes(value.coverage) ||
    !(value.attribution === null || bounded(value.attribution, 256)) ||
    !Array.isArray(value.route) || value.route.length > 256 ||
    !value.route.every((segment) => bounded(segment.id, 128) && Array.isArray(segment.points) && segment.points.length > 0 && segment.points.every(report)) ||
    value.route.reduce((sum, segment) => sum + segment.points.length, 0) > 2000 ||
    (version4 && value.route.some(segment => segment.points.some(p => !(p.at_ms === null || (Number.isSafeInteger(p.at_ms) && p.at_ms! >= 0))))) ||
    (version4 && value.review && value.route.some(segment => segment.points.some(p => p.at_ms === null))) ||
    new Set(value.route.flatMap(segment => segment.points.map(p => p.id))).size !== value.route.reduce((n, s) => n + s.points.length, 0)) {
    throw new Error("Invalid map projection")
  }
  return value
}

const review = (value: Review | null | undefined) => value === null || (!!value &&
  Object.keys(value).sort().join(",") === "command,gaps,identity,selected,view" && bounded(value.identity, 128) &&
  ["segment", "report"].includes(value.view) &&
  (value.selected === null || bounded(value.selected, 256)) && value.command &&
  Object.keys(value.command).sort().join(",") === "fit,id,type" && typeof value.command.fit === "boolean" && Number.isSafeInteger(value.command.id) && value.command.id >= 0 &&
  ["play", "pause"].includes(value.command.type) && Array.isArray(value.gaps) && value.gaps.length <= 100 &&
  value.gaps.every(g => g && Object.keys(g).sort().join(",") === "before,elapsed,reason" &&
    bounded(g.before, 256) && ["time_gap", "distance_gap", "source_association_changed", "unqualified_reports"].includes(g.reason) && Number.isSafeInteger(g.elapsed) && g.elapsed >= 0))

export const zoomCamera = (camera: { x: number; y: number; zoom: number }, factor: number) => ({
  ...camera, zoom: Math.max(0.5, Math.min(16, camera.zoom * factor)),
})

const northing = (latitude: number) => Math.log(Math.tan(Math.PI / 4 + latitude * Math.PI / 360)) * 180 / Math.PI
const latitude = (northing: number) => (2 * Math.atan(Math.exp(northing * Math.PI / 180)) - Math.PI / 2) * 180 / Math.PI

export const geographicPoint = (x: number, y: number, bounds: Scene["bounds"]) => ({
  latitude: latitude(northing(bounds.north) - y / 900 * (northing(bounds.north) - northing(bounds.south))),
  longitude: ((bounds.west + x / 1440 * (bounds.east - bounds.west) + 540) % 360) - 180,
})

export const projectedPoint = (lat: number, longitude: number, bounds: Scene["bounds"]) => {
  const reference = (bounds.west + bounds.east) / 2
  const unwrapped = longitude + 360 * Math.round((reference - longitude) / 360)
  return { x: (unwrapped - bounds.west) / (bounds.east - bounds.west) * 1440,
    y: (northing(bounds.north) - northing(lat)) / (northing(bounds.north) - northing(bounds.south)) * 900 }
}

/** Geodesic boundary points preserve the actual radius through pan and zoom. */
export const boundaryPoints = (lat: number, lon: number, radius: number, bounds: Scene["bounds"]) => {
  const angular = radius / 6371008.8, phi = lat * Math.PI / 180, lambda = lon * Math.PI / 180
  return Array.from({ length: 65 }, (_, i) => {
    const bearing = i / 64 * 2 * Math.PI
    const pointLat = Math.asin(Math.sin(phi) * Math.cos(angular) + Math.cos(phi) * Math.sin(angular) * Math.cos(bearing))
    const pointLon = lambda + Math.atan2(Math.sin(bearing) * Math.sin(angular) * Math.cos(phi), Math.cos(angular) - Math.sin(phi) * Math.sin(pointLat))
    return projectedPoint(pointLat * 180 / Math.PI, pointLon * 180 / Math.PI, bounds)
  })
}

export const protectionPoints = (boundary: Boundary, bounds: Scene["bounds"]) =>
  boundary.kind === "circle" ? boundaryPoints(boundary.latitude, boundary.longitude, boundary.radius, bounds) :
    boundary.vertices.map((point) => projectedPoint(point.latitude, point.longitude, bounds))

export const draggedRadius = (centre: { latitude: number; longitude: number }, point: { latitude: number; longitude: number }) => {
  const radians = Math.PI / 180
  const a = Math.sin((point.latitude - centre.latitude) * radians / 2) ** 2 +
    Math.cos(centre.latitude * radians) * Math.cos(point.latitude * radians) * Math.sin((point.longitude - centre.longitude) * radians / 2) ** 2
  const metres = 2 * 6371008.8 * Math.asin(Math.min(1, Math.sqrt(a)))
  return Math.max(25, Math.min(5000, Math.round(metres / 25) * 25))
}

export const mapScale = (bounds: Scene["bounds"], zoom: number, surfaceScale: number) => {
  const centre = geographicPoint(720, 450, bounds)
  const metresPerPixel = (bounds.east - bounds.west) * 111320 * Math.cos(centre.latitude * Math.PI / 180) / 1440 / zoom / surfaceScale
  const choices = [10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 50000, 100000, 500000, 1000000]
  const distance = choices.reduce((a, b) => Math.abs(a / metresPerPixel - 90) < Math.abs(b / metresPerPixel - 90) ? a : b)
  return { distance, width: Math.min(150, distance / metresPerPixel), label: distance >= 1000 ? (distance / 1000) + " km" : distance + " m" }
}

/** Keep geographic names readable when the same map is shown in a compact viewport. */
export const layoutLabels = (labels: Scene["labels"], pixelsPerUnit: number) => {
  const placed: { left: number; right: number; top: number; bottom: number }[] = []
  const priority: Record<string, number> = { water: 0, place: 1, park: 2, street: 3 }
  return [...labels].sort((a, b) => priority[a.class] - priority[b.class]).filter((label) => {
    const size = label.class === "place" ? 14 : label.class === "water" ? 12 : 11
    const width = label.text.length * size * 0.56, height = size + 3
    const angle = label.angle * Math.PI / 180
    const halfWidth = (Math.abs(Math.cos(angle)) * width + Math.abs(Math.sin(angle)) * height) / 2 + 3
    const halfHeight = (Math.abs(Math.sin(angle)) * width + Math.abs(Math.cos(angle)) * height) / 2 + 3
    const x = label.x * pixelsPerUnit, y = label.y * pixelsPerUnit
    const box = { left: x - halfWidth, right: x + halfWidth, top: y - halfHeight, bottom: y + halfHeight }
    if (placed.some((other) => box.left < other.right && box.right > other.left && box.top < other.bottom && box.bottom > other.top)) return false
    placed.push(box)
    return true
  })
}
