---
type: session
project: vault-quality-gates
date: 2026-12-13
topic: qg-mutation-diff-gate
files_touched: [lib/qg-driver-kit.sh, drivers/infection.sh, drivers/stryker.sh, drivers/mutation-test.sh, tests/unit/qg-driver-infection.bats, tests/unit/qg-driver-stryker.bats, tests/unit/qg-driver-mutation-test.bats, vault/architecture/qg-mutation-diff.md, vault/architecture/qg-builtin-drivers.md, vault/architecture/qg-dart-drivers.md, vault/plans/2026-12-13-1500-mutation-diff-gate.md, vault/handoffs/2026-12-13-1630-mutation-diff-operator-rows.md]
decisions: []
tags: [session, mutation, quality]
---

# qg-mutation-diff-gate

## Goal

Make every factory build run mutation testing on the lines it changed, inside the release gate, for
the six Givore and mistflare repos.

## Did

- Added `diff=yes` to `drivers/infection.sh`, `drivers/stryker.sh` and `drivers/mutation-test.sh`,
  with the shared `qg_diff_lines` in `lib/qg-driver-kit.sh` (commit 02d07d9). Contract:
  `vault/architecture/qg-mutation-diff.md`.
- Installed Stryker 9.6.1 in dashboard.givore.com (72e7570) and mistflare.studio (5ba88c7), branch
  `chore/mutation-testing` in `~/workspace/dashboard-worktrees/mutation-testing` and
  `~/workspace/mistflare.studio-worktrees/mutation-testing`.
- Committed recycling-api `infection.diff.json5` (fadb6274) on `chore/mutation-diff` in
  `~/workspace/recycling-api-worktrees/mutation-diff`.
- Added `--coverage-xml storage/coverage/coverage-xml` to recycling-api `full_suite` in
  `~/agent-factory/projects/givore.toml`.
- Wrote the operator's rows: `vault/handoffs/2026-12-13-1630-mutation-diff-operator-rows.md`.

## Learned

- The guard-bash hook refuses an agent write to any repo's `quality/checks.tsv` and refuses an agent
  setting `QG_ARGS`; the operator adds rows, and a driver is tested through bats fakes.
- Infection 0.35.12 accepts only phpunit, phpspec, codeception, testo; it refuses `pest`.
- `pest --mutate --everything` in api.mistflare.studio ran all 8804 tests with coverage (23 min under
  load 30) and then exhausted the 2 GB `memory_limit` in `php-code-coverage` `Report/PHP.php`.
- Stryker rewrites the string literal inside `import.meta.glob(...)`, and Vite then fails to parse the
  file, crashing the whole dry run.
- Stryker's coverage dry run took 7 min 17 s in dashboard.givore.com; the default 5-minute
  `dryRunTimeoutMinutes` fails it.
- A row's `exclude=` replaces the driver's default exclude instead of adding to it.

## Behaviors & rules

- A diff=yes row with no counted changed line → metric 100, tool not started.
- Counted mutants exist but none lies in a changed file → `qg_fail`, never 100.
- A Stryker config in a Vite repo → every file calling `import.meta.glob` is left out of `mutate` and
  out of the row's `exclude=`.

## Next

- api.mistflare.studio has no working mutation tool: the user decides between a Pest driver with a
  larger memory limit or `mutates()` in tests, or no mutation there.
- The operator adds rows R-1 to R-5 of the handoff; floors for dashboard, mistflare.studio and
  recycling_mobile_app wait on their first nightly score.

## Refs

- [[../plans/2026-12-13-1500-mutation-diff-gate]]
- [[../handoffs/2026-12-13-1630-mutation-diff-operator-rows]]
- [[../architecture/qg-mutation-diff]]
