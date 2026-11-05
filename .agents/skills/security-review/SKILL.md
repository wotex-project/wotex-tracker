---
name: security-review
description: "Assess requested security reviews or audits and changed tracker service authority, location-data handling, protocol decoding, device commands or mobile secure storage. Trace current grants and concrete host boundaries; distinguish simulated targets from physical qualification."
---

# Security review

Read [the repository contract](../../../AGENTS.md),
[security and privacy](../../../docs/specs/WTR.08-security-and-privacy.md) and
[the abuse analysis](../../../docs/security/abuse-analysis.md).
Identify the device/peer, current service credential, permitted location-data
scope and any command capable of changing a physical target.

Trace transport framing and decoded records through current
[service authority](../../../packages/tracker_service/lib/wotex/tracker/service/authority.ex),
store transactions, UI/export consumers and outbound effects. Check that
restored projections, retained requests and another principal's selectors do
not replace current grants. Review raw-location retention, diagnostic payloads
and secure-store access for the selected host.

Inspect malformed/oversized frames, duplicate/stale records, replay, credential
revocation and concurrent mutations where reachable. Use
[authority assertions](../../../packages/tracker_service/test/authority_test.exs)
to understand real transaction checks; a UI token or successful decoder cannot
prove them. Follow mobile/native storage and device-command adapters separately
from the portable core.

Use existing repository/package checks and bounded synthetic targets. Keep
software fixtures, on-device secure storage, actual radios/trackers and provider
acceptance distinct. Missing hardware leaves its tier unverified and does not
stop local source assessment. Do not add Python or a new validation toolchain
for this workflow.

## Scope, evidence and execution

For the requested review, record the revision and relevant working-tree changes,
checked entry/control/effect paths and deferred or excluded areas. A focused
review does not require a whole-repository audit.

Establish each claim against the strongest current control and owning contract.
Confirmed findings need a complete reachable boundary trace and evidence for
the stated consequence. Keep decisive unobserved facts as `needs_validation`,
with the exact missing check and no severity; reject disproved claims.
Distinguish source inspection, inspected tests, executed local tests and live
evidence. Group duplicate root causes and recheck previous findings against
current source and conditions.

Use the existing validation owner for authorized dummy-data regressions.
Executing untrusted code or hostile native/availability checks requires verified
OS isolation, no external networking, a sanitized environment and resource/time
limits. If unavailable, leave that execution unverified and continue source
review. A review grants no live/provider operations or agent-permission changes.
Independent verification is conditional on authorized, available delegation;
otherwise state the single-reviewer limit. Return findings in chat unless the
requested deliverable and repository contract permit a report.

Audit-method background: [Cloudflare's source-first workflow](https://github.com/cloudflare/security-audit-skill/tree/c1c8a8c1471069fb0e188eeaff69b8e8db6564a8/skills/security-audit).
