# Automatic world cartography and offline cache

The bounded Svelte map island uses MapLibre GL JS for world cartography, with
the existing SVG layer owning tracker markers, protection geometry and exact
recorded routes. Both renderers share one camera and Mercator frame, including
the clear space reserved for the sidepanel. At compact/medium history widths,
both surfaces occupy the same upper map viewport above the bottom sheet.
Cartography cannot supply tracking
evidence or alter clock qualification.

World maps load automatically. The host proxies only closed OpenFreeMap tile,
glyph and TileJSON paths over certificate-verified HTTPS, with an identifiable
WoTEx Tracker User-Agent. Redirects and arbitrary hosts/paths are rejected. The
provider receives requested map areas and the host IP; service credentials,
Thing IDs, reports and rules are never sent. Data attribution remains visible.

Every web, Pi and native mobile presentation host owns a separate persistent
disk cache under its configured data directory. Browser storage is not required.
Public cartography is distinct from authenticated tracker data and credential
caches. Cached resource delivery still checks the browser session. Dated tiles
and glyphs can be reused offline; the latest planet pointer refreshes daily
online and falls back to its cached version when unavailable. The source/style
must remain consistent with the pinned dated tile URLs.

The default quota is 250 MB. Administrator controls offer 50, 100, 250 or 500 MB,
and an explicitly confirmed cache clear. The cache admits at most 10,000 resources
and 4 MB per resource; oldest resources are evicted within the quota. File writes
are atomic, cache filenames are hashes of admitted paths, and a restart preserves
cached data and the selected quota. Corrupt/non-cache files are not served.

Viewed coverage is opportunistic: unseen regions, new zoom levels and evicted
resources require connectivity. The UI must never claim the full world is
available offline. The bundled attributed Södermalm vectors remain the immediate
and disconnected fallback for their own coverage. Outside usable coverage,
display unavailable context and retain exact reported coordinates in the panel.

Public cartography is cleared through Maps, independently of scope-domain data
deletion. It does not contain private tracker records. Mobile/Pi physical WebGL,
disk-pressure and lifecycle qualification remain release acceptance work.

Sources: [OpenFreeMap integration and provider policy](https://openfreemap.org/quick_start/)
and [MapLibre GL JS](https://maplibre.org/maplibre-gl-js/docs/).
