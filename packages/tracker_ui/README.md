# WoTEx Tracker UI

Shared LiveView screens over the authorized Tracker service. This package has
no application callback, endpoint, listener or automatic session store.
Hosts own and explicitly supervise those resources.

The application follows WoTEx Lab's compact workspace: a geographic map,
floating board menu, tool rail and contextual side panel. It centers on one
selected tracker. Its four primary journeys are finding the last report,
reviewing movement, setting protection and investigating an alert. Setup leads
through imported/received evidence, ownership review and device configuration.

LiveView owns routes, authority, validated commands and operation receipts.
One Svelte 5 map island owns local pan/zoom, report selection and draft boundary
geometry. Task patches retain that island. There is no SvelteFlow dependency.
MapLibre provides attributed world cartography under the same camera and copied
WoTEx cartographic tokens. Live updates check the service event cursor before
refreshing the map and preserve open drafts and replay snapshots. Public map
resources cache automatically in host-owned persistent storage; the Maps panel
controls quota and clearing. No manual browser map downloads are required.
The frontend foundations are copied into this package from WoTEx Lab; this is
not a shared UI package or a dependency on the Lab application.

Vite compiles the frontend; Phoenix Assets resolves its checked-in manifest.
Browser, Pi kiosk and mobile WebView serve the same hashed files. Node and pnpm
are build tools; production hosts start no frontend development process.

Run frontend checks with `pnpm install --frozen-lockfile && pnpm run check` in
this directory, then run `WOTEX_PATH_DEPS=1 MIX_ENV=test mix check --no-retry`.
After frontend edits, include `priv/static/built/` and the Vite manifest in the
change. Builds clean only their owned hashed-output directory, preserving brand
and icon assets. The generated token CSS must match `DesignSystem.stylesheet/0`.

Compact containers use a bottom sheet; expanded containers use a right panel.
Detailed policies, snapshot identifiers and exact tables remain available through
progressive disclosure. Missing locations and route gaps stay explicit. A map
boundary is a draft: review and confirmation precede a service commit. Cached
results retain their source, age and completeness labels.

Boundary placement, typed coordinates and radius edits share a server-held draft.
A round map handle adjusts the radius directly; exact geometry, polygon input
and advanced evaluation conditions remain available in the panel. Review keeps
the same outline and locks editing until Change conditions is chosen. A verified
save retains a solid outline; an interrupted reply displays an unknown outcome
until its receipt is checked. Reopening the operation URL recovers the verified
definition. Invalid geometry clears the preview instead of retaining an obsolete
boundary. None of these states confirms device contact or a current position.
Compact editing and review keep their main actions visible in a sticky footer.
Task transitions focus the new heading and reset the panel scroll; field edits
within a step retain their focus and scroll position.

