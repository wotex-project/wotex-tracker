# Position evidence and explicit freshness

`Wotex.Tracker.Position` admits normalized position claims from a closed
`EvidenceBundle`; `PositionFreshness` evaluates explicit time and quality.
Deterministic selection, event ordering, geofences, motion/trips, trip distance
and gap-honest route replay build on the same evidence-bound sample. These pure
modules start no process, read no clock and make no physical-device qualification
claim. The service persists several rule transitions, but position maps and
gap-honest route pages now use the same evidence boundary. Trusted profile
decoders can admit normalized position claims into the immutable pipeline, and
an explicitly configured service projects current state and retained route pages
without exposing raw receiver lineage.

## Position claim v1

Create an ordinary `Evidence` with `kind: :position`, explicit profile/decoder
revisions, source observations and optional operator association. Its `claim` is
a closed native JSON object with every field below, including explicit nulls.
Then call `Position.new(evidence_id, bundle)`. The constructor validates the
entire bundle and binds the returned view to its content identity. Modification
of the claim, raw capture, profile or interpretation invalidates that view.

| Field | Contract |
| --- | --- |
| `schema` | Exactly `wtr.position.v1` |
| `latitude`, `longitude` | WGS84 degrees, respectively −90…90 and −180…180 inclusive; both null when unavailable; `(0, 0)` is valid |
| `altitude_m` | Metres, null or −100,000,000…100,000,000 |
| `speed_m_s` | Metres per second, null or 0…100,000 |
| `horizontal_accuracy_m` | Null or 0…40,100,000 metres |
| `accuracy_kind` | `unknown` exactly when accuracy is null; otherwise `estimate` or `bound` |
| `source` | `gnss`, `cellular`, `wifi`, `ble`, `lorawan`, or `operator` |
| `fix_at`, `device_at` | Distinct Unix-millisecond integers or null; original fix time and device message time |
| `received_at` | Unix-millisecond integer equal to the named receiver observation's `observed_at` |
| `fix_clock`, `device_clock` | `trusted`, `untrusted`, or `unknown`; missing time requires `unknown` |
| `availability`, `quality` | Available coordinate: `available` with `valid`/`suspect`; absent coordinate: `unavailable` with `unavailable` |
| `receiver_observation_id` | Must be one of the claim's retained source observations |
| `source_units` | Closed object described below |
| `conversion_revision` | Nonempty bounded ID identifying the profile's source-to-normalized conversion |
| `raw` | Bounded JSON object preserving source values and source-specific uncertainty details |

The metric ceilings are admission budgets, not plausible-motion thresholds or
measured device limits. An uncertainty estimate is not promoted to a guaranteed
bound. A profile must qualify the meaning of its accuracy and clock declarations;
the constructor validates those declarations, not their physical truth. Position
availability applies to the coordinate: independently reported speed, altitude and
raw uncertainty remain preserved even if the coordinate is unavailable.

`source_units` contains exactly `latitude`, `longitude`, `altitude`, `speed`,
`accuracy`, `fix_time`, `device_time`, and `receiver_time`. A supplied value
requires a nonempty source-unit ID. A missing value permits null or a retained
source-unit ID. For example, normalized speed is m/s even when the source unit
is `km/h`; the decoder owns the conversion and identifies its revision. The
profile's raw representation, time precision and timezone interpretation remain
provenance. No generic conversion engine or clock correction is implied.

## Decoder admission

A trusted callback supplied to `Decoder.run/5` returns the exact closed object
`%{measurements: [...], positions: [...], identity: %{...}}`. Each position entry
is a complete `wtr.position.v1` claim. The wrapper bounds the list, validates the
claim before evidence construction, derives its evidence identity from the claim,
observation and immutable catalogue snapshot, and then constructs `Position`
through the ordinary bundle validator. The claim's receiver observation must be
the current decoded observation and its reception time must match exactly.

