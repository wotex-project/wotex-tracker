# Standalone Tracker host

This optional application owns startup of the service and, when explicitly built
and configured, its browser interface. The root library and service package keep
their explicit, inert installation contract.

Startup requires `WOTEX_TRACKER_CONFIG` to name an absolute regular 0600 JSON
file in a 0700 directory. Paths must not traverse symlinks. There is no default
configuration or token. The closed `wtr.host.v1` document contains:

- `instance_id`: nonempty instance identifier;
- `secret_key`: canonical Base64 of a fresh random 32-byte instance key;
- `data_directory`: existing private absolute directory for SQLite;
- `listen`: numeric `ip` and integer `port`;
- `exposure`: `loopback`, `proxy` or `tls`;
- `public_origin`: explicit origin, or `listener` in loopback mode;
- `credentials`: 1–32 entries with `id`, `principal`, lowercase hexadecimal
  `token_sha256`, scope-to-grants map `grants`, and Unix-millisecond `expires_at`;
- optional `contract`: `ruuvi.rawv2` (the default) or the packaged
  `teltonika.tat140.codec8e` or `teltonika.atc700.codec8e` contract;
- optional `tls`: exact `certfile` and `keyfile` absolute paths in TLS mode;
- optional `storage_limits`: lower ceilings for `max_rows` (≤100000),
  `max_pages` (≤262144), `busy_timeout` (≤1000 ms) and `timeout` (≤5000 ms).
- optional `privacy_policy.domain_inactivity_retention_ms`: automatically delete
  the complete managed domain scope after 60000–31536000000 ms without a domain
  mutation; authorization enforces the boundary and the store also checks every
  minute. The policy is disabled when omitted.

HTTP server exposure and grant semantics are those of `wotex_tracker_service`.
The instance key is secret; credential entries contain token hashes. The host
reads at most 64 KiB, rejects duplicate/unknown fields and fails startup with a
fixed error that contains no secret or path. The OS account is trusted.

Development uses `WOTEX_PATH_DEPS=1 MIX_ENV=test mise exec -- mix check --no-retry`.
Tests explicitly start dependencies and test host startup; the test runner does
not boot an unconfigured service. Production rejects the path-dependency switch.

For hardware-free live tracking, the
container simulator (`scripts/simulator/README.md` in the repository) provides an independent
TCP tracker peer and disposable browser/service setup. Build UI assets, then run
`WOTEX_PATH_DEPS=1 WOTEX_TRACKER_UI=1 MIX_ENV=dev mix run --no-start scripts/tracker_simulator.exs`.
Open the printed URL and use the printed scope/token. The stream is finite;
the application stays open for history and replay until stopped.

## Optional cellular listener

Selecting `teltonika.tat140.codec8e` or `teltonika.atc700.codec8e` in the main
host document makes the HTTP API, enrollment and materialisation use the
corresponding packaged cellular profile and Thing Model. It does not open a
device port by itself. Set
`WOTEX_TRACKER_CELLULAR_CONFIG` to a second absolute, regular 0600 JSON file in a
0700 directory to start the listener under the same host supervisor:

```json
{
  "schema": "wtr.cellular-host.v1",
  "transport": "clear_tcp",
  "listen": {"ip": "0.0.0.0", "port": 5027},
  "identity_key": "<canonical Base64 of 32 random bytes>",
  "devices": [
    {
      "identity_digest": "<lowercase keyed IMEI digest>",
      "token": "<configured 256-bit service bearer>",
      "scope": "workshop",
      "id": "asset-one",
      "profile": "teltonika.tat140.codec8e"
    }
  ]
}
```

The file admits one to 32 devices. Identity digests and labels must be unique;
the bearer must already match a main-config credential with `ingest` authority
for the exact scope. Compute the digest offline through
`Wotex.Tracker.Protocols.Teltonika.TCPSession.identity_digest/2`; do not retain
the raw IMEI in either document. The listener uses the service package's bounded
defaults: one acceptor, at most 32 connections, bounded socket buffers and finite
login/frame/send/shutdown deadlines.

