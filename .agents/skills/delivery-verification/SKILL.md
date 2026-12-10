---
name: delivery-verification
description: Verify an authorized WoTEx Tracker change across the library, service, UI, simulator or host and device boundaries. Use before handoff or when reviewing implementation and qualification evidence against a specification.
---

# Verify a Tracker delivery

Input is the owning contract, changed behavior and current toolchain and
dependency selections. Return the checks run, their scope, and remaining gates.

1. Read the [specification index](../../../docs/specs/WTR-index.md) and owning
   requirement. Trace the real public caller through the library, service,
   transport and visible output where affected. State the expected success,
   refusal or recovery and the evidence needed for that claim.
2. Use the [contribution checks](../../../CONTRIBUTING.md) and the
   [CI profiles](../../../.github/workflows/ci.yml) to choose the affected
   project and runtime. Preserve separate build paths and sequence checks that
   share sibling path dependencies. State the selected WoTEx source or release.
3. Use an independent expected result at the affected wire or public boundary.
   The [container scenario](../../../scripts/simulator/README.md) exercises the
   real ingress with a synthetic peer. Use its result for the observed service
   behavior and leave carrier, physical device, and external provider evidence
   with their qualification owners.
4. Record development, local acceptance, qualification, and distribution
   outcomes at the existing [evidence owner](../../../docs/evidence/implementation.md).
   A failed current prerequisite blocks its dependent work. Continue
   independent authorized work whose prerequisites hold.
