# Offline cartography contract

`wtr.map-pack.v2` extends the [line-only map contract](map-pack-v1.md) with bounded
areas, road hierarchy and plain-text geographic labels. Hosts admit the entire
document before startup. Rendering this offline pack performs no provider
request. The separate [world-cartography layer](map-cache.md) automatically
loads and caches public tiles; its provider sees requested map areas and host
IP, never service credentials, tracker reports or Thing identifiers.

The closed document has exactly seven fields: `schema`, `id`, `revision`,
`attribution`, `coverage`, `features` and `labels`. Identity, revision, attribution
and coverage retain version-one admission rules.

Each feature has exactly `class` and `paths`. `water_area`, `park` and `building`
are areas; `road`, `major_road`, `path` and `rail` are lines. Paths contain ordinary
`[latitude, longitude]` coordinates within declared coverage. Areas require closed
rings of at least four points and use even-odd filling to preserve holes. Line
paths require at least two points. Limits are 1,024 features, 16 paths per feature,
512 points per path and 24,000 points across the complete pack.

Each label has exactly `class`, `text`, `latitude`, `longitude` and `angle`.
Classes are `street`, `place`, `water` and `park`. Text is one nonempty valid UTF-8
line of at most 128 bytes, without control characters. Angles range from −90 to
90 degrees. Coordinates must lie within coverage. At most 128 labels are admitted.
The format contains no executable styles, HTML, URLs or fetch instructions.

The workspace projects geography through Web Mercator onto a uniform 1440×900
plane, with antimeridian unwrapping. Camera fitting preserves projected aspect
ratio. Boundary previews use geodesic metre-based circles; marker labels stay a
constant screen size. Reports beyond ±85.05112878° remain readable as exact
coordinates in the panel and receive no displaced map markers. The browser scene
has a separate 512 KiB admission budget. Legacy route-chart helpers draw only
line features; workspace cartography draws areas and labels as well.

The bundled Södermalm example is generalized OpenStreetMap data served through
OpenFreeMap/OpenMapTiles, with 927 features and 44 labels. Its separate
`packages/tracker_ui/priv/maps/NOTICE` records provenance, licensing,
source tiles and the dataset hash. The JSON pack is the available derived data;
ODbL attribution remains visible on the map. This regional example is not global
coverage. Outside the pack, the world layer may supply loaded/cached context;
otherwise the workspace explicitly reports unavailable geographic coverage.

The disposable development host loads this pack directly from packaged `priv`
assets and relocates only its synthetic reports into the example region. Browser
private configuration retains its existing 64 KiB total-file budget; this larger
example cannot be embedded there unchanged. Startup options receiving decoded
packs still perform complete map-pack admission. No permission or offline
authority is derived from geographic content.