The tracker protocol is explicitly `clear_tcp`: IMEI and CRC are routing and
integrity fields, not authentication or encryption. Binding an external address
therefore requires operator firewall, private-network and carrier controls. A
malformed or unauthorized cellular document fails the whole host startup; an
absent environment variable leaves the listener inert. Device admission resolves
the current supervised HTTP service on every packet, so a service restart cannot
leave the listener writing through a stale store handle.
The authenticated `capabilities` resource reports cellular as `configured` only
for this composed listener host; otherwise it reports `unconfigured`. That value
describes admitted supervision, not socket liveness, carrier reachability,
authentication, encryption or hardware qualification.

## Optional production passive BLE ingress

Set `WOTEX_TRACKER_PASSIVE_CONFIG` to a separate private 0600 JSON file in a
0700 directory. The host application must also be composed with a fixed
`:wotex_tracker_host, :passive_adapter` value implementing the service's bounded
passive-scan adapter contract. The document cannot select executable code:

```json
{
  "schema": "wtr.passive-ble-host.v1",
  "adapter": "bluez-hci0",
  "token": "<configured 256-bit service bearer>",
  "scope": "workshop",
  "interval_ms": 100,
  "timeout_ms": 5000
}
```

The bearer must already have `ingest` authority in the selected scope. The
scanner admits at most one capture at a time, applies finite adapter deadlines
and reconciles duplicate captures through deterministic operation identities.
A missing host adapter or malformed/unsafe enabled document fails startup; an
absent document starts no scanner. Production and development-simulator
documents are mutually exclusive. Authenticated capabilities report
`ble_scan: configured` only for the supervised composition. This status does
not claim controller availability, radio reception, a specific OS backend or
physical qualification.

## Dev-only passive BLE simulator

In `dev` and `test` builds only, set
`WOTEX_TRACKER_PASSIVE_SIMULATOR_CONFIG` to a separate private 0600 JSON file in
a 0700 directory. The main host credential must already grant `ingest` in the
selected scope. The closed document names the simulator explicitly and carries
one to 1,024 finite captures:

```json
{
  "schema": "wtr.passive-ble-simulator.v1",
  "adapter": "development-passive-simulator",
  "token": "<configured 256-bit service bearer>",
  "scope": "workshop",
  "interval_ms": 100,
  "timeout_ms": 5000,
  "advertisements": [
    {
      "id": "simulated-ruuvi-one",
      "observed_at": 1700000000000,
      "receiver": "development-macos",
      "address": "private-address-one",
      "address_type": "random_private_resolvable",
      "manufacturer_id": 1177,
      "payload_hex": "0512FC5394C37C0004FFFC040CAC364200CDCBB8334C884F",
      "rssi": -42,
      "provenance": {
        "evidence_class": "simulator",
        "scenario": "ruuvi-raw-v2"
      }
    }
  ]
}
```

Start the ordinary source host with both configuration variables. The scanner
pulls and admits each capture once, then remains stopped under the host
supervisor. Its adapter and configuration module are absent from production
builds, so setting this variable in production fails startup instead of silently
substituting simulated data. The scenario exercises private-address changes,
profile resolution, decoding and durable public state through the real service;
it is labelled simulator evidence and reports the supervised
`ble_scan: configured` composition without claiming live radio scanning.

## Optional APNs delivery

Set `WOTEX_TRACKER_APNS_CONFIG` to a separate absolute, regular 0600 JSON file
in a 0700 directory to supervise the notification dispatcher with the concrete
APNs provider adapter:

```json
{
  "schema": "wtr.apns-host.v1",
  "team_id": "TEAMID1234",
  "key_id": "KEYID12345",
  "private_key": "-----BEGIN PRIVATE KEY-----\n<unencrypted P-256 .p8 contents>\n-----END PRIVATE KEY-----\n",
  "topics": ["org.wotex.tracker"],
  "scopes": ["workshop"],
  "title": "WotEx alert",
  "body": "Open WotEx to review this alert.",
  "provider_timeout_ms": 5000,
  "interval_ms": 10000,
  "retry_after_ms": 60000,
  "max_batch": 8,
  "dispatch_timeout_ms": 6000
}
```

The document is closed: topic and scope lists are sorted and unique, scopes use
service identifiers, the provider and worker deadlines are finite, and the
worker deadline cannot be shorter than the provider deadline. The key and alert
copy are excluded from configuration inspection. Startup validates the complete
service and dispatcher composition before supervising it; authorization is still
rechecked against current credentials for every claimed endpoint.