Duplicate claims, partial or out-of-range coordinates, forged receiver lineage
and unexpected callback shapes return `invalid_decoder_result`. Revalidating a
stored `Decoder` value reconstructs the same position evidence and rejects any
changed claim or forged position value without executing callback code. A decoder
may return an empty position list for valid messages that contain no position.

The service's `wtr.position-public.v1` projection includes tagged
latitude/longitude, altitude, speed, horizontal accuracy, fix/receiver times,
accuracy kind, source, fix-clock qualification, availability and quality. It
omits raw source fields, source-unit/conversion details, receiver observation ID
and stable evidence/bundle identities. Those remain in the scoped raw evidence
export. The projection is current committed state, not route history or canonical
multi-source selection.

The shared browser presents those projections on the overview, asset detail and
retained state-history surfaces. It labels source, uncertainty, quality and
fix/receiver times, retains multiple claims separately and treats an empty list as
unsupported. These current-state surfaces render no route line and make no
freshness, connectivity, fusion or canonical-selection claim.

`Position.to_map(position, bundle)` exports a `wtr.position-evidence.v1` object
containing the complete claim, source and parent evidence IDs, profile/decoder
revisions, declared confidence/reasons, association and bundle identity. This is a **private evidence export**, not a reviewed public
service projection. Distinct reception observations retain distinct identities.
Integers, floats, wide/negative Unix times, zero and null retain their native types.
No monotonic deadline is accepted as a named clock domain.

## Freshness policy v1

Admit all policy fields explicitly:

```elixir
{:ok, policy} = Wotex.Tracker.PositionFreshness.new(%{
  revision: "position-clock-v1",
  max_age_ms: 60_000,
  future_skew_ms: 2_000,
  missing_fix: :unknown,
  accept_suspect: false
})

{:ok, decision} = Wotex.Tracker.PositionFreshness.evaluate(
  position, bundle, policy, now_unix_ms
)
```

`max_age_ms` and `future_skew_ms` are integers in 0…604,800,000 inclusive. The
policy identity hashes every field plus algorithm `qualified-fix-first-v1`.
Changing content under an unchanged revision still changes the identity; forged
or stale policy structs fail. Callers must persist the complete admitted policy
when using it in a later stateful rule.

The decision uses this order:

1. Unavailable coordinates are unknown. Suspect quality is unknown unless the
   policy explicitly accepts it.
2. Reception later than `now + future_skew_ms` is unknown, including a receiver
   clock that jumped backwards relative to retained evidence.
3. A supplied fix requires `fix_clock: trusted`. Untrusted/unknown supplied fix
   time returns unknown and **never falls back** to receiver/device time.
4. A trusted fix is the age basis. A fix after reception plus permitted skew is
   unknown. A fix later than now plus skew is future. Age greater than the maximum
   is stale; equality is fresh. Allowed small future skew retains its signed age.
5. Only a missing fix can use reception time, and only with explicit
   `missing_fix: :receiver_time`; otherwise it remains unknown. Device message
   time never replaces fix time. Delayed delivery cannot refresh an old fix.

Results have schema `wtr.position-freshness.v1`, status/reason, chosen clock and
timestamp, signed `age_ms`, explicit evaluation time, position evidence/bundle
identity and policy revision/identity. Unknown decisions retain the reason and
available decision provenance; they are not boolean false. No state transition,
reception deduplication, live alarm, physical Action or historical rewrite occurs.

## Deterministic best-position selection

`PositionSelection` accepts at most 64 `%{position: position, bundle: bundle}`
candidates, an admitted selection policy, the admitted freshness policy, and the
same explicit Unix `now`. It validates every complete bundle and re-evaluates
freshness itself. Callers cannot provide a freshness label. Duplicate pairs of
evidence ID and bundle identity fail instead of increasing a candidate count.

