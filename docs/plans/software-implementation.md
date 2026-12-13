# Software implementation sequence

This plan orders accepted work by executable dependency. The earlier native
core, service, rules, analytics, shared application and host baseline has local
acceptance recorded in the [catalogue](../specs/catalogue.yaml) and
[implementation evidence](../evidence/implementation.md). Completed follow-ups
cover automatic live projection, world-map caching, retained recordings,
smooth replay and the independent container tracker. Physical/provider
qualification and public/signed distribution remain separate unpassed axes.
The required agent-led product profile adopted below expands that baseline;
its remaining development and acceptance are open, with scoped status in the
catalogue. Historical receipts do not establish the new profile's completion.
The milestones below remain target acceptance criteria; their presence does not
claim implementation or hardware qualification. [WTR.13](../specs/WTR.13-elixir-otp-and-verification.md)
applies from the first line of code.

Required product gates cannot be demoted to optional work to fit a dependency's
current capabilities. A software milestone can pass independently; full product
acceptance requires every required delivery target in the catalogue. Missing
hardware, funding or upstream implementation is an unpassed gate, not a waiver.

WTR.12's completion axes control every phase. Finish repository-owned development
and local acceptance with fixtures, deterministic peers, emulators, QEMU,
containers and loopback services before scheduling physical/provider work. A
missing device, SIM, carrier, public-provider credential, Apple membership or
registry entitlement never blocks code that can be implemented locally. Record
that external work only on the qualification or distribution axis.

The delivered native boundary follows WTR.13: the independent protocol consumer
and generated C-ABI registration tables use Zig, with shared mobile build-graph
logic. Keep typed Apple-framework lifecycle code in Objective-C/Swift and do not rewrite
Elixir/OTP orchestration, SQL or POSIX launchers merely for language uniformity.

## Dependency and repository layout

Use a normal root Mix library with `lib/wotex/tracker/`, `test/`, packaged
`priv/thing_models/` and versioned fixture provenance. Only `wotex` is required
by the first pure milestone. Do not create placeholder modules for future work.

Independent host Mix projects own application callbacks, configuration, storage,
network clients and supervision. WTR.15 fixes `packages/tracker_service/` for
explicit service components, `packages/tracker_ui/` for shared LiveView/HEEx,
`hosts/app/` for the server/release, `hosts/nerves/` for firmware, and
`hosts/mobile/` for the local mobile runtime/native shell. Introduce each project
with its implemented milestone. No host starts another host's application tree;
the root archive excludes all hosts and shared application packages.

No Tracker dependency on Lab, Refpath, private source or an unreleased optional
protocol package is needed for the pure path. WTR.10 records existing ecosystem
owners and required host solution boundaries. The [source cohort](../provenance/primary-sources.md)
and [dated research](../provenance/ecosystem-research.md) record inspected sources;
neither installs dependencies nor proves compatibility or hardware acceptance.
Coordinated source development resolves WoTEx packages from the sibling monorepo's
`packages/` directory; the monorepo root is tooling and is never a package
dependency.

Phase numbers identify milestones, not a requirement to wait for unrelated
hardware or optional integrations. This table controls implementation ordering:

| Phase | Executable prerequisites | Required for complete product |
|---|---|---|
| 0 Foundation | None | Yes |
| 1 Admission/decoder | 0 | Yes |
| 2 Materialisation | 1 | Yes |
| 3 Service/API/durable store | 2 | Yes |
| 4 Passive BLE | 3 and exact upstream scanner contract | Yes |
| 5 Direct cellular | 3 and exact device/protocol contract | Yes |
| 6 Tracking rules | 3; fixtures first, qualified inputs for physical acceptance | Yes |
| 7 LoRaWAN | 3, 6 and selected hardware/network | No; required if offered |
| 8 Pi service/control panel | 3; shared screens from 10 | Yes |
| 9 Agent-led product profile | 3, native rule/query contracts and shared UI foundations; exact public Refpath consumer | Yes; explicit host enablement, native review and live qualification |
| 10 Shared application | 3; rule workflows from 6 | Yes |
| 11 Mobile companion | 3, shared screens from 10 and selected native bridges | Yes |
| 12 Interactive/prompted analytics | 3, 6 and shared UI infrastructure from 10 | Yes |
| 13 Integrated product | 4, 5, 6, 8, 9, 10, 11, 12 | Yes |

UI implementation can begin after the service using admitted fixtures. Its full
workflow acceptance includes Phase 12 analytics and the physical Pi/mobile gates.
This is an integration requirement, not a circular build dependency. Optional
phases do not block unrelated work.

## First agentic product milestone

The outcome is a complete owner-authorized tracking experience: onboard an
asset, locate it with honest freshness, reconstruct retained history, investigate
alerts, configure reviewed protection, inspect delivery, share within grants,
manage privacy/transfer and recover interrupted work across browser, Pi and
iPhone. The independent public client follows the same native contracts.
WTR.11 owns the capability/reuse/review boundary; WTR.15 owns full journeys and
pages. No product runtime implementation is claimed by this specification work.

### Coverage and status