An absent variable starts no dispatcher. An unsafe file, malformed key, open
field set or invalid budget fails the whole host startup. The authenticated
`capabilities` resource reports `notification_delivery` as `configured` only
for this supervised composition; otherwise it reports `unconfigured`. That
status proves configuration and supervision, not provider acceptance, OS
delivery, notification presentation or a user tap. Those require provisioned
Apple credentials, a signed entitled application and physical-device evidence.

## Command-line workflow

`bin/trackerctl` is a POSIX launcher for the Elixir client. Source use loads the
compiled Mix code paths; releases run it on their bundled ERTS. It uses the
authenticated HTTP API. Tokens are read from a private 0600 file; they never
belong in command arguments, URLs or environment variables. The client ignores
proxy environment variables, verifies HTTPS certificates, follows no redirects
and retries no operation.

Create a new loopback configuration (the parent directory must already exist):

```sh
bin/trackerctl --scope workshop init --directory "$PWD/_build/local" \
  --instance-id workshop --bind 127.0.0.1 --port 4000
```

This creates a 0700 directory, a private configuration and a fresh operator token
with all scope grants and a one-day expiry. `--expires-in` permits 1–604800 seconds.
Initialization refuses existing files; it never rotates credentials or replaces
data implicitly. It prints file paths, never the token. Ordinary filesystem
failure removes only paths created by that attempt; an occupied path is left
unchanged.

For source development, start the configured host from this directory:

```sh
WOTEX_PATH_DEPS=1 MIX_ENV=test WOTEX_TRACKER_CONFIG="$PWD/_build/local/config.json" \
  mise exec -- mix run --no-halt
```

In a second terminal, use the same explicit origin, scope and token file:

```sh
bin/trackerctl --url http://127.0.0.1:4000 --scope workshop \
  --token-file "$PWD/_build/local/operator.token" capabilities
```

With those global options before the command, the available commands are:

| Command | Purpose |
| --- | --- |
| `ready`, `capabilities` | Writable storage and explicit capability status |
| `import observation.json --generation 0` | Admit an observation envelope |
| `list observations`, `inspect observations ID` | Public inspection |
| `enroll ID --title "Sensor" --confirm --generation 1` | Confirm the operator association |
| `associate THING OBSERVATION --confirm --generation N` | Confirm a later observation for the same Thing |
| `materialize THING --generation 2` | Persist the evidence-backed TD and initial state |
| `list things`, `read THING temperature` | Inspect TDs and read Properties |
| `observe THING temperature --seconds 30 --max-events 100` | Committed Property values; resume explicitly with `--cursor` |
| `action invoke THING refresh --input input.json --generation N` | Queue one authorized Action attempt with a bounded JSON input value |
| `action status UUID` | Poll the caller-owned durable Action outcome without dispatching it again |
| `history state THING --limit 25` | Immutable history; resume with `--cursor` |
| `list rules`, `inspect rules KIND:RULE`, `history rules KIND:RULE` | Read-only committed rule status without private evidence |
| `list policies`, `list alerts`, `inspect`/`history` of either | Rule definitions and recorded alerts |
| `list rules --thing THING`, `list policies --thing THING`, `list alerts --thing THING --limit 25` | One Thing's rule statuses, live definitions and newest-first alerts |
| `events --cursor CURSOR` | Bounded replay from a snapshot/event cursor |
| `events --cursor CURSOR --stream --seconds 30 --max-events 100` | Bounded SSE delivery |
| `raw observations ID --output export.json` | Original native JSON bytes to a new 0600 file |
| `operation UUID` | Resolve the retained outcome without repeating an operation |
| `credentials` | Administrator inventory of this scope's credentials, grants, expiry and revocation |
| `revoke CREDENTIAL_ID --generation N` | Permanently revoke this scope's credential ID |
| `unenroll THING --confirm --generation N` | Remove an enrolled asset and its rule definitions from current views; history and evidence remain |