The selection policy declares a nonempty ordered subset of accepted freshness
classes (`:fresh`, optionally `:stale`), a nonempty source priority, whether
unlisted sources are rejected or ranked last, how missing accuracy ranks or is
rejected, and an optional maximum stated horizontal accuracy. Every field and
the fixed algorithm name are bound to its identity. This is deterministic source
selection, not statistical or numerical fusion.

Qualified candidates have one total rank, in this exact order:

1. accepted freshness order;
2. declared source priority;
3. valid before suspect quality;
4. smaller stated horizontal accuracy, with missing accuracy handled by policy;
5. later selected freshness timestamp, then later receiver time;
6. lexical evidence ID, then lexical bundle identity.

Source priority therefore applies only after freshness. A delayed old GNSS fix
cannot defeat a fresh lower-priority source. Accuracy `estimate` and `bound` stay
distinct in the position claim; selection compares their stated metres only and
does not promote an estimate to a guarantee. Unknown/unavailable freshness,
unlisted sources, missing accuracy and accuracy-limit failures appear as explicit
rejections. No qualified candidate produces a successful `unknown` result rather
than choosing stale or unsupported data. The result records both policy identities,
evaluation time, selected rank, qualified count and stable rejected identities.

## Event ordering and protocol sequences

`PositionSample` binds one admitted position/bundle to optional protocol-sequence
evidence. Sequence evidence is a `transport` claim in the same closed bundle, is
a parent of the position evidence, and names the same receiver observation:

```elixir
%{
  "schema" => "wtr.sequence.v1",
  "scope_id" => "device-or-stream-a",
  "session_id" => "connection-a",
  "value" => 65_535,
  "modulus" => 65_536,
  "receiver_observation_id" => "capture-a"
}
```

The profile/decoder owns the meaning of those fields. `scope_id` prevents equal
counters from different devices or streams being treated as duplicates.
`session_id` is the explicit reconnect scope: a change permits a counter reset.
Moduli are 3…4,294,967,296. The sample identity covers the complete bundle and
the optional sequence claim; equal counter values alone never establish sample
identity or deduplication.

`PositionOrder` fixes event-time selection, permitted future skew, a bounded
late-arrival window and whether sequence evidence is disabled, optional or
required. A supplied fix time is usable only with a trusted clock. The optional
receiver-time fallback applies only when fix time is missing; an untrusted
supplied fix never falls back.

The complete order key is event time, receiver time, position evidence ID,
bundle identity and sample identity. Repeated timestamps therefore have a stable
total order. An exact sample identity is a duplicate. A lower key within the
late window returns `recompute_history`; one beyond it returns `history_only`.
Neither silently rewinds a live head.

Within one scope/session/modulus, modular deltas below half the range advance;
wrap is explicit, an exact half-range delta is ambiguous, and a larger delta is
older. Equal counter values with different evidence conflict. A changed session
is an explicit reset and a changed scope is independent. The classifier records
these decisions but does not buffer, mutate state, emit an event or dispatch an
Action. Stateful rules must use this ordering decision and define their stable
event identity before committing transitions.

### How the counter comparison is checked

For two different counters on the same ring, the forward and backward
distances add up to the modulus. With a modulus of 16, moving from 14 to 1
takes three steps forward and thirteen back. Moving from 14 to 6 takes eight
either way. Treating that tie as an advance would let each sample supersede
the other.

Run `mix verify` to check the Elixir comparison against both distances for
every admitted modulus from 3 through 2³². A separate Z3 check compares the
single wrap correction with Euclidean remainder for arbitrary integer moduli
of at least 3. It also checks that accepting ties permits a move both ways.

## Bounded route replay

`RouteReplay` admits a content-identified policy with an exact sample-page bound,
accepted quality set, clock rule and maximum adjacent time and centre-distance
gaps. It validates complete `PositionSample` values, rejects duplicate sample
identities and orders an unordered input by event time, receiver time, evidence
ID, bundle identity and sample identity. A trusted supplied fix is used directly.
Receiver time may replace only a missing fix when the policy explicitly selects
`:trusted_fix_or_receiver`; an untrusted supplied fix and a fix after reception
are rejected rather than silently repaired.

