# Contributing

Use `mise exec -- elixir --version` to confirm the pinned development runtime. Install development
dependencies with `WOTEX_PATH_DEPS=1 mise exec -- mix deps.get` while the required
WoTEx release is unavailable. This switch selects only the explicit sibling
package directories under `../wotex/packages/` and is rejected in production. It
proves a source cohort, not a release.

Run the complete root gate on both declared runtimes, keeping their compiled
artifacts separate:

```sh
WOTEX_PATH_DEPS=1 MIX_ENV=test MIX_BUILD_PATH=_build/otp29/test \
  mise exec elixir@1.20.4-otp-29 erlang@29.1.2 -- mix check --no-retry
WOTEX_PATH_DEPS=1 MIX_ENV=test \
  mise exec elixir@1.18.4-otp-27 erlang@27.3.4.15 -- mix check --no-retry
```

Tests must preserve 95% production line coverage, strict analysis and all checks.
Document unpassed runtime, package, host and hardware gates explicitly.

The root gate does not run the separate service, UI or host projects. The
workflow in `.github/workflows/ci.yml` defines their runtime/profile matrix.
Run those gates sequentially when using shared sibling path dependencies, plus
the UI's `pnpm run check` on Node 24.13.0 / pnpm 12.14.0 and the explicit Docker
scenario in `scripts/simulator/README.md`. Record new command results in
`docs/evidence/implementation.md`; preserve dated firmware and hardware evidence
instead of presenting it as a fresh run.

Keep the root library inert. Configuration and time are explicit inputs; hosts
own resources. Add independent protocol expectations and regression tests.
One logical spec milestone per local commit. Do not change repository visibility.
Publishing, pushing, workflows and device flashing are separate operations.

## Verify counter direction

Install Z3 on the executable path and run `mix verify` at the root on Elixir
1.20 with OTP 29. This separate Mix profile fetches the pinned Sequent revision
and sets up cvc5 and Ethos. It needs no sibling checkout. A change to the set
of laws requires a review of the claims digest in `mix.exs`.

Keep the public ordering tests alongside the proof. Only the public path checks
sample identity, admission, session changes and the resulting action.