Every mutation requires the expected generation. Supply `--operation UUID` to
choose its identity, or retain the generated UUID printed to stderr before the
attempt. Output is JSON, one event per line for SSE. Exit 0 means success; 1 is
an API/client failure; 2 is argument usage; 3 means an uncertain mutation outcome
and requires `operation UUID` lookup. A preflight failure is `not_committed`;
after a network attempt, a failure is conservatively `unknown`. Interruptions
also close the connection and do not authorize a retry.

`priv/examples/ruuvi-raw-v2.observation.json` is the documented RAWv2 fixture for
trying the import workflow. Its timestamp and provenance explicitly describe
fixture data; it is not a live scan or trusted physical-device association.

Finite requests have a five-second absolute deadline and a 4 MiB response limit.
Streams have a 1–300 second deadline, 1–1000 event ceiling and 32 KiB frame limit;
deadline expiry is explicit. Response headers are admitted at 32 fields/8 KiB.
Compressed responses and undeclared media/version envelopes are rejected. Raw
exports use their original response bytes; ordinary JSON output preserves native
wide integers and `1` versus `1.0` through the WoTEx JSON boundary.

`observe` emits one `wtr.property.v1` JSON object per sample: native `value`, stable
`event`, decimal `generation` and opaque `cursor`. Save the cursor to resume after
that sample. Replayed metadata stays stable even when encrypted cursors differ.
There is no automatic reconnect. Unavailable samples close the stream; after
recovery, start a fresh snapshot without a cursor. This is observation of committed
Thing state; imports require explicit association and materialisation first.
Passive scanning is `unconfigured` unless the host explicitly supervises the
production adapter or development peer described above. Action invocation is
available only when the host reports `runtime.invokeaction` as `configured` and the current Thing
declares that Action. The CLI reads one JSON value from a file capped at 16 KiB,
uses one idempotency key and never retries. A timeout or disconnected attempt
must be resolved with `action status UUID`; `accepted` is protocol acceptance,
not proof of a physical effect.

`trackerctl analytics QUERY.json [--output RESULT.json]` executes one exact
`wtr.query-spec.v1` through the authorized service. This is a read-only POST: it
does not send an idempotency key, invent an operation receipt or retry a failed
exchange. The input is capped at 1 MiB before JSON decoding, the service applies
the stricter query contract, and an output file is created privately and never
overwritten.

## Optional browser interface

Build this composition with `WOTEX_TRACKER_UI=1`. It adds the shared
`wotex_tracker_ui` package and compiles `ui/`; the ordinary host build excludes
both. The two compositions use separate lockfiles, dependency directories and
build directories. Each needs its own dependency resolution and complete check:

```sh
WOTEX_PATH_DEPS=1 WOTEX_TRACKER_UI=1 MIX_ENV=test mise exec -- mix deps.get
WOTEX_PATH_DEPS=1 WOTEX_TRACKER_UI=1 MIX_ENV=test mise exec -- mix check --no-retry
```

The browser listener needs a second private configuration file, selected at
runtime by `WOTEX_TRACKER_UI_CONFIG`. Its closed `wtr.browser.v1` document has
`listen`, `exposure`, `public_origin`, `secret_key_base`, optional `tls` and an
optional `model`.
The file has the same 0600/0700, regular-file, no-symlink and 64 KiB requirements
as the service configuration. Supply a fresh random secret of 64–128 bytes,
distinct from the service instance key. The origin is explicit; loopback mode
requires the listener's port and its numeric address or `localhost`. Proxy/TLS
mode requires an HTTPS public origin and sets Secure cookies. Direct TLS uses
the same certificate/key fields as the service. An artifact without UI support
rejects browser configuration at startup.

Omitting `model` disables prompted graphs. To enable the public OpenAI Responses
adapter, add one `model` object to that private browser file. It requires
`provider: "openai_responses"`, an HTTPS `endpoint` ending in `/v1/responses`,
an explicit `model` ID and `api_key`, and
`disclosure: "question_schema_utc"`. The adapter sends only the typed question,
permitted measurement names/units, closed choices and current UTC time; it never
sends readings, asset identity or a service bearer. Set finite budgets:
`timeout_ms` (1000–10000), `max_request_bytes` (1024–8192),
`max_response_bytes` (1024–32768), `max_output_tokens` (128–2048),
`max_concurrent` (1–4), `max_requests_per_minute` (1–60),
`max_cost_micro_usd` (1–100000), and the provider/model's current
`input_price_micro_usd_per_million` and
`output_price_micro_usd_per_million` (each 1–100000000). The byte and token
limits provide a conservative cost preflight; returned usage is checked again.
The host makes one request with no provider tools, retries or stored response.
Failure leaves the structured form and existing result usable. Keep the key in
the 0600 file and refresh the price inputs when provider pricing changes.

