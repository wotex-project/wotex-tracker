# Tracker UI and journey redesign with WoTEx Lab

Status: workspace and journey refactor implemented; follow-ups reconciled 2026-10-25.
Design contract version: 0.5.0. Dated baseline verification remains below;
the latest gate run and artifact identities are in the implementation evidence.

Route recording and timed replay were completed in the subsequent implementation slice. The
[route specification](../specs/WTR.17-route-recording-history-and-replay.md) and
[delivery plan](route-recording-history-and-replay.md) govern that work. Its
local acceptance now includes automatic per-record recording, guided history,
smooth visual playback with exact report selection and editable Figma history states. Physical host
and tracker qualification remain separate.

Redesign the entire Tracker UI and its user journeys around WoTEx Lab's visual
and interaction system. Replace the current navigation, page hierarchy, layouts,
forms and task sequences. Start with the user's tracking task and design the
best flow in the Lab workspace language. The current screens are a feature
inventory, not the design brief or a structure to retain.

Tracker stays in its current repository. Copy the WoTEx Lab frontend foundations
directly into the existing `packages/tracker_ui/` project. Use Phoenix LiveView
with Svelte 5 islands, Vite and `phoenix_assets`, the same WoTEx visual tokens,
and the same menu and panel language. Tracker's primary workspace has a geographic
map behind those controls, where Lab has its graph-paper canvas.

Organize Tracker as its own application in the WoTEx Figma project, reusing the
existing WoTEx foundations and components. Tracker owns its pages, journeys and
geographic components. There is no repository migration, shared UI package
extraction, dependency on `wotex_lab`, or separate Svelte application.

## Delivered architecture and journeys

The implementation centers on **one selected tracker**, with no SvelteFlow.
`WorkspaceLive` owns all protected task routes through a closed registry and
keeps one `TrackerMap` Svelte island mounted during live patches. Existing
service callbacks retain their authority, generation checks and operation
receipts. The map receives bounded public projections, never credentials or raw
evidence. Attributed world cartography streams and caches automatically through
the host proxy, alongside the operator-controlled offline map-pack fallback.

| Journey | Delivered interaction |
| --- | --- |
| Find it | One-device home, select a reported marker, inspect exact position/source and readings; no guessed location |
| Review movement | Choose a UTC window, inspect qualified segments on the background map, scrub actual reports and inspect exact tables/gaps |
| Protect a place | Place a centre on the map, adjust radius, populate a draft rule, review the admitted conditions and explicitly confirm a service commit |
| Investigate an alert | Read recorded trigger conditions, open movement/latest-report context, then use the recoverable acknowledgement workflow |
| Connect and set up | Import or select received evidence, inspect provenance, confirm ownership, materialize the Thing and use the existing target-specific hardware plan |

Compact layouts present a bottom sheet. Detailed query policies, raw snapshot
identifiers, history exports and coordinate plots use disclosures. The home
prioritizes four task choices rather than fleet cards. Older multi-enrollment
stores require an explicit subject selection; they do not become a fleet canvas.
Offline cache labels, authority denial, unknown outcomes and exact values remain
visible. System, Light, Dark and Contrast use the copied Lab tokens.

The source copy lives directly in `packages/tracker_ui/assets`. Svelte handles
the interactive subtree, Vite creates its static bundle, and `phoenix_assets`
resolves that bundle's manifest. These are complementary responsibilities.
No shared frontend package or production Node process was introduced.

