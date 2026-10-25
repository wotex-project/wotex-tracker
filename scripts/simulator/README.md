# Container tracker simulator

Run a synthetic TAT140 without real tracker hardware. Docker owns a disposable
Elixir peer that independently builds IMEI login and Codec 8 Extended packets,
sends them to the real TCP listener and verifies acknowledgements. It has no
Tracker dependencies, service credentials, database access or host mounts.
The container runs as a non-root user with a read-only filesystem, no Linux
capabilities and bounded memory/CPU/processes. Its runtime image is digest-pinned.

Requires a running local Docker engine on Linux or macOS, repository Elixir
dependencies and the adjacent WoTEx checkout used by normal development. The
container build uses the registry only to obtain the pinned runtime image.

## Automated scenario

From `packages/tracker_service`:

```sh
WOTEX_PATH_DEPS=1 MIX_ENV=test mix test test/container_simulator_test.exs --include container
```

The scenario creates its own private service/store and ingest-only device
credential. Enrollment, provisioning and protection setup use public HTTP APIs.
It checks fragmented multi-record delivery, live position/battery changes,
missing GNSS, a reporting gap, reconnects, duplicate retransmission, CRC rejection,
unknown IMEI rejection, interrupted frames, battery alerts, complete history
export and restart persistence. Ten reports yield nine positions in two honest
route segments. The requested test fails when Docker is unavailable; default
fast tests exclude the `container` tag. The service CI profile runs it explicitly.
Containers and scratch service data are removed after the test. Closing the
owning Docker client's stdin also terminates the peer, allowing automatic removal.
The test writes `_build/test/tracker-container-simulator.json` at the repository
root with image identity, observed counts and simulator-only evidence labels.

## Live application demo

From `hosts/app`, after building the UI assets as described in the UI README:

```sh
WOTEX_PATH_DEPS=1 WOTEX_TRACKER_UI=1 MIX_ENV=dev mix run --no-start scripts/tracker_simulator.exs
```

Open the printed URL and sign in with the printed disposable token and
`simulator` scope. The application shows one simulated bike. The first packets
populate historical movement with a missing fix, reporting gap and battery
alert/recovery. Then up to 300 live reports move the tracker around the synthetic
route at two-second intervals. History/replay, map selection, protection, export
and reconnect use the normal application. The browser checks for current state
changes every three seconds. After the finite stream, the service stays open
for inspection. Stop the command when finished.

Use `--reports 30 --interval-ms 1000` for a shorter stream. The allowed bounds are
1–360 live reports and 500–30,000 ms. The API and browser bind loopback. On Linux
the TCP ingress binds only Docker's bridge gateway so the container can connect;
on macOS it uses the engine's `host.docker.internal` route to loopback. Remote
Docker daemons and rootless engines with a different bridge are not supported by
this local harness.

This is simulator evidence. Device timestamps remain untrusted under the real
profile; the simulator does not bypass position-rule clock checks. BLE radio,
carrier/modem behavior, battery life, physical Pi behavior and iPhone OS delivery
still require their corresponding real systems.