For local development without a public model account, dev/test UI builds admit
one exact simulator selection in the same private `model` object:

```json
{
  "provider": "development_responses",
  "endpoint": "https://responses-simulator.invalid/v1/responses",
  "model": "development-query-translator",
  "api_key": "development-responses-token",
  "disclosure": "question_schema_utc",
  "timeout_ms": 1000,
  "max_request_bytes": 8192,
  "max_response_bytes": 8192,
  "max_output_tokens": 512,
  "max_concurrent": 1,
  "max_requests_per_minute": 10,
  "max_cost_micro_usd": 100,
  "input_price_micro_usd_per_million": 1,
  "output_price_micro_usd_per_million": 1
}
```

The repository-owned peer parses the complete schema-only Responses request and
returns either deterministic closed query fields or a clarification through the
same response decoder. The hostname is never resolved and no network request is
made. Any other development provider, endpoint or token fails configuration;
the peer is absent from headless and production compilation. This proves local
request/response composition and malicious-boundary handling, not public-model
quality, availability, pricing or data-handling behavior.

The optional browser also offers **Operational history** from the asset list to
administrators. It selects a one-, five- or fifteen-minute UTC window and reads
at most 25 exact local telemetry samples per page, with event filtering and
previous/next navigation pinned to the collector's volatile epoch, absolute
bounds and sequence high-water mark. Each read checks current admin authority.
Refresh starts a new snapshot; collector restart or retention expiry requires a
fresh first page. The page plots one closed measurement as discrete marks spaced
by elapsed time without joining them. A graph contains at most 1,000 samples and
reports any omitted earlier samples; the pages remain the source for exact
values and times.
The browser host contributes closed render-duration samples and connection
duration/outcome samples only after its in-memory LiveSocket has opened once.
A reload is another initial connection, not a reconnect. The host discards
socket parameters, route data and credentials before collection.
The route needs no external metrics service and is absent from the headless host.

On Linux, both headless and browser-enabled artifacts also supervise a native
resource sampler. At startup and every 30 seconds it reads only the fixed
`/proc/meminfo`, `/proc/self/status` and `/proc/loadavg` files, accepting at most
65,536 bytes from each. Complete samples expose system available-memory bytes,
the BEAM OS-process RSS bytes and one-minute load multiplied by 1,000 under the
closed `service`/`linux_procfs` labels. Missing or malformed input emits no
partial sample and cannot affect service state.

Darwin artifacts produce the same measurement set from only the fixed
`/usr/bin/vm_stat`, `/bin/ps` and `/usr/sbin/sysctl` commands and report the
closed `service`/`darwin_system_tools` labels. Available memory is the sum of
free, inactive and speculative VM pages using the reported page size. Each
platform sample has a two-second deadline, every command output is capped at
65,536 bytes and any missing, blocked or malformed source drops the whole sample.
Unsupported operating systems start no native sampler.

After creating `_build/local` with the CLI above, create a loopback browser
configuration without printing its secret or replacing an existing file:

```sh
umask 077
WOTEX_PATH_DEPS=1 WOTEX_TRACKER_UI=1 MIX_ENV=test mise exec -- mix run --no-start -e '
document = %{
  "schema" => "wtr.browser.v1",
  "listen" => %{"ip" => "127.0.0.1", "port" => 4040},
  "exposure" => "loopback",
  "public_origin" => "http://127.0.0.1:4040",
  "secret_key_base" => Base.encode64(:crypto.strong_rand_bytes(64))
}
File.write!("_build/local/browser.json", Wotex.Tracker.Service.Codec.encode!(document), [:exclusive])
'
WOTEX_PATH_DEPS=1 WOTEX_TRACKER_UI=1 MIX_ENV=test \
  WOTEX_TRACKER_CONFIG="$PWD/_build/local/config.json" \
  WOTEX_TRACKER_UI_CONFIG="$PWD/_build/local/browser.json" \
  mise exec -- mix run --no-halt
```