The `wtr.route-replay.v1` result contains only exact admitted coordinates and
their source, quality, stated horizontal accuracy, clock basis and evidence
identities. Unavailable or filtered-quality samples remain in a rejected table.
Every such rejection closes the current segment. Excessive adjacent time or
distance likewise creates a `wtr.route-break.v1` record with both endpoint
identities, elapsed milliseconds and WGS84 centre distance. Distance uses the
short antimeridian delta; `(0, 0)` remains a normal coordinate. Equality at a
configured gap limit stays connected.

Segments are display instructions, not reconstructed travel. The result never
joins across a rejection or excessive gap, never supplies a crossing time and
does not claim map coverage, motion, trip membership or physical accuracy beyond
the retained evidence. Its policy and complete projection are content-identified.

## Compatible v1 materialisation-history pages

`Service.route_history/5` exposes bounded replay through the read-only
`POST …/routes/pages` boundary. A request names one Thing, a half-open time
window, clock/quality policy, maximum adjacent time and distance, page size and
nullable cursor. The first page pins the current committed generation; later
writes stay outside its encrypted continuation and every page rechecks current
scope authority.

The service restores complete samples from private retained evidence and emits
only the reviewed `wtr.route-replay-public.v1` projection. Public point,
rejection and exclusion IDs are scope pseudonyms. Evidence, bundle, observation
and sample identities remain private. A materialisation with no position or more
than one position is an explicit exclusion and splits otherwise adjacent route
segments. Corrupt retained evidence fails the page rather than fabricating a gap.

Continuity is deliberately `page_local_only`. A client may draw only the segments
returned in one page; it must not connect coordinates across page boundaries.
Changing the Thing, window, policy, page size, principal, scope or instance makes
an existing cursor invalid.

The compatible v1 workflow exposes the closed window, clock, quality and gap
controls. It draws one SVG path per returned service segment, uses the short
antimeridian delta and provides the exact coordinates and gap records in tables
and lists. A host can add a bounded, attributed
[`wtr.map-pack.v1`](../contracts/map-pack-v1.md) offline context layer. The page
draws it only under complete declared coverage and reports absent or insufficient
coverage explicitly. The context has no tile fetch or road-matching authority.
Temporary page failures keep the current page visible; terminal authorization
loss clears it. Previous and next pages are reloaded under current authority and
are never visually joined. A route-page JSON export first reruns the exact
request, requires the same page identity and omits the encrypted continuation
cursor from the downloaded document.

## Automatic recordings and smooth playback

Configured cellular trackers use the independent per-record v2 archive instead
of relying on repeated materialisation. Source association epochs determine
ownership, and later admitted uploads update the current provisioned Thing as
well as history. Missing fixes remain explicit records and break the route.
The guided workspace supplies UTC day navigation, report/segment selection,
historical replay and exact report inspection. Its marker moves smoothly between
eligible reports within one segment; these estimated display coordinates are
never evidence, rule inputs or exported report samples. Gaps pause playback.

History retention uses receiver time. Administrators may keep recordings for
1–3650 days or until deleted and selectively remove a bounded reception window;
position-free markers remain and old cursors expire. Complete-window JSON export
traverses every page at a pinned snapshot, up to 2,000 reports / 3 MB, and fails
explicitly beyond that bound. Operational evidence and external copies have
separate deletion policies. See [WTR.17](../specs/WTR.17-route-recording-history-and-replay.md).

The offline pack performs no provider requests itself. The workspace's separate
world layer streams and automatically caches viewed map resources, with explicit
coverage and quota limits in the [map-cache contract](../contracts/map-cache.md).
The [container simulator](../../scripts/simulator/README.md) exercises the real
TCP/HTTP pipeline and can drive these journeys without tracker hardware.