Tracker's editable Figma journeys live in
[02 WoTEx Tracker — Application](https://www.figma.com/design/oNkOpwmsUvZUyGUrlhZdVD?node-id=1-231).
The file lives in the WoTEx group alongside Lab and Brand. Its Guided journeys
and Tracker components pages reuse the original remote Compact components and
variables. See the
[implementation plan](https://github.com/wotex-project/wotex-tracker/blob/main/docs/plans/lab-frontend-and-figma.md) for source
mapping and design organization.

The shared `/safety` page is available without an account so the unwanted-tracker
limitation and response guidance do not depend on service availability or
authorization. It identifies the implemented enrollment, access, audit and
retention controls without presenting operator confirmation as hardware identity
or claiming phone-vendor-scale detection. Hardware-specific anti-stalking
qualification remains open.

The first workflow covers sign-in, bounded asset and observation lists,
single-file Observation JSON capture import in Setup, evidence inspection,
confirmed enrollment, later observation association, explicit Thing updates,
retained measurements, resource history and per-asset measurement graphs with
an exact table. Retained position projections appear on overview, asset-detail
and state-history surfaces when supplied; an empty collection remains explicit.
The workspace plots the selected tracker's latest claims over the operator's
bounded map pack. Each claim retains its source, exact coordinate, uncertainty
and report/fix times; selecting one never creates a canonical position. No
position means no marker. Missing cartographic coverage stays explicit. The
same geographic scene is used in the browser, Pi kiosk and mobile WebView.
An asset route screen submits the service's closed replay policy, draws only its
page-local segments in a coordinate plot and pairs them with exact points,
rejections, exclusions and gap details. The screens do not choose a canonical
source, road-match a route or claim current connectivity. Unsupported positioning
and Actions are identified honestly.
An asset trip screen pages exact retained `trip.started`, `trip.stopped` and
`trip.interrupted` alerts newest first. It displays effective, confirmation and
recording times inside a selected half-open UTC range, defaulting to the 30 days
ending just after the latest retained state. Readers can choose an explicitly
fixed display offset and exact millisecond or decimal-second intervals; fixed
offsets are not presented as daylight-saving-aware timezones. The screen pairs
endpoints only when both are visible on the same snapshot page and never invents
a missing stop, distance or cross-page trip. Previous/next navigation is
retry-safe. Export reauthorizes and reproduces the displayed page, then emits
bounded public JSON with the selected window and presentation metadata but
without either service cursor. Stop and interruption rows link to a dedicated
final-distance screen. That screen accepts only the service's closed public
summary, shows exact centre/lower/upper metres, complete or partial status and
every included/excluded adjacent segment, and never reconstructs a route in the
browser. Refresh retains a valid summary across temporary failure. Export
reauthorizes the exact Thing/trip request, requires the immutable identity to
match and emits bounded JSON without service cursors or private input identities.
Readers can select the same closed fixed-offset timezone set as the event
timeline and show distance in metres, kilometres or international miles.
Converted values are labelled as display-only and rounded to three decimal
places; canonical metres remain visible and unchanged. The export records the
fixed offset, distance conversion and rounding declaration with the exact
canonical summary.
The asset page reads declared scalar Properties from the authorized committed
service snapshot, with no physical-device freshness claim.
Its Interactions page projects validated Thing Action declarations without
rendering their Forms, endpoints or credentials. Only bounded primitive input
schemas are editable; unsupported constraints remain visible but cannot be
submitted. An `interact` grant, the exact Thing generation, a stable operation
reference and a second explicit confirmation are required before the page sends
one invocation request. A timeout or disconnect never causes an automatic
retry. Reconnect and manual checks use the separate durable Action-status read,
and queued or protocol-accepted work is never described as device completion or
a physical effect.
Asset cards now read each latest committed state separately. They show retained
measurement values, position source/uncertainty and provenance, distinguish
unprovisioned from temporarily unavailable summaries, and make no
live-connectivity claim. The asset page retains each position claim separately
with qualified fix/receiver times, and state history shows the same redacted
projection beside measurements.
Provisioned cards also list the committed status of each defined rule, read in
one snapshot per asset, and mark low, overdue, degraded or outside statuses as
needing attention. They separately show armed, disarmed, unknown, unavailable or
unsupported arming state without treating missing state as disarmed; a failed
status read keeps the readings visible. The
protection page shows the same status beside each definition.
Readers can list retained saved definitions and rerun them under current
authorization. An administrator can save a displayed query with a fixed or
rolling window, edit or delete it, and combine compatible saved series into a
new exact-table dashboard. Every saved dashboard displays a credential-free
relative sharing link. The link grants nothing: a recipient signs in separately,
loads the definition under current same-scope read authority and reauthorizes
each query run.
The Protection page lists the committed status of heartbeat, battery,
transport-health, motion and geofence rules through the read-only service
projection, and each rule page pages its retained evaluation history. These
pages show no position evidence and do not directly change rule status.
A provisioned asset's protection page lists its live rule definitions with
their revision and stored settings, linking each to its rule status. An
administrator can add a heartbeat, low-battery-voltage, motion/trip or geofence
rule there until the asset has eight definitions. Once a motion definition
exists, the administrator can also bind an event-only suspicious-movement rule
to its exact revision, choose fact-age and unknown-owner handling, and review,
edit or delete that definition without inventing a current status. Motion and geofence forms keep
event-time, lateness, sequence, uncertainty and gap choices explicit; geofences
accept closed circle or polygon geometry. Position rules state that a bundle must
contain exactly one position because this UI does not invent source selection.
The same page lists, newest first and ten at a time,
the alerts recorded by those definitions, with a bounded path back to newer pages. The form captures the scope generation, keeps an operation
reference in the address, derives the rule ID from it and verifies the saved
definition's asset before reporting success. The service evaluates the rule;
the page sends no notification. A rule page shows its service definition and
lets an administrator prepare an edit or deletion with the same generation check
and recoverable operation reference. Parameters that cannot round-trip exactly
through the browser fields are not offered for editing, so a save cannot silently
round or replace policy content.
An asset with a motion definition links to a dedicated arming page. Readers see
the closed committed state; administrators prepare an armed or disarmed change
with a stable operation reference, current-generation check and explicit
confirmation. Lost replies are recovered from the receipt and reported as
committed only after an identity-matched state read. The page repeatedly states
that this service fact does not contact the tracker, perform a physical Action,
or confirm notification delivery. Committing the fact can cause the service to
reevaluate a live suspicious-movement binding atomically; the browser neither
performs that evaluation nor dispatches its resulting alert.
The adjacent owner-presence page gives readers the same exact reviewed public
state and lets administrators submit one complete bounded
`wtr.policy-fact-sample.v1` JSON document associated with the asset. A stable
operation reference exists before the file is selected, explicit confirmation
is required, and a lost reply is recovered from the receipt plus an
identity-matched public-state read without resubmission. The complete private
fact is validated and passed directly to the service without entering LiveView
assigns. Missing evidence remains unknown, and importing a fact does not claim a
fresh physical detection or qualify its source.
The Protection page links to a newest-first alert list. Each alert page shows
the recorded status change, rule, the asset of a defined rule or that the host
manages the rule, evaluation mode and dispatch restriction, and
lets an administrator acknowledge a live alert once through a prepared operation
reference. Suspicious-movement alerts additionally show the reviewed historical
movement, arming and owner-presence conditions without private fact or evidence
identities. Replay alerts are marked as needing no review.
The Activity page pages the changes committed with the browser's credential in
the last seven days, newest first, describes each from its receipt data and
links the asset, observation, dashboard or alert it changed.
This is not full application, Pi or mobile acceptance.

The target setup page explicitly selects TAT140 or ATC700. TAT140 retains its
separate SMS/USB and associated EYE Sensor workflow. ATC700 uses its own
password-only SMS contract and reviewable TCT plan for manual APN, the primary
TCP endpoint, Codec 8 Extended and AVL server confirmation; it exposes no EYE
Sensor or BLE gateway controls. All cellular credentials and generated commands
remain transient LiveView state and can be cleared without a service mutation.

`Wotex.Tracker.UI.Local` calls only the public authorized service facade.
For Property reads it creates a bounded Runtime request context before calling
that facade.
`Wotex.Tracker.UI.Sessions` keeps bearer credentials in bounded server memory;
browser cookies and LiveView session payloads carry an opaque session identifier.
Every service request rechecks authority. Logout destroys the presentation
session; service credential revocation also rejects existing views. The Access
page lists the live browser sessions on this server that hold the same
credential and scope, by start and expiry time, and ends another one on request
without revoking the credential; session identifiers never reach the page. The Access
page lets an administrator revoke their current service credential with a
generation check and explicit confirmation. An uncertain commit redirects to
sign-in with the operation reference so it survives the revoked session.
Administrators also see the scope's configured credentials with principal,
permissions, expiry and revocation status, and can revoke another active
credential. That flow keeps the credential ID and an operation reference in the
address, requires confirmation and counts a committed receipt only after the
reloaded inventory shows the credential revoked.
The same page lists the current principal's registered notification
installations without provider tokens. An administrator can remove one after an
explicit warning and generation check; lost replies retain the operation
reference and count as committed only after the refreshed principal-owned list
no longer contains that installation. Removal stops future push delivery to that
installation without deleting canonical alerts, and the app may register again.
Administrators also see the service's bounded successful-access journal newest
first. Each row identifies the principal, configured credential, required
permission, closed service activity and receiver time, while omitting bearer
credentials, request bodies and resource identifiers. The page discloses the
coverage start, fixed 30-day/10,000-entry bounds and whether older entries were
discarded. Readers never receive the journal, and a failed or malformed later
page does not replace the last admitted snapshot.
An administrator can remove an enrolled asset from its detail page. The removal
page states that the asset, its state and its rule definitions leave current
views while history, evidence and alerts remain, then requires a prepared
operation reference and confirmation. Success is reported only when the receipt
names the asset and its enrollment is no longer readable.
The Privacy page gives administrators exact retained primary-store and preserved
security-record counts. It states that backups, offline exports and already
remote publications are outside the deletion claim. Deletion captures a fresh
scope generation under a stable operation reference and requires the literal
confirmation phrase. A committed receipt counts as success only after the page
rereads the matching deletion marker and the minimal retained rows. Lost replies
remain recoverable without resubmission. Readers neither request nor render the
counts or destructive form.

The host supplies a `Wotex.Tracker.UI.Client` implementation and explicitly
starts the session store. The local adapter resolves the current service for
each request, so a restarted store is not cached in a view. The standalone app
host owns the endpoint, PubSub, session supervision and private listener
configuration; this package imports no host modules.

`Wotex.Tracker.UI.Remote` maps the same closed action vocabulary onto the
versioned HTTP service. Production origins must be explicit HTTPS origins;
numeric loopback HTTP is available only through an explicit test/development
option. The adapter verifies TLS against the host trust store, admits bounded
requests and responses, follows no redirects and retains no credential. A
mutation is sent once with its stable idempotency key. Transport or malformed
response ambiguity returns `unknown` with that operation ID so the caller can
recover through the durable receipt or Action-status resource instead of
automatically repeating it.

Capture import, enrollment, association and provisioning acquire a stable operation reference
in the page URL before exposing a submit control. Reconnect checks the durable
receipt, including its resource identity. An unknown outcome is shown explicitly
and does not permit an automatic repeat. Setup accepts one `.json` file of at
most 256 KiB and passes its decoded Observation envelope to the authorized
service admission contract. It does not scan a device or create a capture.
Views retain only bounded presentation snapshots; authority and canonical state
remain in the service.

Run the complete local gate from this package directory:

```sh
WOTEX_PATH_DEPS=1 MIX_ENV=test mise exec -- mix deps.get
WOTEX_PATH_DEPS=1 MIX_ENV=test mise exec -- mix check --no-retry
```

Phoenix and LiveView JavaScript assets are served locally from the pinned
dependencies. The small repository hook reports disconnection and loading;
there is no separate JavaScript framework or asset-build runtime. The ordinary
package archive contains its Elixir modules, CSS and hook, with no endpoint or
test helpers. Root and service-only consumers do not depend on this package.

The first cohort exercises real authorized services, duplicate prevention,
lost-reply recovery, revocation, read-only denial, upload bounds, bounded
lists/history, CSRF protection and credential custody. Device discovery and
capture, qualified physical owner-presence acquisition, physical notification
delivery, qualified physical Action/device interaction, hardware anti-stalking
mechanisms and physical cross-surface map/accessibility acceptance remain
subsequent work. A responsive browser view does not qualify a mobile or Pi
application.

The test cohort applies one semantic document audit to 20 primary shared routes.
It requires an explicit document language, one main landmark and page heading,
ordered headings, unique IDs, valid ARIA references, labelled controls, named
actions and regions, table captions, and accessible graphics. Negative fixtures
prove each failure class. This automated baseline does not replace keyboard,
screen-reader, contrast, zoom, touch or gesture acceptance on the physical web,
Pi and iPhone surfaces.

For configured cellular trackers, History uses the automatic per-record archive
and defaults to the latest recorded UTC day. A custom calendar, chronological
movement/gap rows, map selection and exact report inspector form one guided
journey. Device-reported time is labelled unverified; trusted-only and explicit
receiver-when-absent policies remain available without changing rule qualification.
The bounded map scene v4 carries public report times and closed replay commands.
The Svelte player animates continuously between eligible reports at 1×/10×/60×,
labels intermediate positions as estimates, stops at gaps, supports exact-report
stepping/scrubbing and pauses on lifecycle or page-identity changes. Follow shares
the visual clock; ordinary server acknowledgements do not refit the map. The
marker has a slow breathing halo. Reduced motion keeps exact steps and a static
halo. No interpolated coordinate enters a report, export or protection rule.
Public report anchors resolve deep links beyond the first 100-report page;
continuation cursors stay server-side. Mobile availability and route pages share
the existing bounded, credential-leased map cache. Alerts open their authorized
recorded day with explicit context and paused playback.

The compatible v1 route-history screen for other retained evidence defaults to a
one-day UTC window ending after the latest retained asset state. Readers can
choose trusted-fix/receiver fallback,
valid/suspect quality, adjacent time/distance gaps and a bounded page size. Its
SVG uses separate paths for service segments and the short antimeridian delta;
keyboard-operable controls pan, reset and zoom the bounded view at fixed levels.
Its latitude/longitude graticule labels the displayed geographic extent and
normalizes unwrapped antimeridian values back to east/west longitudes. The
viewport resets when its query or page changes and never changes the underlying
evidence. A host may admit one closed `wtr.map-pack.v1` line pack or
`wtr.map-pack.v2` cartography pack containing
attributed streets, buildings, parks, waterfronts and geographic labels. The
workspace uses a uniformly scaled Mercator projection and geodesic metre-based
boundary previews. The packaged Södermalm example and its separate ODbL notice
are in `priv/maps`; loading the pack itself requires no network request.
This bundled context is used only within its declared offline coverage. The
workspace's independent MapLibre layer streams attributed world tiles through
the host proxy and automatically persists viewed resources as described in the
repository's `docs/contracts/map-cache.md` contract. Unseen or evicted areas
require connectivity. No road matching occurs, and visual interpolation cannot
create evidence between reports. Missing or ambiguous
materialisations and rejected samples remain visible. Previous/next navigation
reloads every page under current authority, retains the displayed page on
temporary failure and never connects coordinates across pages. Page export
reruns the exact cursor-bound request under current authority, requires the
displayed content identity and downloads a bounded cursor-free JSON document.

The analytics screen builds a closed absolute UTC query for one retained asset
using a currently recorded numeric measurement and unit. It restricts the
aggregation and bucket vocabulary, delegates validation and execution to the
authorized service, and shows the snapshot, qualified/excluded counts and only
observed buckets. Cumulative movement and sequence counters default to `last`;
the shared query contract also rejects a forged `mean`, including one proposed
by an optional model adapter. Line, area and point views keep gaps separate, expose exact
bucket details in the table and offer keyboard-accessible time-window controls.
The quality selector allows valid, suspect, or both admitted qualities; invalid
readings remain excluded. A saved query retains the selected quality filter.
The save control prepares a stable operation reference in the URL, captures the
current scope generation and submits the admitted query plus visualization
through the authorized service. The window policy can be a fixed time range rerun on the latest
data, a rolling window, or an incident snapshot of the exact displayed result;
the service refuses a snapshot when a commit superseded the displayed result. It verifies a committed receipt against the
saved definition's asset series and suppresses duplicate writes after an
uncertain reply. After a successful unsaved query, any reader can opt into
follow mode. It checks the committed scope cursor every 5 seconds, reruns only
after a commit and preserves the selected duration while moving the absolute UTC
window to the asset's newest retained state. A temporary failure retains a
marked stale result for retry; current denial clears it. Manual queries and
historical navigation stop following. General dashboard composition and a
recorded live public-provider prompt run remain open. An administrator can also
edit a saved dashboard's title and view or delete it with a generation check and
recoverable operation receipt.

An enabled host also exposes administrator-only operational history. Its closed
one-, five- and fifteen-minute windows plot discrete telemetry measurements by
elapsed UTC time without joining samples. The collector response pins the epoch,
window and high-water mark across exact 25-row table pages. The graph is capped
at 1,000 retained samples and visibly reports any earlier matching samples that
remain available through those pages.
The browser adapter marks a socket attempt as a reconnect only after the same
in-memory LiveSocket has opened once. The host operational bridge stores only
its duration and closed surface/kind/outcome labels; reloads remain initial
connections and socket parameters are never retained.
Saved dashboard pages can follow committed changes while open. They check the
scope's committed event cursor every 5 seconds and rerun the query only after a
commit, from a snapshot cursor taken before the run; a rolling window also
reruns every 30 seconds. A failed check or run keeps a marked stale result and
retries on each later check, and the result clears immediately when the
definition or read grant disappears. Push delivery without polling and
cross-surface acceptance remain open.
Executed analytics and saved-dashboard results can be downloaded as their exact
closed JSON documents, including snapshot and result identity, time bounds,
units, exclusions and gap policy. The browser creates the file locally from the
current authorized LiveView result rather than making a new query.
The Dashboards page also lets an administrator select two to eight compatible
saved definitions. Their measurement, unit, query settings and window must
match, and their series must be distinct. A generation-checked save creates one
new multi-series query with an exact table. Its stable operation reference
supports recovery after a lost reply; a reader can run but cannot create it.
Editing that definition to a line, area or points view plots its series on one
scale. Each series retains an exact table, and absent buckets remain gaps.
Any reader can also switch the displayed saved result among table, line, area
and points without changing its definition or rerunning the query.