The version-one document starts without geographic context. To configure an
operator-controlled offline layer, use schema `wtr.browser.v2` and add a
`map_pack` containing a closed `wtr.map-pack.v1` or `wtr.map-pack.v2` document
under the repository's map-pack contracts. The complete
private browser file remains subject to the existing 64 KiB limit. Invalid or
unknown map content fails startup. Admitting the offline pack makes no provider
request. The browser's separate world-cartography layer loads through closed
host proxy paths and automatically caches viewed resources under the configured
data directory; see the repository's `docs/contracts/map-cache.md` contract.

Open `http://127.0.0.1:4040`, sign in with scope `workshop` and the private
operator token, then choose Setup. Choose a preformed Observation JSON capture
up to 256 KiB to import it from the browser. The CLI and API accept the same
admission contract. The browser presents retained evidence, explicit ownership
confirmation, enrollment, later observation association and Thing provisioning.

For a disposable, already-seeded TAT140/EYE Sensor UI instance, run:

```sh
WOTEX_PATH_DEPS=1 WOTEX_TRACKER_UI=1 MIX_ENV=test mise exec -- \
  mix run --no-start scripts/ui_development.exs
```

The script starts only numeric loopback listeners, creates a private temporary
store, imports and materializes the documentation-backed TAT140/EYE fixture, and
prints the generated local origin, scope, token, Thing ID and provisioning URL.
It also admits bounded deterministic offline line work around the fixture so the
map-first overview and asset detail can be reviewed without a tile provider; its
attribution explicitly states that it is not navigation data.
Stopping the process removes its temporary store. It is a development and
screenshot fixture, not physical-device evidence.