- [C01–C14 capabilities](../specs/WTR.11-refpath-integration.md#agent-capability-map)
  declare authorized reads, preparation, permitted bounded changes and prohibited
  or separately qualified physical operations.
- [J01–J10 journeys and 21 surface families](../specs/WTR.15-product-and-mobile-applications.md#agent-led-journeys-and-required-surfaces)
  cover six public, nine user and six administrator families and their failure,
  permission, review, result and recovery branches. These extend existing routes.
- Existing native projection/connector, service/history/query, shared UI and
  host receipts retain their earlier bounded meaning. The current connector is
  schema/proposal-only, without retained tracker state or physical execution.
  New domain adapters and full conversation are still required.
- The same nine catalogue targets remain required. Shared application, Pi
  headless/panel, iPhone and integrated development/local acceptance are reopened
  for this expanded scope. The four unchanged foundation targets retain their
  scoped baseline status; their receipts do not qualify new agent features.
- Real TAT140/EYE/Swedish-carrier, smart-bike, physical Pi, signed iPhone, model
  provider and distribution evidence remains separately unpassed. The hardware
  ledger records no physical tracker availability at its last reconciliation.

### Everything remaining to build and qualify

Every package is open. Build native and host work locally using real source-owned
fixtures/peers before external qualification. A missing device/account does not
block locally executable development and cannot waive a required product gate.

| State / package | Owners and prerequisites | Required completion |
|---|---|---|
| [ ] M1-01 Public Refpath consumer | WTR.10/11/13; exact qualified public producer contracts | Pin compatible conversation/context/admission/work/serving/tool/approval/progress/effect profiles; bind Tracker deployment/principal/scope and data purpose; implement bounded absent/unavailable/restore behavior without duplicate generic machinery or private-source dependency |
| [ ] M1-02 Native domain tools | WTR.07/08/11; existing Service APIs | Add separately versioned closed status/history/query and operation-status adapters plus typed command preparation/review; preserve v1 primitive affordance projection, permissions, generations, epochs, bounded reads and native receipts |
| [ ] M1-03 Shared conversation and tasks | WTR.11/15; M1-01/02 and existing shared UI | Implement scoped multi-turn context/clarification, map/evidence navigation, fixed native review, progress and original-operation recovery; no second conversation/task store or mobile app; keep static controls usable |
| [ ] M1-04 Grounded history and reports | WTR.05/16/17; native snapshot/query owners | Deliver current/last-known/no-fix explanations, explicit clock/window semantics, report/segment/trip distinctions, graph/table parity, source-linked findings and bounded authorized exports; display interpolation never becomes observed evidence |
| [ ] M1-05 Protection and delivery | WTR.05/07/08/11/15; native rule/alert/delivery owners | Complete reviewed geofence/condition/arming/presence workflows, finite native monitoring and authorized recipient configuration; distinguish committed policy, triggered alert, provider acceptance and actual delivery; no model watcher or theft/presence certainty |
| [ ] M1-06 Device lifecycle and tracking state | WTR.02/03/08/09/15; exact profile/provisioning contracts | Complete discovery/enrollment/association, human BLE/SMS/Configurator procedures, transfer/reset and a meaningful hardware collection/reporting control. Preserve old epochs, denied OS permission and unknown device results; no unsupported remote toggle or generic physical-Action execution |
| [ ] M1-07 Privacy and access lifecycle | WTR.08/11/15/17; current native grants | Complete purpose/field/asset/window model disclosure, exact review, revocation/remaining access, consent, retention/export/delete and derived-cache handling. Protect secrets/private identifiers and explain bounded audit, remote-copy and backup limitations |
| [ ] M1-08 Required clients and hosts | WTR.07/14/15; shared contracts and M1-03 | Finish every applicable browser/Pi/iPhone page/journey and independent Zig HTTP/SSE status/recovery consumer; native secure storage/BLE/push/lifecycle/loopback binding, kiosk isolation, offline/account-switch fencing and accessible static fallback |
| [ ] M1-09 Provider and resource integration | WTR.11/13/16; public serving and existing query adapter | Complete real model dispatch/result grounding, explicit placement/egress, root budget and finite byte/time/concurrency/fan-out/cancellation controls. Retain independent public-provider question-to-query acceptance and AI-absent native operation; do not fork serving/routing/budget infrastructure |
| [ ] M1-10 Physical and external qualification | WTR.08/09/12/14/15/16; locally complete adapters and exact accounts/artifacts | Execute required TAT140 direct cellular/EYE Sensor and Swedish SIM/carrier cases, full smart-bike capabilities, hardware stop/reset/transfer and abuse indications, physical Pi boot/touch/power recovery, signed iPhone native denial/lifecycle and real provider/notification cases; record signing/distribution separately |
| [ ] M1-11 Complete journeys and release | WTR.12/13/15 and all packages | Execute C01–C14, all J01–J10 branches and 21 surface families through native APIs/actual UI; compare public-client results, hostile input, stale review, revocation, replay/crash/cancel/unknown outcomes and resource limits; complete deployment/privacy/safety/help guidance, clean optional-absent packaging and required release/distribution evidence |

These are dependency-ordered packages, not one universal linear agent flow.
Native queries, reviews, static pages and failure adapters can progress before
live model access. Protection runs deterministically after configuration;
history is read-only; provisioning and privacy use their native human reviews;
generic physical actions remain proposal-only. Explicitly record any producer
gap under its existing owner and qualify the consuming Tracker workflow rather
than copying a runtime, tracking rule, archive or query engine.

### M1-04 acceptance across a late upload

[Traccar's trip reports](https://www.traccar.org/trips-stops/) illustrate
why a movement interval depends on gap and distance policy. Preserve the
distinction between a reported position, an inferred trip and what the
selected [recording page](../specs/WTR.17-route-recording-history-and-replay.md)
can actually show. The [service cursor test](../../packages/tracker_service/test/recorded_history_test.exs)
covers a late upload during traversal. G04 and G08 still need the complete
journey through the actual assistant and clients.

1. Open a day with multiple pages and a no-fix gap. Ask where the asset
   stopped during the gap. Compare the native rows, player and answer against
   the same generation, time basis and coverage. A page edge or missing fix
   alone cannot establish a stop.
2. While the answer is pending, ingest a delayed fix inside the window,
   then deliver that upload again. Continue on the original cursor. Neither
   the next page nor the explanation may splice in the new fix. If the
   snapshot is no longer available, require a fresh read and say why.
3. Refresh explicitly. Verify one new report in event order, recompute gaps
   under the selected policy and identify which earlier conclusion changed,
   if any. Compare the refreshed answer to the new native result. Record page
   reads and response time for both short and long histories at the same
   page size. Flag any full archive scan just to explain the visible page.

### Milestone acceptance gates

All gates are open for the expanded profile. Local documentation checks validate
contracts/references, not these runtime behaviors.

| Gate | Required observable evidence |
|---|---|
| G01 Complete coverage | Every capability, journey branch and required page family has its owning implementation, unavailable path and acceptance; no disabled control/screenshot waives required smart-bike or host behavior |
| G02 Sole authority and absence | Canonical position, identity, rules, archive, queries and permissions remain native; generic conversation/work/serving reuse Refpath; no duplicate runtime/ledger; native tracking/static controls operate with the agent absent or failed |
| G03 Current scope | Populated foreign scopes/Things, revoked credentials, stale generations, reused association epochs, ingest-only grants and cached sessions cannot read unauthorized history or act on the wrong asset |
| G04 Grounded evidence | Native and assistant status/history/query values, clocks, units, snapshots and gaps agree; unknown/partial/no-fix is not zero/live; interpolation or user prose cannot create positions, trips, physical presence or theft conclusions |
| G05 Exact native review | Protection/enrollment/provisioning/access/privacy changes show exact consequences and use current native permission/review; edited/stale inputs invalidate approval; generic physical requests dispatch nothing in M1 |
| G06 Disclosure and abuse controls | Model egress is separately admitted/minimized, secrets/private identifiers stay protected, OS denial cannot be bypassed, public Safety is source-free and actual hardware tracking-state/unauthorized-association controls are qualified |
| G07 Interruption and uncertain effects | Lost replies, host/app restart, cancellation, scope switch and provider change recover original tasks/operations without duplicate writes, retargeting, new budgets or automatic retry of unknown physical/configuration results |
| G08 Real client experience | Browser, physical Pi and iPhone share native policy/review/results; independent Zig consumes only public protocol. Routed API-backed UI, keyboard/screen reader, touch, zoom/reflow/themes, offline and native lifecycle cases are exercised separately from previews |
| G09 Required external lanes | Exact public Refpath/model profile, real TAT140/EYE/carrier, smart-bike, physical Pi, signed iPhone and notifications have their own executed evidence. Internal schemas, fake peers, QEMU and unsigned builds do not count as those passes |
| G10 Release and operations | All required WTR.12 target axes and native WTR.13 gates pass for their actual scope; backup/restore, retention/deletion, credential custody, incident/abuse response, signed distribution and recovery retain actual artifact/profile evidence and unresolved obligations |

## Phase 0 — package and verification foundation

Create the Mix library, formatter, test helper, LICENSE/NOTICE, contribution and
security guidance and explicit package file list. Declare WTR.13's runtime floor
and exact verification lanes. Do not manually write generated release history.
GitHub workflows/action pins/topology and release automation require separate
authority and are not changed by this plan.

Implement catalogue validation, local documentation/spec-link checks and an
explicit complete local gate. Reject duplicate IDs/keys, missing files, unresolved
references, invalid statuses and evidence promotion without evidence records.
Validate required delivery targets and their prerequisite graph separately from
contract-reference edges and optional dependency installation.

Acceptance: clean compile with warnings as errors, full configured gate,
documentation build and inspected archive. An isolated consumer starts no Tracker
process and imports no optional host/runtime code. Missing available upstream
releases are reported without overriding constraints. Development paths use
`WOTEX_PATH_DEPS=1` only under WTR.10. This foundation milestone alone does not
establish the fixture pipeline implemented in the later phases.

## Phase 1 — observation, resolution and reference-fixture decoder

Implement admitted Observation/Evidence/Profile/Capability/Resolution/Error
values, immutable catalogue input, declarative matching and explicit identity
association. Then implement the pure RAWv2 decoder before materialisation.

Acceptance: exact/unknown/ambiguous/candidate-only inputs; catalogue permutations
and conflicts; complete lineage and identity collision cases; malformed/oversized
JSON and bytes; unavailable/mixed/zero values; source-derived ordinary and extreme
Ruuvi vectors. False/zero and numeric types survive serialization unchanged.
Changing any identity-relevant field breaks identity equality. No process, clock
read, hardware, persistence or wire-selected callback module is involved.

Pin source snapshots, profile/decoder versions and units with fixture expectations.
Ruuvi RAWv2 is retained only as deterministic software regression data; no
RuuviTag is a purchase, product or hardware qualification target.
Documentation vectors are not real-device captures. Preserve raw evidence and
quality without inventing movement state or battery percentage.

## Phase 2 — self-contained model and materialisation

Implement one environmental-sensor TM and explicit capability mapping under
WTR.04. Use upstream model/TD constructors and JSON admission. Pass explicit
pseudonymous identity, security and deployment Forms. No model network resolver,
general inheritance engine or templating language is included.

The pure materialiser now also accepts a self-contained Action only when a
trusted decoder emits its closed Action capability, the immutable profile maps
it to that Action and deployment supplies an exact `invokeaction` Form. Packaged
profiles still declare no Actions. Service authorization, durable dispatch and
physical effect evidence are separate later boundaries.

Acceptance: fixture -> observation -> resolution -> decoder evidence -> capabilities
-> TM selection -> validated TD, with fixed canonical output and no Tracker-created
processes. Exercise every WTR.04 failure case and retained provenance. Unsupported
affordances are absent; missing mandatory capability/Form/security fails explicitly.

This completes only the first pure software milestone. Synthetic Forms do not
prove a reachable endpoint. This milestone excludes live scanning, Runtime,
Directory, databases, CLI/server/UI, cellular listeners, firmware, LoRaWAN and AI.

## Phase 3 — service, machine API, durable store and Runtime proof

The durable SQLite foundation is implemented in `packages/tracker_service/`;
the authenticated import/enrollment/materialisation facade is implemented.
The privileged transaction port atomically persists transport-health, heartbeat,
low-battery, motion/trip and geofence state with stable event intents and restart
restoration.
The bounded HTTP/OpenAPI/SSE foundation, public resource history and Runtime
Property reads and committed-value subscriptions are implemented. The standalone host startup and HTTP CLI are
implemented and tested from source and bundled artifacts. Darwin ARM64 releases
and Linux ARM64 OCI pass their local lifecycle probes, including CLI Property
resume, actual Runtime HTTP-binding subscriptions and configured, key-redacted
notification-delivery composition from production archives.
The optional UI composition now supports source-tested enrollment and asset
inspection. Its local UI package consumers and Darwin/Linux bundled artifacts
pass the first browser lifecycle probe. Later rule/analytics workflows remain
required. See
[executed evidence](../evidence/implementation.md).

Add the explicitly started shared service, server host and CLI using imported
observations first. Introduce only the real host's needed discovery/state/clock
ports. Volatile per-instance state is an early development substep only. Consume
Runtime ExposedThing/ConsumedThing APIs with host-owned handlers, credentials,
transport and an actual client through the HTTP or MQTT binding. A binding does
not supply an HTTP server or MQTT broker/client.

Implement the foundational WTR.07 HTTP/JSON/OpenAPI/SSE resources and WTR.06
durable local SQLite storage. Rule-specific and analytics operations are completed
with Phases 6 and 12, through this same interface. They remain required for the
full service/product; early foundation acceptance must state its smaller scope.
Fix driver/schema, transactions, commit outcomes, retention, migrations, backup
and crash recovery before persistence code. Ship service-only and UI-enabled
compositions; Phoenix is not needed by the machine API.

Acceptance: a fixture-generated TD drives a real local software-peer Property
read and a subscription where the selected binding implements it. Test two
independent instances, authorization, unavailable values, unsupported Forms and
teardown. Directory registration is a separately configured integration.

Additionally test snapshot-to-stream continuity, cursor expiry, re-authorization,
scoped idempotency, operation-status lookup, conditional writes and failure
injection across commit/publication/cleanup. Build a bundled release and OCI image
for declared architectures; exercise them with an independently executed
protocol client that imports no production domain modules. The bundled host may
use its own ERTS and must require no external BEAM toolchain. Repository clients,
generators, consumers, build orchestration and images contain no Python. No
external database server, AI provider, Lab or UI is required for this service
gate.

The service now also admits caller-scoped Action intents against the exact
current Thing generation. Schema 9 retains the private input and access proof;
the public status omits both. An optional supervised dispatcher rechecks durable
revocation and TD identity, claims unknown before one WoTEx Runtime invocation,
and never retries a claimed intent. HTTP admission/status and OpenAPI 1.39.0 are
covered with a synthetic Runtime transport. No packaged Action, device adapter
or physical-effect evidence is claimed.

## Phase 4 — passive BLE hardware proof

Fix the public scanning adapter and WTR.13 lifecycle budgets before implementation.
The existing `wotex_ble` owns generic BLE/GATT. GATT discovery is not a passive
scanner, and its accepted native backend target is not assumed finished. Missing
upstream work remains explicit and must pass its own acceptance.

The public passive-advertisement software boundary is now fixed independently
of an OS backend. A serialized ingress admits a closed capture carrying receiver,
address type, bytes, manufacturer ID, RSSI and simulator/integration provenance;
it never treats the observed address as identity. An explicitly started scanner
pulls at most one capture from its configured adapter, isolates adapter calls
behind finite deadlines and gives the ingress backpressure without an unbounded
mailbox. Exact retransmissions reconcile through deterministic operation IDs.
The standalone host can compose a finite Ruuvi simulator only in dev/test builds
from a separate private configuration. This is simulator-class evidence, not a
live scanner or hardware qualification.

The read-only active-probe software boundary is now implemented independently of
passive scanning. An explicitly started service owner admits a finite host
allowlist of exact profile/probe revisions, GATT targets, deadlines and byte
limits only after reconciling them with the same immutable profile catalogue. It
rechecks current `interact` authority and isolates each adapter call in a
monitored worker. The optional concrete adapter performs one byte read on a
host-owned `Wotex.BLE` session. Closed profile byte predicates admit its canonical
private result and recompute only the nominated passive candidate. Tests cover
absence, permission denial, revocation, catalogue/plan conflicts, concurrency,
deadlines, cancellation, caller and worker loss, malformed/oversized returns,
target redaction, promotion, rejection and uninformative mismatch. This does not
select a peer, enroll a device or mutate canonical state.

Qualify one OS/controller/backend lane at a time. Linux, macOS and Nerves/Pi 5
are separate claims. Imported captures remain available regardless of live support.

Acceptance: redacted real advertisement -> capture facts -> profile/evidence ->
validated TD -> host/Runtime observation. Exercise adapter absence, active-probe
denial, slow consumers, cancellation, owner loss and private-address changes.
Dependency load must not power a radio or begin scanning.

## Phase 5 — direct cellular tracker

Select exact finished device/firmware and operator-controlled endpoint after
WTR.09 qualification: TAT140 is the first target; ATC700 is separately qualified.
Pin authoritative framing, codec/IO, checksum, identity, acknowledgement and
resource/deadline contracts before opening a listener.

Separate bounded framing, session negotiation, pure decoding and authorized
admission. Use OTP sockets or one justified host listener library, not a duplicate
WoT stack. IMEI/CRC is not authentication. Login/heartbeat/command messages need
not contain positions; a data frame may contain multiple records.

The pure protocol slices now validate bounded Codec 8 Extended TCP data frames
against the manufacturer's documentation vector and parse the length-prefixed
15-digit IMEI login across every split boundary. Framing retains one bounded
incomplete frame, handles concatenated input, checks both record counts and
CRC-16/IBM, and preserves unknown fixed and variable IO values without device
semantics. The session seam derives a keyed private identity lookup and maps
accepted, duplicate, rejected and unknown durable outcomes to full ACK, zero ACK
or close-without-ACK. An explicitly started service bridge now maps keyed IMEI
digests to private credentials, serializes packet admission, retains the exact
frame in one atomic observation and reconciles deterministic operation receipts
before deciding the disposition. An explicitly started bounded listener now owns
clear TCP sockets with finite connection and buffer budgets plus absolute login
and incomplete-frame deadlines. An independent Erlang peer imports no production
domain modules and exercises coalescing, every login and official-frame split,
concatenation and retransmission over real sockets. Wire tests also cover
truncation, malformed and oversized frames, capacity, timeout and connection
loss before and after commit. Documentation-qualified TAT140 and ATC700 profiles
now share one closed record engine while retaining distinct revisions. Both keep
every AVL record and unknown IO field while mapping movement, battery voltage
and valid GNSS positions; ATC700 additionally maps its documented battery-level
IO. The durable cellular observation now carries
an optional configured profile ID. A record-aware import builds stable capability
claims plus per-record transport, measurement and position evidence. An explicit
service decoder entry atomically persists the raw frame, exact resolution,
complete private bundle and ordered public record projections; retransmission
still reconciles at the original packet boundary. The bridge also returns an
explicit atomic batch receipt whose stable per-record operation identities carry
the accepted, duplicate, rejected or unknown frame outcome. Generic cellular
Thing Model revisions materialise position, motion and battery-voltage
Properties, plus ATC700 battery level, from that bundle. The standalone host now
admits a separate private cellular document, selects one fixed packaged
Teltonika profile contract for both ingress and API operations,
supervises the bounded listener and resolves the current service after restarts.
The Nerves source host can opt into the same root-bound document and supervision
without adding the listener to its default image. Its host integration sends the
two-record fixture through a real TCP socket and inspects the persisted result.
Operator network/firewall controls, any protocol-level encrypted alternative and
all real-device evidence remain subsequent work.

Acceptance: independent fixtures and software-peer tests for every split boundary,
coalescing/truncation, counts, unknown fields, ACK outcomes, reconnect, duplicates
and unknown commits; then real direct-to-operator evidence with exact firmware/
network. Telemetry support does not establish a qualified physical Action.

## Phase 6 — deterministic tracking and policy

The pure tracking foundation admits normalized position evidence, versioned
freshness policies with explicit clock qualification and deterministic
multi-source selection. Evidence-bound event ordering implements fixed timestamp
ties, bounded late arrivals and modular sequence wrap/reset/reconnect semantics.
The trusted profile-decoder seam now accepts bounded normalized position claims,
content-identifies them with the observation and catalogue snapshot, constructs
ordinary `Position` values through the complete evidence bundle, and revalidates
stored output without rerunning code. Ruuvi RAWv2 remains explicitly
positionless. The service can now admit an exact trusted catalogue/model/decoder
set, selects its configured callback only after deterministic resolution, and
commits a redacted public position state beside private complete evidence.
Bounded circle/polygon membership is implemented with explicit boundary,
uncertainty and antimeridian rules. See the
[position guide](../guides/positions.md) and
[geofence guide](../guides/geofences.md). Ordered baseline, entry/exit, bounded-gap
and fence/rule-edit recomputation are implemented with stable event identities and
explicit live/replay effects. Sparse crossing inference identifies both endpoints,
enforces time/distance gaps and makes no route or crossing-time claim. The service
re-evaluates complete crossing inputs and atomically deduplicates its stable event
intent without inventing canonical state. Two-fix motion classification implements
bounded distance/speed uncertainty, hysteresis, impossible-speed rejection and
gap handling. Consecutive-segment dwell establishes stationary/moving state and
stable trip start, stop and interruption events without treating one segment as
a trip. Bounded trip-distance reconstruction sums only adjacent segments proved
moving and retains explicit exclusions. Bounded route replay now orders exact
position samples under an explicit clock/quality policy and creates visible
segment breaks after rejected positions or excessive time/distance gaps, without
inferring a missing path. The service reconstructs those samples from private
retained evidence and exposes snapshot-pinned public pages whose pseudonymized
missing/ambiguous exclusions split segments; continuity is explicitly local to
each page. The service atomically persists pending
dwell, active-trip state and stable trip event intent with restart recovery. See
the [motion guide](../guides/motion.md).
Thing-bound trip start, stop and interruption alerts are also available through
a dedicated newest-first, snapshot-pinned page, separate from unrelated rule
alerts. The shared browser presents that exact event timeline, pairs endpoints
only within one displayed page and reauthorizes bounded cursor-free exports; it
does not infer distance from the event page. A separate read-authorized service
operation now reconstructs an immutable completed trip from at most 100 exact
retained position materialisations under the policy committed at trip start. It
publishes bounded distance and explicit segment exclusions without private
evidence identities; incomplete, ambiguous and noncanonical cohorts fail
closed. Its default 30-day half-open UTC window is submitted to the service,
while fixed-offset timezone and exact millisecond/second interval controls
remain presentation choices recorded in the export. Fixed offsets are labelled
as not following daylight-saving changes. Each terminal event now links to a
dedicated shared final-summary screen. It validates and displays exact bounded
metres plus every included/excluded segment, retains valid content across a
temporary read failure and reauthorizes an identity-matched bounded export.
Closed fixed-offset timezone and metre/kilometre/international-mile controls are
presentation-only; conversions declare three-decimal rounding, retain canonical
metres and are recorded in the export.

Receiver-observation heartbeat state is implemented as a pure caller-ticked rule
with exact overdue equality, newer/historical ordering, recovery, revision
recomputation and stable live/replay events. See the
[heartbeat guide](../guides/heartbeat.md). The service atomically persists its
canonical state, history and stable event intent with restart recovery. The
explicit service host now rebuilds bounded monotonic deadlines and commits live
ticks without dispatching physical Actions.

Low-battery state is implemented over content-bound measurement samples with
explicit kind/unit scope, freshness, future skew, suspect-quality policy and
separate low/clear thresholds. It never derives percentage from voltage. See the
[battery guide](../guides/battery.md). The service atomically persists its
canonical state, history and stable event intent with restart recovery. Bounded
freshness/future-skew scheduling is implemented. Principal-isolated APNs endpoint
registration with encrypted token custody and rotation is implemented;
live alerts now atomically stage minimal per-endpoint references. An explicitly
configured supervised dispatcher rechecks current authority and exact endpoint
revision, records distinct provider outcomes and preserves retryable work. The
explicit ES256/HTTP/2 APNs adapter is implemented; provisioned physical delivery
and notification tap routing remain subsequent work.

Suspicious movement is implemented as a pure three-valued conjunction over
confirmed motion and content-bound armed/owner-presence facts. Unknown presence
remains unknown unless the rule explicitly treats it as absence. See the
[suspicious-movement guide](../guides/suspicious-movement.md). Atomic host
deduplication now restores all inputs, re-evaluates the rule and records its event
intent without synthetic state. The service now commits an authorized, retained
`asset.armed` fact for an enrolled Thing and exposes only its reviewed public
state; this administrative operation claims no device contact. The service also
admits a complete exact or strong `owner.present` fact associated with the Thing,
requires its receiver observation time to advance and exposes no private evidence.
Administrators can now save a suspicious-movement definition that privately
binds the exact referenced motion policy for the same Thing, with closed fact-age,
future-skew and unknown-presence treatment. The event-only definition creates no
synthetic rule state. Definition saves, motion materialisations, arming changes
and owner-presence admissions now reevaluate exact live bindings and stage a true
result's intent and alert inside the triggering transaction. Principal-isolated
APNs endpoint registration, encrypted token custody, rotation and removal are
implemented. Live alerts atomically stage minimal per-endpoint references;
the provider-neutral supervised dispatcher and durable outcome handling are
implemented. The explicit ES256/HTTP/2 APNs adapter is implemented; provisioned
physical delivery and notification tap routing remain subsequent work.

Transport degradation is implemented as pure state over content-validated
transport decisions and a deployment-declared healthy candidate set. Fallback
and no-route outcomes are distinct from pending, unknown and stale decisions;
degradation, recovery and rule-edit events have stable identities. See the
[transport policy guide](../guides/transport-policy.md). The service now
atomically persists this rule's canonical state, history and stable event intent
with optimistic prior-state identity and restart recovery. Decision
freshness/future-skew scheduling is now implemented. Thing materialisation
triggers geofence evaluation against committed evidence, and every newly
recorded live geofence or suspicious-movement event atomically stages the same
minimal per-endpoint notification reference as other live rule alerts. Provider
acceptance, physical delivery and mobile tap handling remain separate acceptance
gates.
Readers can inspect every persisted rule kind's current status and history through
the read-only service `rules` resource without receiving its private evidence.
Administrators can now persist versioned heartbeat, battery, motion, geofence and
suspicious-movement rule definitions for enrolled Things through the service.
The suspicious definition binds one exact same-Thing motion policy privately;
saving it does not manufacture a current status. Saving a stateful definition
and materialising its Thing evaluate it atomically against committed evidence;
snapshot position rules fail closed unless the bundle has exactly one position,
rather than inventing source selection. For an ordered cellular bundle, rules
select only samples parented by its validated final record, matching the current
state projection and preserving an explicit final no-fix result. The scheduler
ages the time-driven state. Every
rule event becomes a public alert, and administrators can acknowledge a live
alert once. The shared browser can inspect and conditionally change the retained
arming fact for an asset with a motion definition. Closed owner-presence evidence
can now be admitted through a separate administrator workflow from one complete
bounded `PolicyFact` JSON document. It captures a stable operation reference,
requires explicit confirmation, recovers a lost reply without resubmission and
retains no private fact in page state. Readers receive only the exact reviewed
public projection. The browser never creates absence from missing evidence and
the import does not claim a fresh physical detection. Suspicious-movement
orchestration is implemented at definition, motion, arming and presence mutation
boundaries. Notification endpoint registration is
implemented and live alerts atomically stage delivery references. Explicit
provider-neutral dispatch, exact authority/revision rechecks and durable provider
outcomes are implemented. The explicit ES256/HTTP/2 APNs adapter is implemented;
provisioned physical delivery and the mobile tap path remain open.

Implement explicit time/freshness, quality selection, motion/trips/stops,
geofence membership/transitions, heartbeat, suspicious movement, low-battery,
late-data handling, deduplication and transport-policy values under WTR.05/06.

Fix remaining rule revisions, thresholds and event idempotency before each state
machine. State transitions are pure; persistence
atomically records state, deduplication and event intent. Baseline needs no Nx/AI.

Acceptance: independent replay/property expectations, jitter and threshold equality,
first membership, sparse inferred crossings, antimeridian/boundary cases, missing
accuracy, valid zero coordinates, counter resets and separate clock domains.
Historical processing must not retrigger live physical Actions. A limited sensor
profile remains valid but cannot satisfy missing smart-bike hardware requirements.

## Phase 7 — optional LoRaWAN integration

Select hardware only after WTR.09 and operator key/network-server control.
Preserve network-server reception/deduplication evidence separately from application
payload decoding. No LoRaWAN server or external decoder runtime enters the core.

Acceptance: exact regional/network/device record and bounded real path. Radio
capability and network ACK do not imply nationwide coverage, application delivery
or physical control. This integration is not a prerequisite for other phases.

## Phase 8 — bootable Pi 5 service and local control panel

Implement WTR.14 in `hosts/nerves/`, beginning with headless firmware and
fixture/software-peer ingress. Boot explicitly starts the accepted service.
Qualify the exact target runtime, board, EEPROM, media, network and update path.
Add BLE only after its controller/backend passes Phase 4.

The source host now has a create-only offline provisioner that stages the shared
private service document, operator-token file and data directory for the fixed
appliance runtime root. It also creates a private one-time storage marker. A
successful SQLite startup advances that marker atomically; later missing,
unsafe, corrupt or unsupported storage fails with `recovery_required` instead
of becoming an empty store. Provisioning never replaces an occupied path or
emits the bearer. An explicit all-or-nothing direct-TLS mode now validates a
bounded supplied certificate chain and matching unencrypted key, copies private
create-only material to fixed runtime paths and emits no contents. Certificate
issuance/trust/renewal, on-device credential creation and the exact physical
media installation path remain required acceptance work.
Loopback startup without provider-token delivery remains available without NTP;
direct TLS startup and APNs provider-token delivery require a positive
synchronization result from the current NervesTime runtime before any store or
listener starts. Hardware RTC and drift qualification remain physical deployment
work.

The appliance source can explicitly include the direct-cellular listener. An
enabled image loads only the fixed private `/root/tracker/cellular.json`, requires
the packaged TAT140 contract and supervises the bounded listener beside the HTTP
service. No flag means no cellular socket. Host tests cover IMEI negotiation,
two-record Codec 8 Extended admission, acknowledgment, durable inspection and
shutdown through the composed appliance. This is software composition evidence;
clear-TCP network policy and all board, modem, SIM, carrier and tracker evidence
remain deployment work.

The appliance source can now independently include notification delivery. Its
closed build choice requires the fixed private `/root/tracker/apns.json`, admits
the same `wtr.apns-host.v1` provider/dispatcher document as the standalone host
and supervises that dispatcher under the service. The appliance reports both
cellular ingress and notification delivery as configured only from their actual
composition. Because APNs JWTs are time-bound, the selected composition requires
current runtime clock synchronization even when the service itself is loopback.
APNs-enabled headless and kiosk source profiles compile on the pinned target
runtime; no firmware artifact, provider exchange or physical push acceptance
follows from that source check.

The offline command can also create the kiosk's closed, loopback-only browser
document with an independently generated session secret when the operator gives
a distinct browser port. Its version-two document binds one configured scope to
the exact private operator token. The kiosk authenticates that token only into
the server-held session store, launches Cog with a 60-second single-use nonce,
accepts the exchange only from loopback and redirects the encrypted HTTP-only
session directly to Setup. The bearer never enters the launch URL, cookie,
rendered page or LiveView assigns, and service reauthorization still governs
expiry and revocation. This does not add UI dependencies to the headless image
or constitute on-device credential creation or physical display acceptance.

A separate read-only offline recovery command validates that a restored private
tree retains the initialized instance/path marker, contains no interrupted
generation or SQLite sidecars, and has the expected application identity, a
schema/table contract matching the current image and a passing integrity check.
It performs no copy, migration or repair. Physical backup media and restore
trials remain required.

The Pi profiles also enable the pinned Nerves Runtime startup guard with a
600-second heart initialization timeout. Tracker withholds its OTP application
started state until the initialized storage identity, actual bound listener and
writable exact-current-schema store pass one synchronous core-health check. Thus
runtime firmware validation cannot accept a pending image on a UI-only or
storage-broken boot. Physical bad-image, interrupted-update and revert trials
remain required.

The isolated ARM64 QEMU profile now exercises a real software-peer ingress
boundary rather than health alone. A random private QEMU-only credential submits
one deterministic Ruuvi RAWv2 observation through authenticated loopback HTTP,
the probe requires the decoded public state to contain the expected 24.3 °C
temperature, and reboot repeats the exact idempotency key/body to require the
durable operation replay. Neither Pi profile includes the fixture. This is
virtual protocol, decode, persistence and replay evidence, not radio or physical
network qualification.

This Ruuvi packet is legacy software-fixture evidence, not the selected product
topology. Replace it with a deterministic TAT140 IMEI/Codec-8-Extended TCP peer,
ACK assertion and retained tracking-state check before marking Pi development
complete. The local peer requires no physical device, SIM or carrier.

Complete both product profiles: durable headless service on `nerves_system_rpi5`
and shared LiveView on `kiosk_system_rpi5` with local Cog display. Physical touch
acceptance covers setup, map/history, graph gestures, keyboard/focus/scaling,
offline use and browser failure without ingestion loss.

Execute storage/reboot/power-interruption, full/unmountable filesystem,
firmware-validation and rollback tests on the actual target. Fix and measure
boot/render/memory/power budgets before qualification. A cross-build, HTTP response
or browser on another computer cannot complete local-panel acceptance.

## Phase 9 — required agent-led product profile

Deliver WTR.11's qualified public Refpath consumer and WTR.15's complete
agent-led journeys through the existing shared product. Explicit host enablement
is required; native/core paths remain independently usable. The
[first agentic milestone](#first-agentic-product-milestone) lists all remaining
packages and gates. Public profile conformance and real Tracker consumer
evidence cannot be replaced by private-source or promotional prerequisites.

The provider-neutral projection boundary is now present. A caller supplies an
exact disclosure policy for one current Thing generation; the service
reauthorizes, refetches the current validated TD and emits only explicitly named
read-only Property tools and proposal-only Actions with primitive closed schemas.
Stable tool identity includes the Thing, generation, affordance and operation.
No Forms, endpoints, credentials, observations or stored values leave through
this boundary. An explicitly enabled provider-neutral connector now supplies
the versioned synthetic transport seam. Disabled configuration starts no
process; absent or incompatible adapters remain unavailable without blocking
Tracker. Monitored workers enforce finite concurrency, deadlines, ordered event
and response limits, and terminate on cancellation or caller loss. Primitive
Action output is either denied or retained as `pending_review` under a closed
affordance-name policy; the connector cannot execute it. A real provider run,
complete public-profile integration and separately reauthorized execution
boundaries remain unclaimed.

Keep these synthetic projection/connector tests and labels. Additional required
acceptance includes scoped history/query and native command adapters, public
conversation/work/model integration, explicit disclosure, exact human review,
original-operation recovery, all client journeys and independent live
qualification. Generic physical Actions remain proposal-only in M1. A synthetic
boundary is not a product pass or public interoperability claim.

## Phase 10 — complete shared LiveView application

The first shared package and optional app-host composition implement sign-in,
bounded asset/observation browsing, one-file Observation JSON import in Setup,
source evidence, confirmed enrollment, later observation association, explicit
Thing provisioning and updates, retained
measurements and paged history. The host
owns the listener, credentials and supervision; the package calls the authorized
service facade. Stable operation URLs recover durable outcomes on reconnect.
Overview, asset-detail and retained state-history surfaces now present every
redacted position claim with its source, uncertainty, quality and qualified
times. Empty position collections and unavailable claims remain explicit; no
screen chooses a canonical source, infers a route or claims live connectivity.
The service boundary for a later history screen is implemented as authorized,
snapshot-pinned route pages with explicit gaps and page-local continuity.
The shared route-history screen now selects that closed policy, plots only the
returned page-local segments and exposes exact points, rejections, exclusions
and break reasons without a cross-page join. A bounded presentation viewport
provides keyboard-operable pan, zoom and reset controls at fixed zoom levels,
clamps navigation to the rendered coordinate space and resets whenever the query
or page changes. A bounded latitude/longitude graticule labels the geographic
extent and restores unwrapped antimeridian values to ordinary east/west labels.
Hosts may admit one closed, attributed offline map pack; the page draws its
bounded road, water and boundary line work only when the declared coverage
contains the complete route page. It reports missing coverage and never fetches
tiles, matches roads or joins gaps. Its bounded page export reauthorizes and
reproduces the displayed identity before emitting cursor-free JSON.
The asset page can also read declared scalar Properties from the committed
service snapshot through current `read` authority. Overview cards fetch each
asset's retained state separately and disclose unprovisioned, unavailable and
prior-source readings without claiming live connectivity. They also distinguish
armed, disarmed, unknown, unavailable and unsupported arming state. Assets with
a motion definition link to a shared arming screen whose administrator controls
use a stable operation, generation check and explicit confirmation; committed
state is reread before success and never described as a device change.
Assets with validated Action declarations also link to one shared Interactions
screen. It omits TD Forms and endpoints, admits only bounded primitive input
schemas, captures the exact Thing generation and operation identity before the
final confirmation, and sends at most one invocation mutation. Lost replies and
reconnects recover only through the durable Action-status read. Queued and
protocol-accepted outcomes remain distinct from device completion and physical
effect. The same route is inherited by browser, Pi and mobile host
compositions; offline mobile identity denies invocation and no Action enters the
offline cache.
Revocation, read-only denial, stale writes, lost replies and real HTTP session
security are exercised. The UI-enabled bundles also pass an authenticated
browser asset and restart probe. A shared Protection page and per-rule history
now present committed rule status without evidence. Administrators can add,
edit and delete heartbeat, low-battery-voltage, motion/trip and circle or polygon
geofence rules for a provisioned asset in the browser, and review and acknowledge
their alerts. Once a motion definition exists, the browser also creates and
manages an event-only suspicious-movement definition without inventing current
state. Its arming screen presents reviewed owner-presence state read-only and
keeps missing evidence distinct from absence. A separate reviewed-evidence page
accepts one bounded complete owner-presence fact for the exact asset from an
administrator, with a prepared operation, explicit confirmation, no automatic
retry and public-state verification after receipt recovery. It does not acquire
or qualify the physical evidence source. Position-policy forms preserve ordering, lateness, sequence,
uncertainty, geometry, gap and dwell fields without choosing among position
sources. Each provisioned asset
lists its live rule definitions, stops offering new rules at the service's
eight-definition limit and pages the alerts those definitions recorded.
Administrators can remove an enrolled asset from current views after a stated,
confirmed and recoverable operation. The service can also inspect exact retained
scope counts and delete all managed domain data through an explicitly confirmed,
generation-checked, recoverable operation while preserving revocations and the
bounded access audit. The shared Privacy page admits those exact counts, discloses
the limits of the managed-store claim, requires the literal confirmation phrase
and verifies the retained marker before reporting success; readers receive no
counts or destructive form. Hosts can opt into exact whole-scope inactivity
retention, enforced on access and by a periodic store check without allowing
reads to extend domain lifetime. A public Safety page carries the maintained
abuse analysis into every shared host without implying that software enrollment
authenticates hardware or detects unwanted trackers. An Activity page
pages the credential's recent committed changes for recovery. The shared Access
page also lists the current principal's token-redacted mobile notification
installations and removes one through an explicitly confirmed, generation-checked,
recoverable operation without deleting canonical alerts. Administrators can page
the bounded successful-access journal, including its coverage and truncation
disclosure, through the same exact local or remote service contract; readers do
not receive it, and invalid later pages preserve the last admitted snapshot. The shared package now
also provides a bounded HTTPS client whose closed action mapping
uses the same versioned service endpoints, validates exact envelopes and makes
ambiguous mutations recoverable without automatic replay. The primary shared
routes pass a reusable semantic-document accessibility audit with negative
fixtures. Complete workflows and physical keyboard, screen-reader, contrast,
zoom, touch and gesture acceptance on web, Pi and mobile remain open.

Implement WTR.15's shared components and `hosts/app/` after Phase 3; use admitted
fixtures before hardware is available. Do not wait for LoRaWAN or private AI.
Use LiveView/HEEx, ordinary forms, bounded streams and narrow browser hooks.

Acceptance: setup, overview, map/history/trips, protection, interactions, privacy,
recovery and evidence inspection through public services. Include revoked access,
bounded streams, unavailable capabilities and Refpath absence. Developer tools
are not the normal end-user flow; canonical state is not in socket assigns.

Finish analytics with Phase 12 and reuse the same overview/history/analytics
implementation on Pi and mobile. Their physical gates complete the cross-surface
claim. Headless consumers remain useful without any web package.

## Phase 11 — native WebView mobile companion

Implement WTR.15 in `hosts/mobile/`: shared LiveView, local Phoenix, bounded cache
and versioned remote service access. Evaluate Mob against required capabilities.
Supply narrow native bridges or choose another compatible shell where necessary;
never delete a requirement to accommodate a framework. Generic BLE work stays
in the existing protocol owner.

The versioned API exposes one current-access projection after read authorization,
including only the current credential's non-secret identity, requested-scope
grants and expiry. Both the in-process and remote HTTPS UI adapters consume that
projection. The remote adapter uses verified TLS, bounded one-shot requests and
stable mutation identity without automatic replay. The independent mobile host
now pins Mob 0.9.1 to Elixir 1.20.1 / OTP 29 without raising the root floor. Its
SQLite cache retains only size-, age- and account-bounded overview, history,
dashboard and map projections, labels age/completeness, securely purges on
authority changes, expiry and sign-out, and exposes no offline mutation or
physical-Action queue. The executable shell now composes the shared router behind
a bounded loopback-only Bandit endpoint and one Mob WebView. A fresh native
capability bootstraps an encrypted/signed HTTP-only session, remains required
through LiveView admission and session renewal, and never enters page assigns.
The exact local origin bounds navigation and WebSocket origin checks; canonical
external HTTPS links leave the bridge-bearing WebView. Mobile remote requests
invoke the Mob OS-resolver seam while preserving the configured HTTPS authority.
An app-owned iOS Mob plugin now provides two closed device-only Keychain slots,
explicitly disables synchronization and has no file fallback. Credential/cache
lifecycle wiring and cache/view synchronization now restore an account-bound,
read-only offline presentation and reconnect it through bounded native lifecycle
events. The pinned notification plugin and an optional supervised registrar now
request permission, register one installation-bound APNs endpoint through the
current authorized session and route an exact opaque notification reference to
the local shared alert screen. No provider token is persisted. Existing bounded,
reauthorized JSON exports now keep browser downloads while an exact closed bridge
routes their content to Mob's native text share sheet. Because the pinned
first-party Bluetooth plugin is peripheral-only, an app-owned CoreBluetooth
plugin now supplies the closed iOS central scan/connect/discover/read/confirmed-
write transport seam without duplicating tracker protocol or WoT mapping.
A development-only native peer now executes the complete closed bridge surface,
secure slots, lifecycle events, notifications, sharing and deterministic BLE
central flow through the real root screen. Signed Xcode/APNs configuration, a
qualified target profile and every physical native/device gate remain subsequent
work.

The standalone service host now closes the server half of that software seam.
It optionally loads a separate private `wtr.apns-host.v1` document, admits the
provider key, closed topics/scopes, generic copy and finite delivery budgets,
then supervises the existing dispatcher with the concrete APNs adapter. The
authenticated capability response distinguishes this configured composition
from an unconfigured service. No real provider call, signed entitlement, device
delivery or tap acceptance follows from that status.

The mobile host also owns a bounded distribution finalizer for the pinned
MobDev cohort's missing APNs release entitlement. It admits the exact embedded
App Store profile identity, re-signs with only the required production fields,
verifies the resulting signature and entitlement map, and preserves the original
IPA on every tested failure. This closes the software assembly seam without
claiming an Apple identity, signed artifact, upload or physical delivery.

Acceptance: real iPhone secure storage, authorized BLE central provisioning,
notification registration and cold/warm/background tap routing, suspend/resume,
offline inspection, server/account isolation, safe external navigation, bounded
bridge and signed installation. Verify exact plugins/runtime/SDK, not just wrapper
tests. No permanent background BEAM or automatic offline Action replay is assumed.
Phone-as-tracker support has its own source/profile qualification.

Document local Xcode builds and reproducible distribution. Account, signing and
funding prerequisites can block distribution but cannot waive acceptance.
Sponsorship and external build tools are not runtime dependencies. Public upload,
store submission and account operations require separate authorization.

## Phase 12 — interactive analytics and prompted queries

Implement WTR.16 telemetry, bounded local operational history and deterministic
queries over durable tracking data. Add shared live graphs, pan/zoom, filtering,
accessible tables, saved rolling dashboards and fixed incident snapshots.
UI and non-Elixir clients use one closed query/result schema.

The query foundation and first service adapter are present: closed
content-identified rows, absolute UTC query/result values, bounded numeric bucket
aggregation, stable last-observed ties, explicit missing/quality exclusions and
preserved gaps. The service reauthorizes against a pinned SQLite snapshot,
exposes the same closed documents to independent HTTP clients, bounds global and
per-principal work, and cancels timed-out or abandoned scans. The transactional
service now also saves, versions, executes and tombstones owned absolute and
rolling query definitions with closed visualization options; each rolling
execution resolves and returns fresh absolute bounds. A closed telemetry
vocabulary now covers requests, queries, import admission/decoding, transactional
commits, forward-queue depth and overflow, publication reconciliation and store
resource checks. The explicitly supervised bounded ETS collector gives the
default host restart-identified local operational history. Snapshot-pinned
bucket pagination now excludes concurrent commits and reauthorizes every page.
The explicit HTTP host now adds global BEAM memory/process/port samples to that
collector. Host-only operational pages pin its epoch and high-water sequence.
The shared operational view also binds a closed UTC time window to that snapshot,
spaces discrete marks by elapsed time and discloses its 1,000-point projection
limit while retaining exact 25-row pages.
An optional asynchronous exporter drains sanitized samples in bounded batches
through a host adapter. Its acknowledgement checkpoint survives ordinary retries
and explicitly reports retention gaps or collector restart; destination transport,
authorization and any remote query adapter remain host policy.
The shared browser now executes a bounded per-asset structured query and shows
its committed snapshot, bucket values and exclusions in line/area/point graphs
and an accessible table. Gap-separated paths and time-window controls support
historical exploration. A valid/suspect quality selector feeds the same closed
query and persists with a saved definition. The optional browser host records
closed LiveView render durations and marked reconnect outcomes in the same
volatile collector without retaining socket parameters or page data. Initial
connections and reloads are not classified as reconnects. The Nerves and
standalone Linux service hosts also record fixed procfs available-memory,
BEAM-process RSS and one-minute-load samples. The Darwin host records the same
closed measurements from fixed, bounded macOS system tools under its own source
label; adapters for other operating systems remain. The unsaved
per-asset analytics page can opt
into a five-second committed-event check that reruns only after a change, keeps
the selected duration while moving to the newest retained asset state, marks a
temporary failure stale and stops on terminal denial or historical navigation.
General dashboard composition and scope-authorized link sharing are implemented;
a recorded real public-provider prompt run and the physical UI acceptance gates
remain.
The shared browser can also list saved query definitions and rerun one under
current read authority. Administrators can save a displayed graph with a fixed
or rolling window and recover a lost reply by operation reference.
They can also save it as an incident snapshot pinned to its committed generation
and result identity, which later commits do not change. They can
edit its title/view or delete it with the same generation and receipt rules.
An open saved dashboard can follow committed changes: it checks the committed
event cursor every 5 seconds, reruns only after a commit, reruns a rolling
window every 30 seconds, retains a marked stale result through a temporary
failure and clears it if the definition or read authority disappears.
The currently displayed query result can also be exported as its exact closed
JSON document without selecting a new snapshot.
Administrators can select two to eight saved definitions with identical query
settings and window policy and distinct series, then save a new multi-series
exact-table dashboard with a generation check and recoverable operation receipt.
This covers compatible series comparison, not arbitrary dashboard composition.
Saved multi-series queries also support line, area and point views on a shared
value scale, while keeping per-series gaps and tables visible.
A credential-free relative link shares any saved definition only with recipients
who independently hold current read access to the same scope; it is never an
authorization grant.
A reader can temporarily switch the current saved result between graph and
table views without rerunning it or changing the stored definition.

Add an explicitly configured public model adapter for question-to-query translation:
synthetic boundary tests plus a separately recorded real-provider execution.
The service validates, authorizes and executes queries. Optional BeamLens and
Refpath investigations retain the same policy boundary. Exporters are optional.
A dev/test-only local Responses peer now covers the complete schema-only request,
closed proposal/clarification decoder and failure boundaries without a network
or provider account; the separate real-provider execution remains an acceptance
activity.

Acceptance: known-answer queries, scope isolation, native numeric fidelity,
missing/zero values, units/timezones, snapshot consistency, limits/cancellation,
malicious model output and provider/exporter/collector failures. Test dynamic
graphs and saved-query semantics on every required surface. Tracking and structured
analytics work with AI and remote metrics absent. A screenshot/notebook is not
dynamic-graph acceptance.

## Phase 13 — integrated smart-bike product

Execute WTR.15's same-tracker scenario across web, physical Pi panel, real iPhone
and an independent non-Elixir client with required hardware qualified. Verify
identity, evidence, units, generations and event IDs end to end. Kill/restart
components, disconnect networks, revoke access and replay duplicate ingress while
preserving durable history and preventing repeated physical effects.

The executable local-development lane now runs the same durable simulated Thing
through the remote web client, local Pi client, native mobile cache/lifecycle and
independent Zig HTTP consumer. Older Rust receipts are retained as historical
evidence; current host, Linux ARM64 and integrated receipts are generated by the
Zig consumer. The lane
performs an actual service restart, network
disconnect/recovery, reader revocation and duplicate passive ingress across the
restart, then proves retained history and the absence of physical Action intents.
This completes the software/simulator composition while leaving the physical
surface and live-provider acceptance below distinct.

Complete every required catalogue delivery target, resource budget, clean artifact
and operator recovery instruction. Signed install, actual distribution and store
acceptance are separate evidence, performed only with appropriate authority.
Missing prerequisites leave the affected gate unpassed. Neither a spec review
nor a successful subset is product completion.

## Dependency adoption and release gates

Before installing an integration, pin its source/release, inspect startup,
configuration and native dependencies, test absence/presence and run the required
runtime matrix in isolated consumers. New releases do not silently change an
accepted cohort. An Nx major version requires separate compatibility work.

Every implemented batch runs targeted tests followed by the complete WTR.13 gate
with no failed-only retry. Public library release additionally requires real BLE
evidence, a finished direct cellular lane, exact cross-repository artifact
compatibility and fixture/log privacy checks. No artifact is published by this plan.

Nerves, UI, mobile and analytics do not block the first pure software milestone,
but MUST pass before complete product acceptance. The qualified WTR.11 agent
profile is also required. LoRaWAN and private-source demonstrations remain
optional, advertised only after their own gates. Gate scope and evidence
must distinguish core software, library release, host/device and full product.

No push, tag, workflow trigger, publication, visibility change or device flashing
is authorized merely by this plan. Local builds and inspection are distinct from
publishing artifacts or writing a selected physical device.
