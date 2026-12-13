# Live tracking, map coverage and retained history

Status: implementation and local acceptance complete, 2026-10-25. Physical
tracker, Pi and iPhone qualification remains separate release work.

## Acceptance contract

1. A configured cellular source updates only its active, provisioned Thing.
   Admission, archive indexing, current state, evidence, protection transitions,
   alerts and notifications commit together. Ingest authority is sufficient;
   ingest cannot choose a Thing, enroll one or edit a protection definition.
   Duplicate uploads, failed transactions, source replacement and scope isolation
   retain their existing guarantees. A late receiver observation is archived but
   cannot replace newer current state. The final record of a received batch is
   the current report; a missing fix does not borrow an earlier position. Device
   time remains explicitly untrusted where the decoder declares it so. Existing
   position rules retain their clock requirements. Workspace refreshes preserve
   drafts, history snapshots and replay selection.
2. The map can display locations outside the bundled Södermalm area using a
   real, attributed world basemap. Viewed areas are cached automatically with
   a persistent quota and a clear-cache control. Coverage and connectivity are
   visible; an unavailable region never substitutes Stockholm geography.
   Online map assets are background cartography, never tracking authority.
   Maps stream normally and viewed areas cache automatically in persistent
   host/app storage. No manual browser downloads or region-install workflow.
   The Maps panel manages quota and clearing, with coverage limitations visible.
3. Route-history retention is configurable per Thing. Deletion selects a bounded
   interval and requires an explicit confirmation. Deleted/expired reports cannot
   reappear through an old cursor or export and cannot cause a route to bridge
   removed evidence. The UI states the distinction between route recordings and
   operational evidence. Complete export traverses every page of the selected
   window at one snapshot, rechecks authority, emits no continuation cursor and
   fails explicitly on a bounded export limit instead of downloading a partial
   route. Retention, deletion and export are service APIs shared by hosts.

## Delivery order and checks

- Implement atomic source-to-Thing projection; exercise the actual cellular
  decoder and ingest-only authority, stale uploads, replacement, rollback and
  protection state. Then add workspace refresh and remove the development seed's
  manual latest-observation workaround.
- Implement retention/deletion/export contracts and persistence, API consumers,
  sidepanel controls, cursor invalidation and whole-window export checks.
- Add global background cartography and automatic offline caching using the copied
  Lab controls and tokens. Verify outside Södermalm, disconnected use, attribution,
  mobile layout, cache eviction/clearing and malformed provider paths.
- Reconcile OpenAPI, specifications, status catalogue and implementation evidence.
  Run each affected package gate, host acceptance and browser checks. Keep
  physical tracker, Pi and iPhone qualification separate from local verification.

Implementation choices and bounded limits are recorded with the code and service
contract. This plan does not authorize shared UI-package extraction or merging
Tracker into the WoTEx application.

## Delivered evidence

The service, UI and mobile configured gates passed, including the independent
HTTP history-management consumer and native checks. Browser/Pi host suites and
the frontend gate passed. Desktop, 900×900 and 390×844 browser review verified
the shared map frame; the complete-day file contained all 24 fixture reports,
three segments, complete-window continuity and no cursor. The October design
review covered editable automatic-storage, retention and deletion-review states.
Use the [FigCraft workspace](lab-frontend-and-figcraft.md#figcraft-workspace)
for current edits.
Commands, counts, artifact hashes and qualification limits are recorded in
[implementation evidence](../evidence/implementation.md).