Set `WOTEX_UI_DEVICE=atc700` on the same command to select the packaged ATC700
contract and seed the checksummed ATC700 development frame instead. That mode
keeps valid GNSS, movement, battery-voltage and battery-percentage state
available for the map, history and statistics screens and exposes the ATC700
SMS/TCT setup choice. The script prints `WOTEX_UI_DEVICE=atc700` with its other
connection details. Only `tat140` (the default) and `atc700` are admitted. The
[ATC700 guide](https://github.com/wotex-project/wotex-tracker/blob/main/docs/guides/teltonika-atc700-provisioning.md)
records the exact provisioning and hardware-qualification instructions.

After association, the asset page identifies prior measurements and offers an
explicit Thing update. Asset details show actual measurements,
quality, UTC observation time and bounded measurement history. No physical
scanner, positioning, protection, Action or battery-percentage behavior is
invented for the environmental fixture.
The asset page exports its visible history page or a complete retained state
history when it fits 1,000 rows and 1 MB. A complete export rechecks authority
on every page and produces no file if the traversal cannot finish.
An observation review page offers separate native capture and full evidence
downloads only to credentials with the `raw` grant. These private documents
are fetched under current authorization on each click.
The **Access** navigation shows the current principal, scope, expiry and grant
categories. Signing out ends the browser session but does not revoke the service
credential.

Credentials stay in a bounded volatile server store. Encrypted HttpOnly,
SameSite=Strict cookies and signed LiveView payloads carry only an opaque session
reference. Sessions expire within one hour; service authorization is checked on
every request and idle views recheck within five seconds. Logout invalidates
existing views. Restart requires sign-in. A disconnected view identifies its
display as potentially out of date; operation references stay in page URLs so
reconnecting can recover a retained receipt without repeating a mutation.

Source tests cover the shared workflow and actual host HTTP authentication,
static assets, cookie attributes and WebSocket-origin denial. Browser review
includes desktop and narrow viewport layouts. The composed host also checks
saved-dashboard listing and detail routes. The UI-enabled bundle passes its
local software lifecycle probe as described below. Remote-service presentation,
complete accessibility and full product workflows remain unqualified.

## Bundled release and local OCI qualification

The repository artifact harness builds normal immutable packages in a temporary
signed local registry, then assembles the host against ordinary production
requirements. It never enables production path dependencies. Public sibling
release availability is a separate, currently unpassed gate.

From the repository root, with Docker and the declared mise toolchains installed:

```sh
MIX_ENV=test WOTEX_PATH_DEPS=1 mise exec -- mix run --no-start scripts/qualify_source.exs --host
MIX_ENV=test WOTEX_PATH_DEPS=1 mise exec -- mix run --no-start scripts/qualify_source.exs --ui
```

The harness builds bundled ERTS releases under `_build/releases/` for Darwin
ARM64 and Linux ARM64, plus the local image
`wotex-tracker:0.1.0-linux-arm64-local`. `--ui` builds the separate UI package,
checks fresh, locked and minimum production consumers on both supported
Elixir/OTP lanes, and assembles `wotex_tracker_ui-0.1.0-{darwin,linux}-arm64.tar.gz`
under `_build/releases/` and `wotex-tracker-ui:0.1.0-linux-arm64-local` locally.
Its exact report is `_build/verification/ui-consumer.json`. The UI bundle keeps
the same release command and uses both private service and browser configuration
files described above. The release probe signs into the browser, checks an
enrolled asset and measurements, and verifies the old browser session is denied
after restart. Linux also exercises the read-only, non-root container. The UI
package has no endpoint or listener when consumed alone.

Linux uses the pinned Debian Bookworm
builder with Elixir 1.20.4 / OTP 29.1.2 and Hex 2.5.3. The runtime image is a
separate pinned Debian base with the libraries needed by the bundled ERTS; it
contains no external Elixir, Erlang, Mix or C compiler. Artifact, base-image,
compiler and dependency identities are recorded in
`_build/verification/host-consumer.json`. Runtime
license and notice files are retained under `licenses/` in each release. No command
publishes an image or release. Artifacts are specific to their OS/architecture.

Extract a release on its declared platform, provision configuration using its
`bin/trackerctl`, then run:

```sh
WOTEX_TRACKER_CONFIG=/absolute/private/instance/config.json bin/wotex_tracker start
```

ERTS and the CLI implementation are bundled; no system language runtime is
needed. Distribution is disabled by the release environment template. Stop the
foreground service with SIGTERM; retain its private data directory and instance
key across restart.

For a local container sidecar, create a private host directory and provision it
using the image's CLI. The example uses the current Unix UID/GID so mounted
files remain owned by their operator:

```sh
mkdir -m 700 runtime
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD/runtime:/runtime" \
  --entrypoint /opt/wotex/bin/trackerctl wotex-tracker:0.1.0-linux-arm64-local \
  --scope workshop init --directory /runtime/instance --instance-id workshop \
  --bind 127.0.0.1 --port 4000
docker run --rm --name tracker --user "$(id -u):$(id -g)" --network none \
  --read-only --tmpfs /tmp:rw,nosuid,nodev,mode=1777 -v "$PWD/runtime:/runtime" \
  -e WOTEX_TRACKER_CONFIG=/runtime/instance/config.json \
  wotex-tracker:0.1.0-linux-arm64-local
```

In another terminal, `docker exec tracker /opt/wotex/bin/trackerctl --url
http://127.0.0.1:4000 --scope workshop --token-file
/runtime/instance/operator.token capabilities` uses the machine boundary.
`docker stop --time 10 tracker` requests graceful shutdown. This loopback example
opens no host port. Remote exposure needs explicit TLS or the documented trusted
proxy configuration. The default image user is UID/GID 10001 when not overridden;
mounted configuration and data must be private and accessible to that user.

The black-box artifact probe exercises HTTP/OpenAPI/SSE, history, active-stream
SIGTERM shutdown, restart, exact receipt replay, retained revocation, process-kill
recovery and SQLite's real page ceiling. Linux additionally runs as a non-root
user on a read-only container root, checks an unwritable data destination and,
for the browser artifact, requires the authenticated operational view to expose
the exact `native.sample` measurement set with platform-specific
`service`/`linux_procfs` or `service`/`darwin_system_tools` metadata.
Each probe instance also creates a private APNs host document, requires the
authenticated capability response to report `notification_delivery` as
`configured`, and rejects release logs containing the provider key. The probe
does not contact APNs or claim device delivery.
The probe imports no BEAM source and runs without external BEAM tools in PATH.
This is software artifact evidence, not physical power-loss or device qualification.
