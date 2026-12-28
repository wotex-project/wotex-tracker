# Wotex Tracker

[![CI](https://github.com/wotex-project/wotex-tracker/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex-tracker/actions/workflows/ci.yml)
[![License: Apache 2.0](https://img.shields.io/badge/license-Apache%202.0-blue.svg)](LICENSE)
![Status: Experimental](https://img.shields.io/badge/status-experimental-orange.svg)

> [!WARNING]
> **WoTEx Tracker is experimental and is not yet physically qualified or
> certified.** Simulation evidence covers the earlier software baseline.
> The [agent-led milestone](docs/plans/software-implementation.md#first-agentic-product-milestone)
> still needs implementation and local acceptance across the shared app, Pi,
> iPhone and integrated product. Physical tracker and host tests, provider
> acceptance and distribution evidence remain outstanding. The [specifications](docs/specs/WTR-index.md)
> define the intended product, while
> [implementation evidence](docs/evidence/implementation.md) records what has
> been proven. Missing qualification must not reduce the product contract.

**Your trackers. Your infrastructure.**

WoTEx Tracker is a self-hosted asset-tracking system built around W3C Web of
Things contracts. It turns evidence from cellular trackers, BLE sensors and
other bounded inputs into durable tracking state, validated Thing Descriptions,
alerts, trip history and analytics.

The repository contains both the reusable Elixir/OTP library and the complete
product: a headless service, a shared LiveView application, a Raspberry Pi 5
kiosk, an iPhone companion and an independent Zig client. None of those hosts is
started by loading the library.

## Architecture

```mermaid
flowchart TB
    Device["Tracker or sensor"]
    Ingress["Bounded ingress<br/>Cellular · BLE · HTTP · MQTT · LoRaWAN"]
    Evidence["Immutable observation evidence"]
    Resolution["Profile resolution and decoding"]
    Model["Thing Model · capabilities · identity"]
    Description["Validated Thing Description"]
    Service["Tracker service<br/>SQLite · HTTP/OpenAPI · SSE"]
    Runtime["WoTEx Runtime"]
    Directory["Thing Description Directory"]
    Product["Shared product application"]
    Web["Web browser"]
    Pi["Pi 5 kiosk"]
    Mobile["iPhone companion"]
    Client["Independent clients<br/>including Zig"]

    Device --> Ingress
    Ingress --> Evidence
    Evidence --> Resolution
    Resolution --> Model
    Model --> Description
    Description --> Service
    Description --> Directory
    Service --> Runtime
    Service --> Product
    Service --> Client
    Product --> Web
    Product --> Pi
    Product --> Mobile
```

Transport is deliberately separate from meaning. A device can move between
supported ingress paths without changing the Properties, Actions and Events its
consumers understand.

## Current state

The product can be developed and exercised with deterministic
simulators, including restart, offline, duplicate-ingress and authorization
failure paths. It does not turn simulator results into claims about physical
hardware or public providers.

| Area | What is implemented |
|---|---|
| Tracker pipeline | Bounded observations, deterministic profiles, versioned decoders, capability and identity evidence, Thing Model materialisation and validated TDs |
| Ingress | Teltonika TCP/Codec 8 Extended, passive BLE, authorized GATT probing and imported HTTP observations |
| Service | Durable SQLite state, recovery, scoped authorization, OpenAPI/HTTP, resumable SSE, Runtime interaction and store-and-forward |
| Tracking | Position history, geofences, motion, trips, heartbeat, battery, suspicious-movement and transport-health rules |
| Product UI | WoTEx Lab styling, one-device map workspace, guided side panels, movement review, boundary drafts and confirmed protection; existing evidence, setup and analytics workflows |
| Hosts | Standalone service, shared browser application, Nerves headless/kiosk profiles and native iOS companion |
| Independent use | A Zig HTTP/SSE consumer that imports no Tracker domain code |

The recorded native baseline composition drives one simulated tracker through the remote web
client, Pi client, mobile cache/native boundary and Zig client. It proves durable
recovery, offline/reconnect behavior, credential revocation and idempotent replay
without configuring a physical Action.

The UI now uses LiveView with one Svelte map island, Vite and Phoenix Assets.
Tracker owns its copy of the Lab frontend controls. Its
[editable FigCraft journeys](docs/plans/lab-frontend-and-figcraft.md#figcraft-workspace)
use the local WoTEx design library. The application has no design tool or
Lab runtime dependency.

Configured cellular uploads advance the provisioned tracker's current position,
battery and last reception, evaluating its existing protection rules at the same
commit. World cartography loads automatically; viewed areas cache in persistent
app/host storage with quota and clear controls. History supports rolling
retention, selected reception-day deletion and complete-day JSON export. See the
[delivery plan](docs/plans/live-maps-and-history.md) and
[map-cache contract](docs/contracts/map-cache.md) for limits and acceptance.

No tracker hardware is needed for development: the
[container tracker simulator](scripts/simulator/README.md) sends real Teltonika
TCP packets to an isolated service, verifies live state/history/restart behavior,
and can drive the normal browser application with a finite live route.

For a counter that rolls over, the shorter direction wins. An exact half
turn stays ambiguous. Run `mix verify` with Z3 installed to check this rule
on the production comparison. The [ordering guide](docs/guides/positions.md#how-the-counter-comparison-is-checked)
explains the arithmetic and the [contribution guide](CONTRIBUTING.md#verify-counter-direction)
lists the prerequisites.

The 2026-10-25 quality-gate refresh passed both declared core runtimes, every
service/UI/host CI profile, frontend type/tests/build and the explicit container
scenario. Every coverage-gated project remains above 95%. The
[fresh receipt](verification/quality-gates-20261025.json) records exact commands,
results, lock identities and reproducible frontend assets; the
[implementation log](docs/evidence/implementation.md#documentation-reconciliation-and-full-quality-matrix--2026-10-25)
explains the fixes and scope.
Earlier image and QEMU receipts remain dated historical acceptance; they do not
claim that a newly rebuilt firmware image or physical device was checked today.

The detailed chronology and exact command evidence live in the
[implementation log](docs/evidence/implementation.md). Machine-readable receipts
are retained for the [Zig/integrated scenario](verification/zig-native-development.json)
and [Nerves virtual kiosk](verification/nerves-qemu-kiosk-boot.json).

## Physical qualification

The following claims still require the named
real system rather than another software seam:

- TAT140, EYE Sensor, modem, SIM, carrier and radio interoperability;
- Pi 5 display, touch, storage, power-loss and firmware-revert behavior;
- iPhone Keychain, CoreBluetooth, lifecycle, signing and installation;
- Apple provider acceptance, OS notification delivery and user interaction;
- public model-provider behavior and product distribution.

These are tracked independently so a missing device, account or distribution
channel cannot quietly weaken the software contracts. See the
[hardware qualification contract](docs/specs/WTR.09-hardware-qualification.md)
and [evidence policy](docs/specs/WTR.12-evidence-and-graduation.md).

## Start here

| If you want to… | Read… |
|---|---|
| Understand the product contracts | [Specification index](docs/specs/WTR-index.md) |
| Follow the evidence-to-Thing pipeline | [Materialisation guide](docs/guides/materialisation.md) |
| Integrate with the headless API | [Service contract](docs/contracts/service-v1.md) |
| Work on the product surfaces | [Application contract](docs/specs/WTR.15-product-and-mobile-applications.md) |
| Build automatic recording, route history and playback | [Route contract](docs/specs/WTR.17-route-recording-history-and-replay.md) and [delivery plan](docs/plans/route-recording-history-and-replay.md) |
| Understand maps and offline context | [World-map cache](docs/contracts/map-cache.md) and [offline cartography](docs/contracts/map-pack-v2.md) |
| Run without tracker hardware | [Container tracker simulator](scripts/simulator/README.md) |
| Run physical tracker qualification | [Physical lab catalogue](docs/labs/README.md) |
| Review the implementation sequence | [Software implementation plan](docs/plans/software-implementation.md) |
| Audit what has actually run | [Implementation evidence](docs/evidence/implementation.md) |

## How tracking works

### Evidence before identity

Every input first becomes a bounded, immutable observation. A versioned profile
must match deterministic predicates before its decoder can run. Unknown or
equally plausible devices stay unresolved; names, signal strength and AI guesses
cannot create identity.

The selected decoder produces measurements and capability evidence tied to the
exact observation, catalogue, profile and decoder revisions. Materialisation
then combines those facts with an explicit identity and Thing Model. The
[observation](docs/guides/observations.md),
[profile](docs/guides/profiles.md) and
[materialisation](docs/guides/materialisation.md) guides describe the boundary.

### Durable state and automation

The service commits evidence, public projections, operation receipts and event
intents atomically. Its rules cover
[position](docs/guides/positions.md),
[geofences](docs/guides/geofences.md),
[motion and trips](docs/guides/motion.md),
[heartbeat](docs/guides/heartbeat.md),
[battery](docs/guides/battery.md),
[suspicious movement](docs/guides/suspicious-movement.md) and
[transport health](docs/guides/transport-policy.md).

Public views are redacted projections. Raw protocol fields, receiver lineage and
private evidence remain behind explicit authority. A rule may create a durable
intent, but physical Actions require a stronger authorization and execution
boundary.

### One application, three surfaces

The browser, Pi kiosk and iPhone companion share the same LiveView screens and
tracking policy. The mobile host adds native secure storage, BLE, notification,
sharing and lifecycle bridges; it does not fork the product into a second UI.
An operator-controlled offline map pack can add roads, water and boundaries
without map-network access or invented positions.

Analytics operate on snapshot-bound history with explicit gaps and exclusions.
Users can inspect exact tables, graph bounded series and save fixed, rolling or
incident dashboards. Prompt-to-query support is optional and produces the same
closed query form; the deterministic product works without an AI provider. See
the [analytics guide](docs/guides/analytics.md).

## Supported hardware paths

| Profile | Role |
|---|---|
| Teltonika TAT140 | Baseline rugged GNSS/LTE Cat 1 tracker with direct operator-server delivery and EYE Sensor fields |
| Teltonika EYE Sensor | BLE companion with a closed, review-before-write mobile provisioning flow |
| Teltonika ATC700 | Optional cellular comparison profile; not required for baseline acceptance |
| Ruuvi RAWv2 | Decoder and simulator fixture only; not a product or qualification target |
| LoRaWAN | Optional future ingress for hardware and networks that pass the no-lock-in rule |

The [Codec 8 Extended guide](docs/guides/teltonika-codec8-extended.md)
documents the cellular framing, acknowledgements and preserved unknown fields.
The [ATC700 provisioning guide](docs/guides/teltonika-atc700-provisioning.md)
documents its separate password-only SMS/TCT plan, local demo mode and remaining
physical qualification procedure.
Hardware names describe qualification targets, not architectural dependencies.

## Design principles

- **Evidence before inference.** Identity and capabilities come from protocol
  evidence, not heuristics or AI guesses.
- **No required vendor cloud.** Supported hardware must have a documented route
  to operator-controlled infrastructure.
- **Transport is not semantics.** Cellular, BLE, LoRaWAN, MQTT and HTTP are
  ingress or interaction mechanisms; applications consume WoT affordances.
- **Stable library, explicit hosts.** Loading the library starts no scanner,
  listener, database, UI or telemetry process.
- **One authoritative service.** Web, Pi, mobile and third-party clients use the
  same versioned machine contracts.
- **Deterministic native tracking.** Discovery, decoding, materialisation, rules
  and analytics remain usable without a model provider. The complete product's
  required [agent-led milestone](docs/plans/software-implementation.md#first-agentic-product-milestone)
  uses an explicitly enabled host profile with native authority and human review.
- **Safe by default.** Ambiguity fails closed, private evidence stays private and
  physical Actions have a higher evidence and authorization bar than reads.

The maintained [abuse analysis](docs/security/abuse-analysis.md) covers dual-use
and anti-stalking risks, implemented controls and the limits of those controls.

## WoTEx boundaries

WoTEx Tracker consumes the wider ecosystem; it does not absorb its packages.

| Package | Responsibility |
|---|---|
| `wotex` | Thing Description, Thing Model, DataSchema and Form values and validation |
| `wotex_runtime` | Portable ConsumedThing and ExposedThing interaction planning |
| `wotex_ble` | Generic BLE/GATT values and WoT mapping |
| `wotex_directory` | Thing Description Directory semantics |
| Protocol bindings | Mapping WoT Forms to HTTP, MQTT and other protocols |
| `wotex_continuum` | Inert exchange values; hosts supply transport |
| `wotex_nx` | Optional conversion of typed observations to numerical inputs and inert outputs |
| `wotex_conformance` | External artifact evaluation, not production or hardware qualification |
| `wotex_lab` | Optional experiments, never a product dependency |
| Refpath | Shared agent machinery for the required product profile; optional installation for inert-core consumers |

Core WoTEx packages must never depend on `wotex_tracker`.

## Repository map

| Path | Contents |
|---|---|
| `lib/` | Pure tracker domain, evidence, profiles, decoders and rules |
| `packages/tracker_service/` | Durable service, API, authorization, ingress and delivery |
| `packages/tracker_ui/` | Shared LiveView product application |
| `hosts/app/` | Standalone service and browser host |
| `hosts/nerves/` | Pi 5 headless, kiosk and QEMU profiles |
| `hosts/mobile/` | iOS/Mob host, native bridges and development simulator |
| `native/protocol_consumer/` | Independent Zig API consumer |
| `docs/specs/` | Normative product contracts and delivery catalogue |
| `docs/evidence/` | Executed evidence, kept separate from specification claims |
| `verification/` | Bounded machine-readable receipts |

The dated [ecosystem research](docs/provenance/ecosystem-research.md) and
[readiness review](docs/provenance/spec-readiness-review.md) preserve the design
history without making the README carry it.

## License

Apache-2.0. See `LICENSE`.