The [Tracker application file](https://www.figma.com/design/oNkOpwmsUvZUyGUrlhZdVD?node-id=1-231)
has twelve editable screens on `10 Guided journeys`: connection, home, report inspection, movement,
boundary draft, protection review, applied state, alert investigation, offline
recovery, first-evidence review, device setup and interrupted-save recovery. It uses native Compact button,
board-control and icon-button instances, existing variables and floating effects.
Tracker owns reusable marker, rail and geographic components.
The file lives in the WoTEx group alongside Lab and Brand. Its application pages
include `10 Guided journeys`, `20 History and replay` and `90 Tracker components`.
The history page's last verified inventory contains 17 editable states, including
automatic map storage, retention and deletion review, with 135 valid links and
zero invalid destinations. On Guided journeys, the 84 recorded prototype actions
connect valid destination frames. The original eleven shared component keys and fifteen
variable keys match the WoTEx originals. Two Tracker map collections supply
primitive colors and semantic Light/Dark cartographic roles; controls retain
the original shared WoTEx references.
Prototype actions connect tasks, map selection and forward/recovery steps.
Figma geography uses editable vectors and text derived from the same attributed
Södermalm pack as the application. The temporary Tracker staging page was removed from Lab after verifying the
transfer; the original Lab pages and foundations remain intact.

Native cross-file transfer preserved the actual remote component and variable
references. The journey page has 225 component instances and zero image nodes.
Tracker owns only its marker, rail and geography masters. Code
Connect publication is not claimed; native component reuse is verified by
matching source keys, bindings, destination links and a rendered screenshot.

The map correction replaces the rejected abstract linework with attributed
Södermalm streets, buildings, parks, waterfronts and names. The application and
Figma use the same regional dataset. Mercator fitting preserves one projected
scale; metre-based previews are geodesic circles. Label collision culling adapts
the app to compact screens. Validation counts and current artifact identities
are maintained in the latest implementation evidence and repository README.
The [cartography contract](../contracts/map-pack-v2.md) records the limits and
licensing. The implemented world layer and opportunistic offline coverage are
specified by the [map-cache contract](../contracts/map-cache.md).

Protection now shares one server-held boundary across map placement, typed edits,
review and save recovery. The map's drag handle resizes a circle in metres; exact
coordinates and polygon input remain available in the panel. Advanced evaluation
settings and existing-rule history use disclosures. Invalid geometry removes a
stale outline. Review locks map edits until Change conditions is chosen. Verified
definitions retain a solid saved outline; unknown replies retain a distinct
unknown outline until the receipt is checked. Reconnection recovers the verified
definition through the operation URL. Figma includes the same recovery path and
uses the original remote Secondary button variant for alternative actions.
Compact editing and review retain their main actions in a sticky footer. Moving
between task steps restores the panel heading and scroll position; changing a
field within the current step preserves input focus.

The sections below preserve the original audit and implementation rationale.
References to the handwritten/no-Svelte implementation describe the baseline.
The delivered journey table above incorporates the later single-device direction.

## Why the current implementation exists

The [headless architecture decision](../decisions/0001-headless-core.md) gives
Tracker an authoritative domain/service boundary and replaceable applications.
The shared LiveView application lets browser, Pi kiosk and the iPhone's local
WebView use the same workflows, authorization and recoverable operations. The
phone's local presentation endpoint also supports its admitted offline cache
without depending on a remote LiveView connection. These are substantial reasons
to retain LiveView.

The current [application contract](../specs/WTR.15-product-and-mobile-applications.md)
explicitly excludes a separate SPA or Svelte composition. Its implementation
uses HEEx, a handwritten script and directly served styles. This is an explicit
implementation choice; the repository does not establish a measured requirement
that rules out compiled Svelte islands or Vite assets on its hosts.

Lab demonstrates the relevant alternative: LiveView still owns routes, sessions,
validation and commands; Svelte owns bounded interactive DOM subtrees. Asset
tooling supplies compiled browser files. This preserves Tracker's service and
native-shell boundaries while allowing the requested frontend reuse. Node is a
frontend build tool, not a production process in the appliance or mobile app.

The existing separate appearance is not required by the headless architecture.
Tracker's green palette, large rounded cards and horizontal application menu
come from its own stylesheet and root layout. Lab uses a compact grayscale
system, floating board menu, tool rail and contextual panels. Copying just the
colours would leave the information architecture and interaction model different.

## Source findings and copy boundary

The inspected Tracker baseline is `7c011761a69b52f78963ebb6c4cb2f11a2c84b35`.
The inspected WoTEx base is `92ff18f205668be18aa09dbe2b5ceecc9a551812`;
the Workbench checkout also contains an active consolidation of the LiveView
Storybook catalogue into Workbench. Select one reviewed source snapshot before
copying. Do not revive the obsolete standalone Storybook host.

Source paths below are relative to the WoTEx repository. They identify copy
inputs, not dependencies of Tracker.

| Source | What Tracker should copy or adapt |
| --- | --- |
| `packages/wotex-lab/lib/wotex/lab/design_system.ex` | Semantic tokens, theme resolution and scoped token CSS, in a Tracker-owned module |
| `packages/wotex-lab/hosts/workbench/assets/design-system/` | Browser token projections, component styles and icon definitions |
| `packages/wotex-lab/hosts/workbench/assets/primitives/` | Controls, native attribute forwarding and keyboard behavior |
| `packages/wotex-lab/hosts/workbench/assets/components/` | Reusable menus, tool rail, inspectors, dialogs, fields, tables, tabs and charts with their stories |
| `packages/wotex-lab/hosts/workbench/lib/wotex_lab_workbench_web/components/shell.ex` | Floating board menu, appearance controls and shell structure, with Tracker destinations and identity |
| `packages/wotex-lab/hosts/workbench/assets/islands/` and `assets/live-view-hook.ts` | Mount/unmount lifecycle, bounded transport and reconnect handling, with Tracker registrations |
| `packages/wotex-lab/hosts/workbench/vite.config.ts`, frontend checks and Phoenix Assets integration | One production asset build, manifest loading, source conventions and relevant frontend checks |

Copy the owning dependencies of each selected component, including exact logo
and icon artwork, theme treatments and applicable notices. Avoid importing Lab
experiments, room allocation, connection semantics, providers, investigation
workers or documentation-build orchestration into Tracker.

The Lab canvas is implemented with `@xyflow/svelte` and graph-specific nodes,
edges and commands. It is not a geographic map engine. Reuse its surrounding
controls and panel behavior; do not represent latitude/longitude as freely
draggable graph coordinates or retain graph-edit commands in Tracker.

Keep the copied CSS classes and token names initially where that preserves
parity. Replace Lab-specific Elixir imports and runtime identities with Tracker
owners. Record the source revision and intentional adaptations in the change
description. Subsequent upstream improvements are deliberate copied diffs;
there is no runtime sibling lookup, automatic synchronization system or new UI
package. Shared token values stay identical across the applications unless a
reviewed WoTEx foundation change updates them.

## Application architecture

Keep the existing repository layout and package/application identities. New
frontend source belongs in `packages/tracker_ui/assets/`; Vite emits compiled
assets and its manifest beneath that package's `priv/static/`. The existing
standalone, Nerves and mobile hosts consume the same built asset cohort.

Configure each host's Phoenix Assets integration against the UI artifact's
manifest and static root. Do not copy Lab's host application name, endpoint or
source-relative manifest paths. Check that the UI archive and each release
include the manifest, imported CSS, lazy chunks and referenced artwork, including
files beneath Vite's hidden manifest directory. Build once for the selected
frontend cohort rather than maintaining three host-specific frontend builds.

| Owner | Responsibility after the refactor |
| --- | --- |
| Tracker domain and service | Observation evidence, profiles, identity, durable state, rules, analytics, authorization and operation receipts |
| Tracker LiveView application | Routes, authorized public projections, forms, validation, confirmations, command admission and recovery |
| Tracker Svelte islands | Geographic interaction, chart/grid interaction and local presentation state inside their mount roots |
| Tracker host endpoints | Explicit supervision, sessions, CSP and local production asset delivery through Phoenix Assets integration |
| Existing native mobile plugins | Keychain, BLE, notification, lifecycle and sharing boundaries |

Copy the island mechanism rather than adding an unrelated bridge. Give Tracker
its own closed presentation schemas and allowlisted map/chart/grid registrations;
Lab's room and canvas capabilities do not become Tracker capabilities. Preserve
generation/revision checks, digest validation, finite payload/event limits,
stale-base resynchronization, explicit teardown and semantic HEEx fallbacks.
Application-specific registry and story digests differ even when token values
are identical.

Svelte owns only descendants of an ignored mount root. LiveView owns its outer
boundary, fallback and application state. Client events remain untrusted and
are revalidated against the current session, selected subject, generation and
authority. A reconnect never resubmits a mutation or physical Action.

Preserve `MobHook`, the original native message bridge and the exact target BLE
protocol. Mounting a Svelte island must not replace the native bridge, broaden
its commands or put credentials into props. Keep the existing local-loopback
mobile architecture and account-bound cache.

Use the selected Lab-compatible dependency cohort and lock it. Introduce
`phoenix_assets` only at the presentation boundary. Headless library/service
consumers acquire no frontend or Node requirement. Production assets, chunks,
fonts and icons must be packaged locally; development servers and watchers are
excluded from releases.

## Workspace and navigation

The primary screen becomes a full-viewport map with the WoTEx folded-W board
control and compact tool rail floating above it. The same design system supplies
menu placement, dimensions, type, focus, hover, selected and disabled states,
appearance selection, panel edges and shadows. Remove the current green
application chrome once the replacement covers its workflows.

Use Lab's menu hierarchy and interaction rules. Common board entries include
Search, Layouts, View and Documentation, with appearance/account controls in the
same family of menu surfaces. Tracker-specific destinations and tools resolve
to tracking work rather than Lab experiments. Search finds authorized Tracker
subjects; it does not start a Lab room or provider request.

The rail offers the same selection/pan language, adding Tracker operations such
as enrollment, asset list, route/trip review, protection/alerts and analytics.
Only show a control when its behavior exists and its authority state is clear.
Fit changes the camera to admitted visible claims; it does not ask the phone
for its own location. Keep viewport controls and layers within the established
menu/rail structure instead of growing another persistent toolbar.

Selecting an asset opens its contextual inspector over the map. Setup, query
composition and consequential operations use the copied panel/dialog families.
Expanded layouts keep relevant evidence alongside the task; compact layouts
reflow it into a sheet while retaining focus, confirmation scope, errors and
recovery. Use the existing below-600, 600–839 and 840-and-above container profiles.
Touch hit areas may expand within the same component system.

### Redesign journeys around tracking tasks

The router currently contains 28 LiveView routes. Use these to audit product
capabilities and authority/recovery obligations, not to prescribe 28 replacement
screens. Combine, split, reorder and remove presentation steps as the new
journeys require. Define routes from the redesigned information architecture;
retain or redirect old links where compatibility is needed. Product behavior
such as enrollment, evidence access, privacy and recovery must remain covered.

| User task | Redesigned journey |
| --- | --- |
| Find an asset and understand its last report | Enter the map, search or select a marker/list item, then inspect location, age, uncertainty and relevant readings in context |
| Add and configure a tracker | Start from Add, choose the target, follow relevant provisioning and evidence-review steps, confirm enrollment and return to the selected asset on the map |
| Understand where an asset went | Select the asset and time window, review trips and replay separate route segments, inspect gaps/distance and export the authorized result |
| Protect an asset and respond to an alert | Open the asset's protection task, configure applicable rules and arming, then investigate an alert in its asset/time context before acknowledging it |
| Answer a question about tracking history | Start a bounded query from the selected subject, inspect chart and exact values, compare where useful, then save or revisit the result |
| Review evidence or perform an interaction | Disclose the selected subject's authorized evidence or enter an explicit Action review with its current authority, confirmation and recoverable outcome |
| Manage access, privacy and operational problems | Enter contextual account/administration tasks with clear consequences, current authority, retained drafts and explicit recovery |
| Enter the application or read public safety guidance | Use flat WoTEx editorial/form surfaces; public routes never initialize an authorized map or disclose retained positions |

Design each journey from entry to completion, including cancellation, return,
empty/error states and recovery. A panel is a presentation tool rather than a
requirement to wrap every old page. Replace awkward forms and unnecessary
handoffs while preserving the service's validation, explicit confirmations and
distinctions between unknown, committed and physically confirmed outcomes.

The current separate LiveView modules remount on navigation. A persistent map
requires more than putting it in the root layout. Introduce one workspace
LiveView for the routes that open map-context panels, using live actions and
LiveComponents/render modules for those panels. Preserve the existing authorized
service operations and receipt handling as their code moves. A stable map island
ID survives patch navigation between these actions. Direct visits initialize
the same state; Back/Forward restore the relevant selection and panel.

Keep camera, selected marker, filter, time window and panel focus as presentation
state. Closing a panel preserves the camera. Account/scope changes clear the
previous workspace. Do not introduce browser persistence of location history
or expand the offline cache as a side effect of this refactor.

## Geographic background

Start with the existing authorized position/route projections, antimeridian
handling and [operator-controlled map pack](../contracts/map-pack-v1.md).
Implement a Tracker map island that draws that admitted geographic content
across the workspace and performs pointer/touch pan, zoom, hit testing and
selection locally. Reuse the current bounded geographic calculations where
appropriate and adapt presentation geometry to the actual workspace dimensions.
Keep the server-rendered map and exact tables as fallbacks.

This is a real geographic background using supplied roads, water and boundaries,
not graph paper or an illustrative map image. The current pack is intentionally
small: at most 128 lines and 4,096 points. It cannot provide unrestricted world
cartography. Missing coverage remains explicit. The first deliverable proves
the requested experience over a supplied region without adding a public map
service or changing the existing no-network-map contract.

If continuous global cartography is required, add an explicit subsequent map
content contract for operator-controlled vector/raster tiles, storage budgets,
licensing, offline availability and supported rendering targets. Do not silently
introduce a hosted tile dependency while changing the frontend. The UI boundary
should permit a later renderer change without changing Tracker evidence.

Retain these semantics throughout:

- Multiple reported positions remain separate qualified claims, with source,
  uncertainty and report/fix time; marker selection does not establish truth.
- Missing positions create no marker. The pack's geographic extent may frame
  an empty workspace without suggesting a tracker is there.
- Route gaps and page boundaries remain separate; neither background lines nor
  screen animations join missing evidence or perform road matching.
- Geofence overlays visualize admitted policy geometry; editing requires the
  same server validation and confirmation as the existing rule form.
- Attribution, coverage, cached age/completeness, units and exact coordinate
  alternatives remain accessible. Offline map content grants no authority.

## Figma organization and shared foundations

Use the WoTEx Figma project for the existing
[Brand Identity](https://www.figma.com/design/R5PCVQOfoJV6rrsJ6ZTSv0),
[Lab Workbench](https://www.figma.com/design/SudxgeebiNEu33PPIHO229) and a
Tracker application design file. This is design organization only; Tracker's
code stays here.

The inspected Lab file has a current
[Compact system](https://www.figma.com/design/SudxgeebiNEu33PPIHO229?node-id=96-52)
with 25 component sets, Light/Dark/Contrast semantic modes and native text styles.
Its [board-menu composition](https://www.figma.com/design/SudxgeebiNEu33PPIHO229?node-id=111-3514)
is the visual reference for the shared workspace language. Reuse its foundations
and applicable component instances; Lab experiment bodies remain Lab-specific.

There is an important token trap. Older `WoTEx semantic colour` and `WoTEx
geometry` collections coexist with the current `Compact` collections. The older
light canvas resolves to `#f4f2ee` and its control radius to 10 pixels; the current
compact system uses `#f4f5f7` and 4 pixels. Both may expose similar CSS code names.
Collection identity and resolved values must be checked, not just variable names.
The compact palette matches the main current code roles, but additional compact
roles, geometry and typography still need an explicit source mapping.

The Button Code Connect lookup returned no mapping. Cross-file subscription and
importability of the WoTEx components/variables also need verification; the
presence of local masters is not proof of a usable published library.

Set up the Tracker file in this order:

1. Establish the existing compact foundations as the design source for Tracker.
   Verify cross-file component and variable imports before building screens.
   Keep original component keys and Lab instances intact. If publication is
   unavailable, create clearly named Tracker pages in the existing design file
   as a temporary way to retain real instances; do not make detached foundation
   copies and call them shared.
2. Reuse the compact variable collections and existing text/effect styles.
   Record their mapping to the copied code tokens and component APIs. Treat
   System as an application preference resolving to Light/Dark, rather than
   inventing a conflicting Figma palette. Preserve older/archive collections.
3. Add Tracker-owned components for asset markers, uncertainty, route gaps,
   geofence overlays, coverage/attribution and geographic controls. Compose the
   existing Status, menu, inspector, dialog, field and chart families around
   them. Add semantic map roles only where an existing role cannot express the
   state; do not create a second brand palette.
4. Organize pages by journeys: Start and foundations; Find and inspect; Enroll
   and provision; Routes and trips; Protection and alerts; Analytics; Account
   and recovery; Responsive and native states. Include empty, stale, offline,
   denied, invalid, interrupted and unknown-outcome alternatives.
5. Connect the primary journeys in native prototypes. Provide expanded, medium
   and compact representatives, all three visual themes, keyboard/focus states
   and touch layouts. Reuse the actual logo/icon masters and editable geographic
   layers. Illustrative geography is labeled as design data.
6. Map reusable design components to the real copied Svelte/HEEx sources and
   stories. Add Code Connect templates for supported mappings once those code
   APIs exist. Do not map a Tracker instance back to a Lab-private source file.
   Record supported variants and gaps instead of claiming automatic parity.

Do not rename, reorganize or overwrite existing Lab journey pages as part of the
Tracker setup. The foundation copy in code and shared instances in Figma are
different reuse mechanisms, and both need visual comparison against their
selected baseline.

## Delivery sequence and acceptance

| Step | Deliverable | Required proof before continuing |
| --- | --- | --- |
| 1 Define the new product journeys | Freeze Lab copy inputs; audit capabilities behind all 28 routes; define task outcomes and new information architecture; resolve token mappings and affected contracts | A task-to-capability matrix and explicit replacement journeys without inherited page-structure constraints |
| 2 Design Tracker in Figma | Shared compact foundations, the map workspace and redesigned end-to-end journeys with adverse states | Imported instances/variables remain connected; prototypes establish navigation and task completion; representative theme/size screenshots pass review |
| 3 Copy frontend foundations | Tracker-owned tokens, controls, shell, islands, Vite and Phoenix Assets configuration in the existing UI package | Production assets load locally; token values match; copied component stories and relevant keyboard/lifecycle tests pass; headless consumers stay independent |
| 4 Build the first complete path | Map background, shared menus/rail, asset selection, inspector, deep link and Back/Forward | One admitted fixture works through those steps; the camera persists across panel changes; missing-position and missing-map states are explicit |
| 5 Implement the remaining redesigned journeys | Routes/trips, protection, analytics, provisioning, evidence and administration tasks following the new flows | Each task reaches its intended outcome; the capability matrix covers all required behavior, including authority, validation, export and operation recovery |
| 6 Verify all hosts | The same compiled frontend in browser, Nerves kiosk/QEMU and the mobile local WebView | Native hooks, offline/cache states, reconnect/revocation, accessible fallbacks and asset packaging pass the owning local suites |
| 7 Remove the superseded frontend | Retire the green stylesheet, old topbar and duplicate asset loading after coverage is complete | No production route loads the old chrome; no Lab runtime dependency or development asset server is shipped; refreshed evidence names the actual new artifacts |

Update the explicit exclusion of Svelte in WTR.15 and the affected host,
packaging, security and verification contracts when implementation starts.
Preserve the headless ADR and service API. Reopen the affected UI/host local
acceptance claims until their new artifacts pass; old simulator/QEMU receipts
cannot establish acceptance of the refactored frontend. Physical qualification
and distribution remain separate.

Browser acceptance uses deterministic Tracker fixtures through real service
boundaries. Cover shared-menu keyboard behavior, focus restoration, map/list
selection, persistent viewport, route gaps, denied/revoked access, offline/cache
labels, island failure/reconnect and recovery of an unknown mutation outcome.
Run the copied frontend source/type/build checks and Elixir-owned browser
journeys; keep production asset size and rendering budgets explicit for Pi and
the iPhone WebView. Do not claim native-device performance from a desktop run.

After the journey and Figma design pass, the first implementation change should
establish the asset build and copied shell/tokens with a complete redesigned
map-and-inspector journey. This makes the common visual language and geographic
workspace reviewable before implementing the remaining redesigned tasks.

## Supporting references

- [Tracker UI and current shared workflows](../../packages/tracker_ui/README.md).
- [Current root layout](../../packages/tracker_ui/lib/wotex/tracker/ui/layout.ex),
  [router](../../packages/tracker_ui/lib/wotex/tracker/ui/router.ex),
  [location projection](../../packages/tracker_ui/lib/wotex/tracker/ui/location_map.ex)
  and [current stylesheet](../../packages/tracker_ui/assets/workspace/workspace.css).
- [Mobile local runtime and native boundaries](../../hosts/mobile/README.md).
- WoTEx source owners: `docs/packages/wotex-lab/specs/WLB.11-workbench-and-design-system.md`,
  `docs/packages/wotex-lab/frontend-standard.md` and
  `docs/packages/wotex-lab/plans/canvas-workbench.md`.
- [Svelte imperative component lifecycle](https://svelte.dev/docs/svelte/imperative-component-api):
  the framework supports explicit component mounting and unmounting within an
  existing application's owned DOM roots.

## Verification — 2026-10-24

- Frontend: `pnpm run check`; zero Svelte errors/warnings, five bounded-protocol/geography tests, successful production asset build.
- UI: `WOTEX_PATH_DEPS=1 MIX_ENV=test mix check --no-retry`; 216 tests, 95.1% line coverage, formatter/compiler/Credo/Dialyzer/docs/audits/archive/licenses/language checks passed.
- Service: full gate passed with 398 checks (396 tests, two properties), 95.2% line coverage. Bandit 1.13.1 and Thousand Island 1.6.0 replace the obsolete pins; old advisory exceptions were removed.
- Presentation hosts: 48 browser-host tests, 56 Nerves kiosk host tests and 94 mobile tests passed. Mobile used Elixir 1.20.4 / OTP 29.1.2.
- Browser: desktop and 390×844 compact map/sheet reviewed; map pan then marker selection, persistent navigation, map boundary placement, radius edit, review, retained conditions and explicit save exercised on a disposable local tracker.
- Figma: separate Tracker file in WoTEx folder 676734219; eleven editable frames, 76 valid prototype links, source component/variable keys retained, original Lab staging page removed.

Physical tracker/Pi/iPhone qualification, provider acceptance, public releases and
Code Connect publication were not part of these local checks. Existing external
qualification requirements remain unchanged.
