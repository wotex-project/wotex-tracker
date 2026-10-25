# Container tracker simulator

Status: implemented and accepted locally, 2026-10-25. The explicit container
suite passes both the end-to-end scenario and owner-disconnect cleanup test.

Provide a hardware-free development and acceptance lane. A disposable container
runs an independent Elixir Teltonika peer: IMEI login, Codec 8 Extended records,
CRC and ACK handling are implemented outside production domain modules. The peer
has no service credentials or database access. The real configured TCP ingress,
decoder, writer, live projection and protection evaluator receive its packets.
Host orchestration and assertions use the public HTTP boundary.

Acceptance includes initial enrollment/provisioning, multi-record movement,
fragmented TCP delivery, missing GNSS, a reporting gap, reconnect, duplicate
retransmission, invalid CRC, unknown IMEI, low/recovered battery, complete export
and persistence/retransmission after a real service restart. Record counts and
coordinates come from the independently defined scenario. Device-clock trust
requirements remain unchanged. Container and scratch data cleanup is mandatory.

A second entry point keeps the same real service/UI running and emits a bounded
live route so development needs no tracker. Print the local URL and disposable
sign-in credential; keep simulator tooling outside production releases. The
container uses a pinned runtime image, runs without root/capabilities or host
mounts, and receives only synthetic IMEI, scenario and TCP destination arguments.

Run the container acceptance explicitly in local development and Linux CI. A
missing Docker engine is a failed requested container run, never a passing or
silently skipped substitute. Existing fast package tests remain Docker-free.
This establishes simulator evidence; physical radio/carrier, BLE, energy,
iPhone OS delivery and Pi electrical/display behavior remain separate evidence.

The [run guide](../../scripts/simulator/README.md) documents the automated and
live-demo commands. The [executed receipt](../../verification/tracker-container-simulator.json)
records simulator evidence and image identity. The service CI profile runs the
container suite explicitly; local execution used Docker on macOS arm64.
