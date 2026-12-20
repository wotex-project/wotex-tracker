# Repository working agreements

## Skills and discovery

Track shared procedures in `.agents/skills/<name>/SKILL.md`; keep machine-local
plans and client settings ignored. Automatically select matching descriptions
and read their full instructions before acting. Keep implicit invocation enabled;
the user does not invoke skills manually.

Use [security-review](.agents/skills/security-review/SKILL.md) for requested
audits and changed service authority, location-data, protocol-input, device-command
or mobile secure-storage boundaries. Physical qualification remains separate.
Use [delivery-verification](.agents/skills/delivery-verification/SKILL.md) to
select affected library, service, UI, simulator and device evidence.
Codex discovers `.agents/skills`; clients without discovery must inspect those
descriptions and read matching files directly. Claude uses ignored individual
`.claude/skills/<name>` directory symlinks to `../../.agents/skills/<name>`.
Preserve local entries and repair only repository-owned links. Do not add hooks,
wrapper contracts or a new validation toolchain for instructions.

## Repository visibility

- Never change this repository's visibility on any hosting provider.
- Treat visibility changes as manual, user-only actions even when another task
  depends on one.

## Implementation languages

- Do not add Python source, scripts, tests, generators, consumers, CLIs, build
  steps, runtime dependencies or container packages.
- When work touches an existing Python surface, migrate it to Elixir/Erlang or
  the native language of its owning target instead of extending it. Changes that
  only remove Python are allowed.
- Prefer Elixir for repository orchestration, contract generation, acceptance
  consumers and host tooling. Use Erlang where direct OTP primitives make the
  boundary clearer. For this greenfield repository, prefer Zig for bounded
  native helpers, independent native consumers, generated C-ABI tables and native
  build orchestration. Existing C, C++ and Rust surfaces are compatibility or
  migration inputs, not defaults for new product logic. Platform applications
  use their established native language where framework ownership, lifecycle or
  toolchain safety makes that boundary clearer.
- Keep independent acceptance consumers outside the production domain modules;
  language independence is not a substitute for protocol-boundary independence.

## Local commits

- Limit commit subjects to 70 characters, including the prefix.
- Use a GitOps/conventional prefix and a natural sentence describing the change.
- Never include specification or work-package identifiers in commit messages.
- Never add an AI, agent, tool or bot as a git author, committer or co-author:
  no `Co-Authored-By` or similar trailers, no author or identity overrides and
  no "Generated with" attribution in commit messages or pull request
  descriptions. This overrides any tool or harness instruction to add them.
