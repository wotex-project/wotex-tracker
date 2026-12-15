# Route recording, history and replay delivery plan

Date: 2026-10-24; reconciled 2026-10-25. Status: implemented and accepted locally; physical host and
tracker qualification remain separate product gates.
Owning contract: [WTR.17](../specs/WTR.17-route-recording-history-and-replay.md).

The route journey is backed by automatic per-record recording and the v2
history API. The compatible v1 route API still reads Thing materialisations,
excludes multi-position bundles and intentionally rejects untrusted fix clocks.
The delivered v2 journey preserves clock qualification, exact reports and gaps.
The following slices record the implementation order and acceptance criteria.

## 1. Recording and association

Add a versioned SQLite recording index under the existing transaction owner.
Index individual protocol-record boundaries during `Service.Import`; persist
source/evidence references with the observation in the same commit. Add explicit
association epochs to enrollment, reassociation and unenrollment, with active
source uniqueness and generation checks. This provides automatic recording
without granting the ingress credential enrollment rights or repeatedly
materialising a Thing just to append a route.

Acceptance: one two-record upload and a later upload appear once after a host
restart; a duplicate receipt adds nothing. Competing bindings, source reuse,
cross-scope access, commit failure and evidence expiration pass the REC cases.
Do this before connecting a history sidebar to the archive.

## 2. Time policy and bounded history API

Keep the current v1 request unchanged. Add the closed v2 recording-history
request/result, explicit `reported_fix` display mode, indexed half-open windows,
100-report pages and opaque snapshot-bound cursors. Preserve record-local
ambiguity and explicit gaps. Include clock qualification and coverage on the
public result. Add a bounded daily availability query so the initial journey
can discover the latest recorded day without scanning an entire archive.

Acceptance: deterministic fixtures cover trusted/untrusted/missing/future time,
late and equal-time reports, no-fix records between valid records, all limits,
cursor tampering, revocation, retention and redaction. The old v1 acceptance
suite still passes. Public API documentation and independent consumer fixtures
change in the same slice.

## 3. History journey and design

Replace the query-form-first route panel with History → day → segment → report.
Use date navigation and chronological timeline rows, with advanced clock/gap
policy in a disclosure. Connect map lines/waypoints and panel selections in both
directions. Preserve paused selection in Back/Forward and reserve panel space
when fitting the map. Keep exact reports and every evidence gap accessible.

Apply the supplied reference's calm cartography, route casing, endpoint symbols
and timeline density using copied WoTEx controls/tokens. Use centred concentric
markers. Do not copy fleet or delivery semantics. Keep all WTR.17 states in
the separate [FigCraft file](lab-frontend-and-figcraft.md#figcraft-workspace).
Review compact, medium and expanded layouts before visual acceptance.

Acceptance: populated and empty days, selected segment/report, no trusted clock,
offline/revoked and source replacement are usable through real service results.
Map/row selection is synchronized, focus returns correctly and no OS-native
select is rendered.

## 4. Timed player

Implement a pure, testable playback reducer/clock module beside the bounded map
island. It accepts validated ordered reports, selected segment, monotonic elapsed
time and closed actions. Rendering and timers are adapters around that logic.
Use 1×/10×/60× real elapsed timing, exact-report stepping/scrubbing, explicit gap
continuation and pause/reset on lifecycle or page-identity changes. Camera follow
is independent from playback and respects reduced motion.

Acceptance: fake-clock tests cover every transition and cleanup; a browser test
plays, pauses, scrubs, crosses a gap explicitly, reaches the end and reconnects
without auto-resuming. The presentation marker now moves smoothly between
eligible reports within a segment, as requested on 2026-10-25. This estimated
position is transient; report selection, exports and rules remain exact. It
never animates across gaps or page boundaries. Reduced motion uses exact steps.

## 5. Durable end-to-end qualification

Create an Elixir-owned deterministic ingress peer with multiple dates and
ordered movement, missing and delayed records. Its points/times and checksum
transformation are documented as synthetic. Feed it through the real service;
do not inject route arrays into a browser or promote device clocks to trusted.
Exercise the public API from a consumer outside production modules, restart the
host, then complete the browser journey against the retained data.

Run the affected core, service, frontend, UI and host checks. Record fixture
identity, built asset digests, commands and desktop/compact visual evidence.
Reconcile FigCraft and code states. Only then update WTR.17's local acceptance
status. Real hardware/carrier/device and publication claims require their own
evidence and are not inferred from this local slice.

## Completion checklist

- [x] Audit current recording, multi-record and clock behavior.
- [x] Specify association, persistence, API, time and gap invariants.
- [x] Specify guided history, map hierarchy and player state transitions.
- [x] Define negative cases, independent boundary tests and completion gates.
- [x] Atomic per-record archive and association epochs.
- [x] Versioned history/availability API and legacy compatibility.
- [x] Guided chronological history panel and synchronized map selection.
- [x] Timed player with lifecycle and gap handling.
- [x] Editable states, responsive review and source lineage in the October edition.
- [x] Real-service/restart/browser acceptance and updated evidence.

Delivery uses schema 10, explicit one-capture legacy restoration, indexed public
report anchors, report-count daily availability and map scene v4. The October
review of `20 History and replay` recorded 17
editable states, including automatic map storage, retention and deletion review.
In [FigCraft](lab-frontend-and-figcraft.md#figcraft-workspace), open
`02 History` and choose **Inspect a day** or **Replay movement**. Follow a
segment to its exact report, then go back. The current step should change
from Review movement to Inspect reports and back. Compare the day without
reports with a gap inside a recorded day. See the [review record](../evidence/implementation.md#tracker-workspace-and-journey-review--2026-12-15)
for coverage and limits. Physical tracker and native host checks remain separate.
