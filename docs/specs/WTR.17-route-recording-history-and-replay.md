# WTR.17 Route recording, history and replay

## Status and scope

Implemented locally on 2026-10-24: the per-record archive, v2 history API,
guided history and timed player have executable service, HTTP, frontend and
LiveView acceptance. See the [evidence ledger](../evidence/implementation.md)
and [delivery plan](../plans/route-recording-history-and-replay.md). Physical
tracker, Pi display/touch, iPhone lifecycle and distribution qualification
remain separate gates.

This contract owns automatic recording, historical movement discovery and
read-only playback for **one selected tracker**. It refines WTR.01, WTR.05,
WTR.06, WTR.07, WTR.08 and WTR.15. Tracker remains its own application. Copy
WoTEx Lab's controls and tokens into Tracker; do not extract a UI package or
introduce SvelteFlow. Keep the [editable designs](../plans/lab-frontend-and-figcraft.md#figcraft-workspace)
in their own local FigCraft file.

## Original problem and compatibility boundary

`Service.Import` durably retains each admitted observation and its decoded
evidence. `Materialize` writes Thing evidence only for the currently selected
enrollment observation. `RouteHistory` pages those Thing evidence versions and
accepts exactly one position per bundle. Therefore subsequent cellular uploads
were not automatically discoverable as Thing route history, and an ordered AVL
upload containing several positions can be labelled ambiguous. These are
recording/discovery defects. The new archive resolves them without changing
the retained v1 materialisation-history semantics.

Teltonika position claims currently declare an untrusted device fix clock.
The existing `trusted_fix` and `trusted_fix_or_receiver` policies correctly
reject that clock; fallback is allowed only when fix time is absent. A new UI
MUST NOT relabel those claims trusted or quietly change either policy.

## Product decisions

1. Recording is automatic at durable ingest. Opening the application, selecting
   a date or pressing Play is never required to retain a report. There is no
   misleading Start recording button that suggests the phone controls tracker
   reporting. The panel says “Reports are saved when this service receives them.”
2. A recorded report, a displayed movement segment and a confirmed trip are
   different objects. A segment is a bounded sequence of eligible reports; it
   does not establish an actual journey or a motion-rule trip. Only retained
   trip events can give a row a confirmed trip label.
3. The default personal-tracker view may use device-reported time, visibly
   labelled **Device time · unverified**. Trusted-clock analysis remains an
   explicit alternative. Displaying a report never qualifies it for geofence,
   motion, distance or alert decisions.
4. Playback selects exact reports and animates a presentation marker continuously
   between adjacent eligible reports in the same segment. Interpolated positions
   are estimates for viewing; they are never persisted, exported as reports or
   used for rules. Lines are not directions, road matching or proof of travel
   between their reported endpoints. Missing evidence remains a visible break.
5. A map, chronological history panel and compact player form one journey.
   Advanced evidence belongs in disclosures, not the primary route-selection
   flow. The exact accessible report list remains available without the island.

## Recording and association invariants

| ID | Required behavior |
| --- | --- |
| REC-01 | The observation, decoded evidence, recording index and durable receipt commit atomically. An accepted protocol acknowledgement covers that committed unit. Injected failure leaves all or none of it. |
| REC-02 | Every decoded protocol record retains its own index, fix time, receiver time, position candidates and source evidence. Two AVL records with one candidate each are two reports, not one ambiguous report. A single record with multiple candidates stays ambiguous; do not choose a source by array order. |
| REC-03 | Repeating a retained ingress operation is idempotent and adds no archive rows. A distinct reception remains distinct unless the transport supplies an admitted duplicate identity. Timestamp equality and coordinate equality alone never deduplicate captures. |
| REC-04 | Archive lookup uses a private, scope-bound configured-source key. A keyed routing digest establishes configured routing, not physical device authentication. Raw IMEI, MAC, digest, evidence IDs and credentials never cross the ordinary public route boundary. |
| REC-05 | Reading a Thing's archive requires a retained operator-confirmed association to that source and a current read grant in the same scope. Ingest authority cannot enroll a Thing, change ownership or broaden grants. No whole-store source scan or cross-scope lookup is allowed. |
| REC-06 | Association epochs have immutable source binding, opening generation and optional closing generation. The initial enrollment capture is included. Subsequent reports are attributed only within that epoch. Replacement/reassociation closes the old epoch and opens a new one atomically; historical reports keep their original attribution. Never attach all older captures merely because a source identifier matches. |
| REC-07 | One configured source has at most one active Thing association per scope. Concurrent competing enrollments fail with a conflict. Reusing a source after unenrollment cannot give the new Thing the previous Thing's history. Old epochs remain distinguishable in authorized retained history. |
| REC-08 | Malformed packets remain rejected according to the owning adapter. An admitted record with no position is retained as a missing-position record; it cannot inherit an earlier position. An unresolved profile retains capture evidence and an explicit unavailable recording state. |
| REC-09 | Browser closure, host restart and radio reconnection do not lose committed history. Receipt recovery after a lost acknowledgement must not add a second recording. A failed archive write prevents an accepted durable receipt. |
| REC-10 | Retention and deletion include the archive, indexes, association references and derived cache. Expired evidence yields explicit unavailable coverage and a segment break. Index rows may not claim replayable data after their source evidence has expired. |

The archive is an Elixir service concern. Add a dedicated, versioned SQLite
recording index under the existing transaction owner rather than duplicating
Thing materialisation on each upload. Each index entry references an immutable
observation plus a decoder-record boundary and records the profile/decoder
revision needed to validate it. The original evidence remains authoritative.
Store projected lookup times and eligibility as derived index fields, with
indexes scoped by source/association epoch and event time. Do not use a growing
JSON array, browser localStorage or a second recording process as storage.

Epoch membership uses committed capture generation, not the device's claimed
fix time. A delayed packet received after source replacement cannot reopen a
closed binding. The initial capture is an explicit enrollment reference; it is
the only pre-opening-generation exception. Reading history and playing it are
read-only operations and MUST NOT trigger rules, enqueue Actions or send alerts.

Legacy restoration is explicit and idempotent: association can restore its one
selected saved capture, containing at most 100 records, from immutable decoder
output. The schema-10 migration itself invents no old source intervals. A
separate indexed-generation field keeps restoration out of older snapshots.
Only captures justified by retained association epochs may be attached. If old
data cannot prove the association interval, offer its existing evidence view
and disclose that automatic historical attribution is unavailable. Never
manufacture association history to make an attractive demo.

## Time, ordering and segment rules

Preserve receiver UTC milliseconds separately from device fix UTC milliseconds,
clock qualification, sequence/record index and ingest generation.

| Requested basis | Eligible event time | Required disclosure |
| --- | --- | --- |
| `trusted_fix` | Qualified fix at or before reception | Trusted fix |
| `trusted_fix_or_receiver` | Same qualified fix, or receiver time only if fix is absent | Fix or Receiver on each report |
| `reported_fix` | Present, admitted device fix at or before reception, with its actual trust retained | Device time · unverified when the clock is untrusted |

`reported_fix` is a new explicit display policy; do not add it silently to the
old versioned request. A future fix is rejected with `fix_after_reception`.
Absent fix time under `reported_fix` is `missing_fix_time`. Changing the basis
starts a new snapshot and resets playback. The reported-time mode cannot feed
trusted policy evaluation or overwrite a position claim's clock metadata.

Order eligible reports by `(event_at, received_at, capture_generation,
record_index, candidate_ordinal)`. Stable public pseudonyms break any remaining
tie. Late uploads are inserted at their event time in the next snapshot, not
spliced into playback already in progress. Equal-time reports have deterministic
order and zero elapsed interval; preserve each distinct report.

Apply the selected quality policy before drawing a segment. Every rejected,
missing, ambiguous, expired or association-changing report breaks continuity.
So does an adjacent event-time or centre-distance gap exceeding the selected
limits. Defaults are 30 minutes and 10 km, both visible under Evidence settings.
Distances are geodesic endpoint distances, never a road distance. A source/epoch
boundary always breaks continuity even if coordinates and timestamps coincide.
Stationary eligible reports remain reports; do not invent a trip or stop from
visual clustering. Antimeridian segments use the short geographic delta.

Window filtering is half-open `[from_at, to_at)` using the requested basis.
Non-eligible records retain their declared time where valid; otherwise use
receiver time to place the rejection, explicitly marked. Adjacent page boundary
metadata is bounded and may identify a continuation, but a response MUST NOT
draw or calculate a line to a point absent from that response.

Use UTC for storage, filtering and identity. The first implementation keeps the
existing explicit UTC presentation; a date means a UTC day, stated beside its
picker. Timezone selection may offer the service's supported fixed offsets,
clearly labelled as fixed offsets. Do not imply daylight-saving support until
IANA timezone conversion and ambiguous/nonexistent local-time cases have their
own accepted implementation and tests. Changing display offset never changes
the persisted UTC interval or replay ordering.

## Versioned service contract

Keep `wtr.route-page-request.v1` and its existing materialisation semantics
backward compatible. Add `wtr.route-history-request.v2` over the recording
archive, using the authorized service/client/HTTP boundary. Its closed fields:

| Field | Constraint |
| --- | --- |
| `schema` | Exactly `wtr.route-history-request.v2` |
| `thing_id` | Admitted Thing identifier |
| `from_at`, `to_at` | UTC milliseconds, increasing; maximum 31 days per request |
| `event_time` | Exactly one of the three bases above |
| `qualities` | Nonempty unique subset of `valid`, `suspect`; default `valid` |
| `max_gap_ms`, `max_gap_m` | Existing admitted route-policy bounds |
| `page_size` | 1–100 report records, including excluded/rejected records |
| `direction` | `forward` or `backward`; changes require a new traversal |
| `cursor` | Null for a new immutable snapshot, otherwise opaque continuation |
| `anchor_report` | Optional null or exact public report ID; starts an inclusive indexed traversal at that report within the authorized window. Continuations retain this binding. |

The result `wtr.route-history-page.v2` contains Thing, snapshot generation,
window, policy, ordered records, separate eligible segments, gap reasons,
coverage, content identity and an optional cursor. Each public record contains
an opaque ID, association-epoch pseudonym, index ordinal, receiver time, fix
time/qualification, selected event time/basis, eligibility/reason and the
redacted candidate positions already admitted by the service. Each eligible
point additionally has source, quality, accuracy kind and horizontal accuracy.
Closed schemas reject unknown fields and malformed scalar types.

Coverage distinguishes complete-for-this-window, more-pages, page-only,
unattributable-legacy-data and no-reports. Deletion invalidates retained cursors;
damaged retained documents fail as unavailable storage. Administrator retention
and selective deletion scrub route-history position copies and retain minimal
position-free markers with `history_expired` or `history_deleted`. Surviving
endpoints never reconnect across these markers. Operational source evidence,
backups and already exported files have separate privacy policies; the controls
must state this scope explicitly.
An empty eligible route may still have
rejected/missing records. An empty service response must never produce a demo
route. A daily availability summary counts retained report records for discovery;
usable segments are calculated only for the loaded page. It shares the window's
scope, association and clock policy and never fabricates trips.

Cursors bind instance, principal, scope, Thing, association snapshot, complete
filter policy, direction, page size, generation and last ordering tuple. Preserve
the service's seven-day cursor expiry. Reauthorize every page/export inside its
database read snapshot. Revocation wins over a valid cursor. New ingest never
changes a pinned traversal. At most 100 indexed report records and 1,000 total
decoded claims are admitted per page; enforce a 1 MB public response/page-export
limit. The separate complete-window export has the larger bound below. Reject
excessive output with a typed limit result, never silent truncation.
Time-window lookup must use the index, not read all historical evidence first.

Export is an explicitly requested, reauthorized JSON page with content identity,
policy, clock qualification, coverage and gap disclosures, without bearer token,
continuation cursor or private identities. The complete-window export traverses
all pages at one generation, reauthorizes each read, reconstructs continuity
across page boundaries and returns `wtr.recorded-route-export.v1`. Its limit is
2,000 reports and 3 MB; excess returns `export_limit`, never partial success.
The UI offers **Export complete day** separately from page export. Whole-window
exports omit any anchor/continuation from the displayed page. A page download
must not imply completeness.

### Retention and deletion operations

`POST history_retention` sets `retention_days` (1–3650, or null for manual
deletion) for an enrolled Thing, using expected generation, administrator
authority and an idempotency key. The UI offers common durations and clearly
states that enforcement uses receiver time. Expiry runs during mutations, reads
and the host retention timer, including after restart.

Changing retention expires previous recorded cursors so clients cannot continue
under a replaced retention setting. Its current private privacy revision uses one
bounded metadata row per Thing; periodic expiry does not append revisions forever.

`POST recording_deletions` accepts Thing, a half-open receiver-time interval
(at most 366 days), expected generation and the exact confirmation
`delete route recordings`. The guided UI reviews the selected UTC reception day
before committing. Removing positions advances the privacy revision and expires
old recorded cursors in the same transaction. Compatible v1 reconstruction from
operational evidence is unavailable for a Thing after route removal; clients
must use v2, which preserves the erased-report gaps. Operational evidence remains
subject to the separately disclosed scope privacy operation.

### Live projection

Configured cellular uploads resolve only the source's active association epoch.
A matching provisioned Thing receives current state, battery/measurement values,
last reception and decoded evidence at the upload's commit generation. Existing
protection definitions evaluate the final record of the same admitted batch;
clock qualification is never promoted by map display. Rules, alerts, notifications,
current projection and archived records commit atomically. Ingest authority cannot
enroll a Thing or edit a definition. A receiver observation older than current
state remains archived and cannot regress current state or protection state.
Missing final fixes clear the current position instead of borrowing an older fix.
Reassociation requires provisioning the new binding before it can update live
state. `binding_observation_id` preserves that distinction from the latest report.

## Agent-grounded history

WTR.11/15 conversational history uses this archive, snapshot and player, never
a second history store or model-generated route. Resolve the exact authorized
Thing/association epoch, window and time basis before reading. Clarify local-day
requests with explicit supported UTC/fixed-offset bounds; do not assume IANA/DST
support or the timezone of another project or computer. Unverified device time
remains unverified; a no-fix report cannot inherit a previous coordinate.

Explain the distinction between retained reports, displayed segments and native
confirmed trips. Display-only interpolation between eligible adjacent reports
is allowed by this contract; it is not persisted/exported as an observed report
or used by the model to invent distance, causation, evidence or alerts. Source
gaps, late uploads, retention, rejected positions and epoch changes keep their
original meanings. New data enters a subsequent snapshot, not an active replay.

An answer/report binds its source snapshot, exact report references, time basis,
coverage/exclusions and units. Reauthorize source access and explicit model
disclosure before hydration or delivery. Complete-window export keeps the
existing 2,000-report/3 MB bound and returns `export_limit` rather than a partial
file or automatic paging workaround. Links/exports carry no cursor or private
source identifier. Deleted/expired positions invalidate derived agent references
and cached renderings without claiming to erase existing external copies.

Acceptance compares native and assistant-selected history, checks ambiguous
windows/epochs, stale/corrected sources and revoked cached answers, and proves
that replay and explanatory interpolation create no live alarm or device action.

## Guided history and map journey

The user opens **History** from the same WoTEx menu/rail or from an alert. Keep
the map while opening the panel and fit reported evidence within its clear area.
On first entry select the latest day
with recorded data; a calendar selection opens that day even when empty. Alert
entry reauthorizes the alert, opens its recorded UTC day and highlights the alert
context without starting playback or asserting an unproven alert location.
URL state includes Thing, UTC day, basis, optional alert context and
selected public report/segment; opaque service cursors stay server-side.

The step indicator follows the panel being read. Opening an exact report
sets **Inspect reports** as the current step. Back to movement restores
**Review movement**. Keep exactly one `aria-current="step"` in the indicator.
A report with no usable position remains inspectable. Do not join the
segments on either side of the gap.

| Panel level | Contents and behavior |
| --- | --- |
| History | Date heading, previous/next day, Today/date picker, recording explanation, clock badge, chronological movement rows and explicit gaps. Days with data are discoverable. |
| Selected segment | Start/end times, elapsed time, report count, sources/quality, Play, first/last report, exact reports and gap reasons. Clicking its map line selects the same row and fits that segment with panel padding. |
| Selected report | Exact reported coordinate, fix/receiver times, clock status, source, uncertainty and quality. Clicking a waypoint selects and scrolls to the same report. Back returns to the segment at the preserved camera/playhead. |

Rows use a restrained vertical timeline: time at the left, small route endpoint
icon, useful segment summary and a clear selected state. Confirmed trips may be
linked as event-backed annotations. Do not use delivery statuses from the visual
reference, fleet avatars, oversized cards or unsupported place/address names.
Coordinates or retained map labels are acceptable until a real geocoder exists.

Map styling follows the supplied reference: quiet streets/buildings/water,
readable sparse labels, strong teal selected route, subdued other eligible
segments, small waypoints and distinct start/end symbols. Route ink has a thin
surface casing and round caps/joins. Unavailable intervals have a gap indicator
and no connecting stroke. Rejected candidates cannot look like accepted points.
Map-only semantic colors coexist with copied WoTEx control tokens in Light,
Dark and Contrast. All roads' casings render before road interiors so crossing
streets cannot appear as disconnected outlined capsules.

Tracker and playback markers are concentric symbols whose visible centre is
the reported coordinate. Accuracy/protection circles share that anchor; a label
must not move it. Selected-report style differs from last-reported-device style.
Fit calculations reserve the actual side-panel/bottom-sheet footprint, preserve
geographic scale and never put the selected point behind the panel.

## Player state machine

| State | Entry and allowed transitions |
| --- | --- |
| `empty` | No eligible reports; explain missing/rejected evidence. Play disabled. |
| `ready` | Valid page/segment selected, playhead at its first actual report. Play → `playing`; selecting/scrubbing → `paused`. |
| `playing` | Advance between actual reports using monotonic elapsed playback time. Pause → `paused`; final point → `ended`; a discontinuity → `gap`; page/policy change → `loading`. |
| `paused` | Freeze the visual playhead, selected actual report and camera. Play resumes from the same fraction; step/scrub select actual reports and restart selects the first report. |
| `gap` | Pause at the last available point and explain the reason/duration. “Continue after gap” explicitly selects the next segment's first report; never animate across it. |
| `ended` | Remain at the final report. Replay restarts the selected segment; no automatic loop or page fetch. |
| `loading` | Pause and disable advancement until an authorized new snapshot/selection is validated. Preserve the previous result with a loading label. |
| `unavailable` | Denied/revoked/expired authority clears coordinates and playback. Temporary network failure preserves only an already authorized result with its age and pauses. |

Controls: Play/Pause, previous/next actual report, restart, a labelled report
scrubber, speed options 1×/10×/60× and an optional Follow control. All selects
use copied, styled listboxes with arrow keys, typeahead, Escape and focus return;
no native OS select popup. Controls require accessible names and status text.

Timing uses actual event-time differences divided by speed, accumulated against
a monotonic clock. Do not use one fixed interval per point or cap long waits
silently. Display next-report delay. Gap traversal is explicit. Equal-time
records remain individually step-selectable. Exact selection stays on the last
actual report until the next timestamp; a separate visual playhead interpolates
projected map coordinates in proportion to elapsed report time. Its UTC clock
and scrubber advance continuously. Pause freezes that visual fraction. Never
animate across a gap, source change, page boundary or non-increasing timestamp.
Follow uses the same visual position for the camera on each animation frame.
Ordinary server acknowledgements must not refit the route or recreate the map.
While playing, report-selection notifications are limited to four per second;
pause, explicit selection and the final gap/end selection remain immediate.
Panning disables Follow without pausing; recentering re-enables it. Hidden tab, island destruction,
reconnect, navigation, changed page identity or changed policy pauses and cancels
timers. Returning never auto-starts. Reduced motion disables interpolation and
the marker's slow 3.6-second breathing halo, retaining exact report stepping.

The persistent LiveView owns authority, window, selected segment/report and page
identity. The bounded Svelte island owns camera, monotonic playback clock and
transient play state. It accepts only the validated public page and closed
selection events. No route evidence goes in localStorage. Changing scope/Thing
clears the island before loading another route. Exact server-rendered reports
remain the fallback if the island cannot mount.

Compact and medium screens below 1040 px keep map and bottom sheet together;
the player sits above the sheet's safe area, never over the selected report.
Expanded screens use a side panel. Back/Forward restore window and selection while paused. Keyboard
navigation through the panel must not pan the map accidentally.

## FigCraft and executable acceptance

The following synthetic known-answer sequence is the minimum shared acceptance
fixture. All times are UTC on 2026-10-24, latitude is 59.3193, source is one
configured GNSS tracker, quality is valid and fix clocks are untrusted. Each
letter is a different admitted capture; A contains two explicit AVL records.
Use `reported_fix`, a 30-minute maximum gap and a 10 km distance gap.

| Capture / record | Reported fix time | Receiver time | Longitude / disposition |
| --- | --- | --- | --- |
| A / 0 | 00:00:00 | 00:01:01 | 18.0595 |
| A / 1 | 00:01:00 | 00:01:01 | 18.0605 |
| B / 0 | absent | 00:02:00 | Missing position |
| C / 0 | 00:03:00 | 00:03:01 | 18.0615 |
| D / 0 | 00:34:00 | 00:34:01 | 18.0625 |
| E / 0 | 00:34:00 | 00:34:02 | 18.0635, distinct reception |
| F / 0 | 01:02:00 | 00:35:00 | 18.0645, future fix rejected |
| G / 0, admitted later | 00:00:30 | 00:36:00 | 18.0600, late upload |
| H / 0 | 01:00:00 | 01:01:00 | 18.0655, outside the half-open window |

For `[00:00, 01:00)`, the snapshot before G contains seven report records,
five eligible points and three segments: `[A0,A1]`, `[C0]`, `[D0,E0]`.
B separates A from C; the 31-minute gap separates C from D. F is a disclosed
rejection placed at receiver time. Replaying the same A operation leaves those
counts unchanged. A new snapshot after G has eight report records and six
eligible points in `[A0,G0,A1]`, `[C0]`, `[D0,E0]`. An already pinned snapshot
retains its earlier result. H never enters this window. The trusted-only mode
has no eligible points and exposes the clock rejections, never a fabricated
route. At 60×, A0→G0 takes 500 ms of monotonic playback time and G0→A1 takes
another 500 ms; D0/E0 remain individually selectable at the equal timestamp.
Playing the first segment stops at B's gap and requires explicit continuation.

These independently stated values are exercised by the service fixture and
pure playback tests. Expectations do not call the production route algorithm.
The visual development fixture uses 24 reports across the same attributed
Södermalm map, with one missing position and a later return segment; its
coordinates/timestamps and checksum transformation are explicitly synthetic.

Update `20 History and replay` in `WoTEx Tracker Application.figcraft`.
Keep the local WoTEx library references and editable geography. Add History day,
selected segment, playing/paused, selected report, explicit gap, empty day,
all-untrusted-in-trusted-mode, offline and revoked variants. Include compact,
medium and expanded representatives, Light/Dark/Contrast and connected prototype
actions for date selection, map/row selection, replay, gap continuation and Back.
Use editable UI components. Verify the prototype in FigCraft and the
backend behavior independently.

| Gate | Required executable evidence |
| --- | --- |
| Atomic recording | Multi-record packet, later upload without materialising, duplicate retransmission, concurrent writers, pre/post-commit crash and restart retain exactly the justified reports. |
| Association | Two sources/scopes, replacement, competing enrollment, unenroll/reuse and unprovable legacy intervals never mix routes or leak history. |
| Clocks and gaps | Untrusted/future/absent fix, receiver fallback, quality rejection, missing record, ambiguity within one record, large time/distance gap, equal-time and late reports preserve exact ordering and breaks. |
| History service | Indexed 31-day windows, forward/backward traversal, pinned ingest race, changed filters/caller, expired cursor, revoked authority, empty window, 100-record/1 MB limits and privacy projections. |
| Retention | Expiration/deletion and interrupted backfill cannot leave playable orphan indexes or recover deleted coordinates through cursors/cache. |
| Playback | Fake monotonic clock proves real timing at all speeds, pause/resume, stepping, scrub, equal timestamps, explicit gaps/end, timer cleanup, hidden tab/reconnect and identity reset. |
| Journeys | Real service fixture → History → date → segment → Play → Pause → report → gap → Back. Repeat with empty, offline, denied and island-failure states; verify map/row selection and panel-aware fitting. |
| Presentation | Desktop/compact screenshots, centred marker geometry, readable route hierarchy, no native selects, keyboard/screen-reader semantics, Contrast and reduced-motion checks. |
| Independent boundary | Host-side acceptance consumer outside production domain modules submits frames, restarts service and validates public history without using private store helpers. Run owning core/service/UI/host checks. |

Record actual commands, artifact identities and results in the evidence ledger.
Do not mark this contract locally accepted from screenshots, specification
checks, a single hand-seeded route or the pre-existing v1 route tests. Carrier,
physical tracker/Pi/iPhone and distribution qualification remain separate axes.
