---
type: plan
project: vault-quality-gates
slug: mutation-diff-gate
repos: [vault-quality-gates, recycling-api, app.givore.com, dashboard.givore.com, recycling_mobile_app, mistflare.studio, api.mistflare.studio]
status: proposed
process_record:
arch_spec:
human_plan:
session_of:
session:
tags: [plan, quality, mutation]
---

# mutation-diff-gate — plan

## Task

Every factory build of recycling-api, app.givore.com, dashboard.givore.com, recycling_mobile_app,
mistflare.studio and api.mistflare.studio runs mutation testing on the lines it changed, inside the
release gate. A changed-line score below the repo's fixed floor resumes the build session like any
other red row. The whole-repo `mutation` row of each repo runs each measured night from
nightly-baselines.

Keywords: `diff=yes`, `mutation-diff`, `infection`, `stryker`, `mutation-test`, `GUARD_CONFIG_PIN`,
`release_gate`.

## Open & deferred

- needs a decision: api.mistflare.studio has no working mutation tool (W-10). Infection 0.35.12
  installs but refuses `testFramework: pest`. `pestphp/pest-plugin-mutate` 4.0.1 is already
  installed; `pest --mutate --everything` on one file ran all 8804 tests with coverage in 23 min, then
  exhausted the 2 GB `memory_limit` in `php-code-coverage` `Report/PHP.php`. A working row needs a new
  Pest driver and either tests that declare `mutates()` or a larger memory limit.
- open: the minutes a build adds. C-4's run records the time per repo.
- needs the operator: add every row of W-7 to W-12 from `vault/handoffs/2026-12-13-1630-mutation-diff-operator-rows.md`. The guard-bash
  hook refuses an agent write to `quality/checks.tsv`.
- needs the operator: the floors of dashboard.givore.com, recycling_mobile_app, mistflare.studio and
  api.mistflare.studio wait on each repo's first nightly score, read from
  `~/agent-factory/nightly/<repo>/<stamp>/qg/mutation/result.json`.
- blocked: those scores come from the nightly `qg-mutation` step of
  `/home/kdabrow/vault/agent-control/plans/2026-12-13-1459-nightly-ratchet.md`, which this plan
  does not build. That step skips recycling-api until its `in-server.sh` reads
  `.git/qg-server-project`.

## Open questions

| id | question | blocks | searched | status | answer |
|----|----------|--------|----------|--------|--------|
| Q-1 | Does the mutation-diff row compare with the whole-repo score or with a fixed floor? | yes (`contradicts`) | `lib/guard-metrics.sh` `guard_compare`; `vault/architecture/guard-file-formats.md` | answered | a fixed floor per repo: the last whole-repo score minus 1, rounded down |
| Q-2 | Which repos get mutation? | yes (`package`) | `package.json`, `composer.json`, `quality/checks.tsv` of each repo | answered | all six, installing the tool where it is missing |
| Q-3 | Does diff mode mutate every changed source file, or only files a config already lists? | no | `app.givore.com/stryker.config.json` `mutate` list | defaulted | every changed source file the row's `include`/`exclude` keeps; an untested changed file must gain tests |
| Q-4 | Which base does a diff-mode driver diff against? | no | `bin/guard.sh:84-107`; `agent_control/quality_gate.py` `guard` | defaulted | `GUARD_CONFIG_PIN`, the factory's recorded base sha, when set; else `QG_BASE` |

## Success criteria

| id | criterion | kind | how | check | expect | verdict | evidence |
|----|-----------|------|-----|-------|--------|---------|----------|
| C-1 | WHEN the Infection, Stryker or mutation-test driver runs with `diff=yes` THE SYSTEM SHALL diff against `GUARD_CONFIG_PIN` when set, score only mutants on changed lines, score 100 when no counted source line changed, and fail when the tool or its report fails | unit | command | `checks/qg-md-C-1.sh` | exit 0 | pass | `checks/qg-md-C-1.sh`: 16 of 16 cases passing, rc 0, 2026-12-13 |
| C-2 | WHEN the driver pages documenting `diff=yes` are linted THE SYSTEM SHALL report no defect | unit | command | `checks/qg-md-C-2.sh` | exit 0 | pass | `checks/qg-md-C-2.sh` rc 0, 2026-12-13 |
| C-4 | WHEN `qg run push --only mutation-diff` runs in a worktree of each of the six repos with one changed function THE SYSTEM SHALL print a measured changed-line score and list each escaped mutant on a changed line | delivery | observed | run after a fresh suite writes `storage/coverage/coverage-xml`; fails when the row reads `unmeasurable`, scores 100 with a mutable change, or lists a mutant outside the changed lines. no-command: each run needs the repo's toolchain, a committed row and a scratch branch | measured score, findings on changed lines only | | |
| C-5 | WHEN `qg run push --only mutation-diff` runs in a recycling-api worktree that changed only a markdown file THE SYSTEM SHALL score 100 without starting Infection | delivery | observed | fails when the row reads `unmeasurable` or the row log shows an Infection run. no-command: same as C-4 | `100`, status `ok` | | |

## Definition of done

| id | line | state | evidence |
|----|------|-------|----------|
| D-1 | `./tests/run.sh tests/unit` passes in vault-quality-gates | done | 1047 of 1047 `ok`, rc 0, 2026-12-13 |
| D-3 | lint | absent: no linter in vault-quality-gates; doc-lint covers its markdown (C-2) | |

## Verified current state

- `guard_compare` judges a `kind: diff` row against the fixed `threshold` only; it never reads a
  baseline · `lib/guard-metrics.sh:320-358` · 2026-12-13
- The release run builds its changed list as `git diff --name-only <base>` against the working tree,
  and the factory runs `git add -A` before the release gate, so new build files count as changed ·
  `bin/guard.sh:184`, `agent-control/agent_control/delivery.py:505` · 2026-12-13
- recycling-api's `in-server.sh` mounts only the tree at `/app`; a factory worktree's `.git` file
  points outside it, so Infection's own `--git-diff-lines` cannot run git there ·
  `recycling-api/quality/bin/in-server.sh` · 2026-12-13
- app.givore.com's `in-node.sh` runs Stryker on the host; Stryker accepts `--mutate <file>:<start>-<end>` ·
  `app.givore.com/quality/bin/in-node.sh` · 2026-12-13
- Last whole-repo scores: recycling-api 99.38 (`storage/infection/summary.json`); app.givore.com
  74.33 (`quality/baseline.tsv`); the other four none · 2026-12-13
- dashboard.givore.com and mistflare.studio run vitest 4 on Nuxt 4 and have no Vue plugin in
  `vitest.config.ts`; Stryker's first coverage run takes 7 min 17 s and 2 min 7 s · branch
  `chore/mutation-testing` of each · 2026-12-13
- api.mistflare.studio runs Pest 4.7.8 on PHPUnit 12.5.33 and already has `pestphp/pest-plugin-mutate`
  4.0.1; Infection 0.35.12 accepts only phpunit, phpspec, codeception, testo · `composer.lock`,
  `vendor/infection/infection` · 2026-12-13
- recycling_mobile_app has no `origin/HEAD` and its builds start from `release/X.Y.Z`, so
  `guard_release_base` diffs against master; the factory exports its recorded base as
  `GUARD_CONFIG_PIN`, which drivers inherit · `bin/guard.sh:84-107`, `agent_control/quality_gate.py` `guard` · 2026-12-13
- mutation_test 1.8.0 writes an XML report with `<mutation line="…">` per mutation ·
  `~/.pub-cache/hosted/pub.dev/mutation_test-1.8.0/lib/src/reports/xml_report.dart:37` · 2026-12-13
- The mistflare factory runs `full_suite = []` for api.mistflare.studio, so no coverage is left for
  Infection's `--skip-initial-tests` · `~/agent-factory/projects/mistflare.toml:50` · 2026-12-13
- Stryker 9.6.1 reads `--mutate` as one comma list and keeps only the last repeated flag;
  `--incremental` takes no value · `node_modules/@stryker-mutator/core/dist/src/stryker-cli.js:13,110` · 2026-12-13
- Infection 0.33 writes file paths as `/app/<path>` inside `in-server.sh`; it sets the json log path
  only from its config file; with a `--filter` that matches no source file it exits 0 and writes no
  log; its json log lists killed mutants with `originalStartLine` at the default verbosity · 2026-12-13
- In the factory, `QG_TARGET` is `HEAD` while the build's change is staged, not committed; the
  default `:index` target of `guard-added-lines.sh` sees it · `lib/qg-driver.sh:129` · 2026-12-13
- The nightly recycling-api suite already writes `storage/coverage/coverage-xml`; the factory
  `full_suite` writes only clover and junit · `quality/checks.tsv` `tests-suite`,
  `~/agent-factory/projects/givore.toml:114` · 2026-12-13
- Infection in recycling-api is 0.33.3; Stryker in app.givore.com is 9.6.1 · lock files · 2026-12-13

## Decisions

| decision | reason | record |
|----------|--------|--------|
| The `mutation-diff` row is `kind: diff`, `direction: up`, threshold = last whole-repo score minus 1, rounded down: recycling-api 98, app.givore.com 73 | the engine compares a changed-line row only with a fixed number | local |
| Each driver computes changed lines on the host with `guard-added-lines.sh --added --bases "${GUARD_CONFIG_PIN:-$QG_BASE}"` and its default `:index` target, never `--target "$QG_TARGET"` | Infection inside `in-server.sh` cannot reach a worktree's git directory; `HEAD` misses the staged build change; a release-branch build must diff against its own base | local |
| Changed lines pass the row's `include`/`exclude` before anything runs; recycling-api's row mirrors `infection.json5` sources and excludes | Infection writes no log when `--filter` matches no source file | local |
| Infection diff mode runs `--configuration=infection.diff.json5 --filter=<files>`; that config writes the json log; `log=` is required, deleted before the run, and a missing or unparseable log is `qg_fail` | the score comes from the log; a stale or absent log must never read as a pass; the nightly whole-repo run keeps its smaller config | local |
| Infection paths pass `guard_strip_app` before matching; counted mutants none of which lie in a changed file is `qg_fail` | an unmatched `/app/` prefix would score 100 | local |
| Score = detected ÷ (detected + escaped + uncovered), detected = killed + timeouted + errored + syntaxErrors + killedByStaticAnalysis, over mutants on changed lines | the same partition Infection's MSI counts | local |
| Stryker diff mode passes one comma-joined `--mutate <file>:<start>-<end>,…` and `--force` | Stryker keeps only the last repeated `--mutate`; `--incremental` takes no value | local |
| No counted changed line, or zero counted mutants on changed lines, writes `metric: 100` and, for the first, runs nothing; a delete-only change scores 100 | the release gate refuses an unmeasurable row; a build that changed no mutable code must pass | local |
| mutation-test diff mode passes the changed `lib/` Dart files as paths, reads the XML report, and scores only mutations whose `line` is changed | the report carries a line per mutation | local |
| dashboard.givore.com and mistflare.studio install `@stryker-mutator/core` 9.6.1 and `@stryker-mutator/vitest-runner` with pnpm; `stryker.config.json` mutates `app/**/*.ts` minus tests, with `dryRunTimeoutMinutes: 30`; mistflare.studio also leaves out the two files that call `import.meta.glob` | the same versions as app.givore.com; vitest there loads no `.vue`; Vite fails to parse a mutated glob literal | local |
| Every repo without one gets a whole-repo `mutation` row, `on: baseline`, `kind: repo`, threshold 1; its `mutation-diff` floor is its first nightly score minus 1, rounded down | the nightly `qg-mutation` step measures the score the floor comes from | local |

## Scope & non-goals

Covers the Infection, Stryker and mutation-test drivers, their docs pages, the tool install and the
`mutation` and `mutation-diff` rows of the six repos, and recycling-api's factory `full_suite`.

Not covered:
- running the whole-repo `mutation` row at night: `/home/kdabrow/vault/agent-control/plans/2026-12-13-1459-nightly-ratchet.md` owns it, including `agent_control/nightly.py` and `tests/test_nightly.py`;
- any agent-control build-loop change: `quality_gate.release_gate` already runs every push row;
- hotfix builds: they skip the release gate, so they skip mutation too.

## Artifact lifecycles

| artifact | what requires it | who writes it | who reads it | missing or wrong |
|---|---|---|---|---|
| `diff=yes` key in a row's `args` | `drivers/infection.sh`, `drivers/stryker.sh`, `drivers/mutation-test.sh` `run` branch | the operator, in `quality/checks.tsv` | the three drivers through `qg_kv diff` | absent: the driver runs whole-repo, as today; another value is `qg_fail` |
| `result.json` `metric` of a diff run | `guard_run_driver` in `lib/qg-driver.sh` | the three drivers through `qg_result` | `guard_compare` against the row's floor | no number: the row is `unmeasurable` and `release_gate` refuses the build |
| Infection json log `storage/infection/diff.json` | the diff-mode score in `drivers/infection.sh` | Infection, configured by `infection.diff.json5` in recycling-api | `drivers/infection.sh` | missing, stale or unparseable: deleted before the run, then `qg_fail`; the row is `unmeasurable` |
| `findings.json` of a diff run: escaped and uncovered mutants on changed lines | `quality-reports/REPORT.md`, which `release_gate` sends back to the build | the three drivers | the build session resumed by `build_checks.measure` | unwritable: the driver writes `-` and the score still judges |
| `mutation-diff` row in `quality/checks.tsv` | `guard.sh release` with no ref, called by `quality_gate.release_gate` | the operator, committed with `QG_SKIP_REASON` | `guard_load_checks` at the build's base commit | malformed row: the file does not load and the commit gate refuses through `gate-config-invalid` |
| `storage/coverage/coverage-xml` and `junit.xml` from the factory `full_suite` | Infection `--coverage=storage/coverage --skip-initial-tests` in the recycling-api row | `full_suite` in `~/agent-factory/projects/givore.toml` | Infection through `drivers/infection.sh` | missing: Infection fails, the row is `unmeasurable`, and the build is refused |
| mutation_test XML report under `mutation-test-report/` | the diff-mode score in `drivers/mutation-test.sh` | mutation_test with `--format xml` | `drivers/mutation-test.sh` | missing or unparseable: deleted before the run, then `qg_fail` |
| `GUARD_CONFIG_PIN` in a driver's environment | the diff base of the three drivers | `quality_gate.guard` in agent-control, through `bin/guard.sh` | the three drivers | unset (a hand run): the driver uses `QG_BASE` |

## Work items

| id | file (exact path) | action | tool | constraint | covers | verification | status |
|----|-------------------|--------|------|------------|--------|--------------|--------|
| W-1 | `/home/kdabrow/workspace/vault-quality-gates/drivers/infection.sh` | `diff=yes` per Decisions: changed lines filtered by `include`/`exclude`; none → 100 with no run; require `log=`, delete it, run with `--filter=<files>` and the row's argv; strip `/app/`, score changed-line mutants, escaped and uncovered ones become findings | Edit | a non-diff run keeps its argv and metric | C-1, C-5 | `checks/qg-md-C-1.sh` | done |
| W-2 | `/home/kdabrow/workspace/vault-quality-gates/drivers/stryker.sh` | `diff=yes`: changed lines (default include `\.(ts|vue)$`, exclude `(\.spec|\.test)\.ts$|^tests?/`); one comma-joined `--mutate` of contiguous ranges, plus `--force`; none → 100; score only mutants whose `location.start.line` is changed | Edit | as W-1 | C-1 | `checks/qg-md-C-1.sh` | done |
| W-3 | `/home/kdabrow/workspace/vault-quality-gates/drivers/mutation-test.sh` | `diff=yes`: changed `lib/**/*.dart` lines; none → 100; run with the changed files as paths and `--format xml`; delete the old report first; score only mutations whose `line` is changed; zero → 100; undetected ones become findings | Edit | as W-1 | C-1 | `checks/qg-md-C-1.sh` | done |
| W-4 | `/home/kdabrow/workspace/vault-quality-gates/tests/unit/qg-driver-infection.bats`, `/home/kdabrow/workspace/vault-quality-gates/tests/unit/qg-driver-stryker.bats`, `/home/kdabrow/workspace/vault-quality-gates/tests/unit/qg-driver-mutation-test.bats` | add the cases `checks/qg-md-C-1.sh` names | Edit | fakes only, no real tool | C-1 | `checks/qg-md-C-1.sh` | done |
| W-5 | `/home/kdabrow/workspace/vault-quality-gates/vault/architecture/qg-builtin-drivers.md`, `/home/kdabrow/workspace/vault-quality-gates/vault/architecture/qg-dart-drivers.md` | document `diff=yes`: keys, base, score, the 100 rule, the required report | Edit | the shared rule once on the builtin page; the Dart page references it | C-2 | `checks/qg-md-C-2.sh` | done |
| W-6 | `/home/kdabrow/agent-factory/projects/givore.toml` | recycling-api `full_suite` adds `--coverage-xml storage/coverage/coverage-xml` | Edit | no other flag changes | C-4 | `ls storage/coverage/coverage-xml` in a factory worktree after a build | done |
| W-7 | `/home/kdabrow/workspace/recycling-api-worktrees/mutation-diff/infection.diff.json5`, `/home/kdabrow/workspace/recycling-api-worktrees/mutation-diff/quality/checks.tsv` | config committed on `chore/mutation-diff` (fadb6274); row R-1 of `vault/handoffs/2026-12-13-1630-mutation-diff-operator-rows.md` | operator | after W-1 and W-6 | C-4,C-5 | `qg run push --only mutation-diff` on a scratch branch | operator |
| W-8 | `/home/kdabrow/workspace/worktrees/app.givore.com-mutation-diff/quality/checks.tsv` | row R-2 of `vault/handoffs/2026-12-13-1630-mutation-diff-operator-rows.md` | operator | after W-2 | C-4 | as W-7 | operator |
| W-9 | `/home/kdabrow/workspace/dashboard-worktrees/mutation-testing/quality/checks.tsv` | Stryker install committed on `chore/mutation-testing` (72e7570); rows R-3a and R-3b of `vault/handoffs/2026-12-13-1630-mutation-diff-operator-rows.md` | operator | R-3b floor after the first nightly score | C-4 | `pnpm exec stryker run stryker.config.json --dryRunOnly` exits 0 | operator |
| W-10 | `/home/kdabrow/workspace/api.mistflare.studio-worktrees/mutation-testing/quality/checks.tsv` | choose a tool per Open & deferred, then rows `mutation` and `mutation-diff` | decision | Infection refuses Pest; Pest's plugin runs out of memory | C-4 | one file mutated and scored | blocked |
| W-11 | `/home/kdabrow/workspace/mistflare.studio-worktrees/mutation-testing/quality/checks.tsv` | Stryker install committed on `chore/mutation-testing` (5ba88c7); rows R-4a and R-4b of `vault/handoffs/2026-12-13-1630-mutation-diff-operator-rows.md`; R-4a replaces the `kind: absent` row | operator | as W-9 | C-4 | as W-9 | operator |
| W-12 | `/home/kdabrow/workspace/recycling_mobile_app/quality/checks.tsv` | row R-5 of `vault/handoffs/2026-12-13-1630-mutation-diff-operator-rows.md` | operator | lands on the branch the factory builds from; never merge a release branch into master | C-4 | as W-7 | blocked |

## Sequencing & dependencies

1. W-1 to W-5 land in vault-quality-gates; W-6 lands in the factory config.
2. W-7 and W-8 follow their drivers.
3. W-9 to W-11 install the tools and the whole-repo `mutation` rows; W-12 needs only W-3.
4. The first nightly `qg-mutation` run of each new repo gives its score; the operator then commits its
   `mutation-diff` row with that score minus 1.

The release gate reads `checks.tsv` at the build's base commit, so a row binds only builds based
after its commit.

## Rollback

Each piece reverts on its own with `git revert`; a tool install reverts with `pnpm remove` or `composer remove`. Deleting the `mutation-diff` row from a repo's
`quality/checks.tsv` stops the gate for builds based after that commit. Nothing here is irreversible.

## Test plan

Unit tests run in the bats Docker harness (`tests/run.sh`) with the fake tool of each driver's suite.
The two delivery criteria run by hand once the operator commits the rows.

## Test design dossier

Decision table for each driver in diff mode:

| counted changed lines | mutants on them | tool | metric |
|---|---|---|---|
| none (including delete-only) | — | not started | 100 |
| some | zero | started | 100 |
| some | all detected | started | 100 |
| some | some escaped or uncovered | started | detected share; escaped and uncovered become findings |
| some | — | fails, or writes no log | error, row unmeasurable |

Fault hypotheses: a mutant outside the changed lines enters the score; an uncovered mutant counts as
detected; an `/app/` path never matches; a stale log from an earlier run is read; Stryker drops all
but one range.

## Test backlog

| id | source | kind | target (exact path) | intent | priority | disposition |
|----|--------|------|---------------------|--------|----------|-------------|
| T-1 | row 1 | unit | `tests/unit/qg-driver-infection.bats` | no counted changed line: metric 100, fake never called | high | |
| T-2 | row 4, `/app/` fault | unit | `tests/unit/qg-driver-infection.bats` | json log with `/app/` paths, mutants on and off changed lines: score and findings count only changed lines | high | |
| T-3 | uncovered fault | unit | `tests/unit/qg-driver-infection.bats` | an uncovered mutant on a changed line lowers the score | high | |
| T-4 | row 2 | unit | `tests/unit/qg-driver-infection.bats` | zero mutants on changed lines: metric 100 | high | |
| T-5 | row 5, stale-log fault | unit | `tests/unit/qg-driver-infection.bats` | tool fails or writes no log while an old log exists: `qg_fail`, never 100 | high | |
| T-6 | non-diff unchanged | unit | `tests/unit/qg-driver-infection.bats` | without `diff=yes` the argv and metric match today | high | |
| T-7 | rows 1, 4, 5, range fault | unit | `tests/unit/qg-driver-stryker.bats` | one comma-joined `--mutate` with every range and `--force`; empty diff 100; changed-line score; no report is error | high | |
| T-9 | rows 1, 2, 4, 5 | unit | `tests/unit/qg-driver-mutation-test.bats` | changed files as paths; XML report scored on changed lines only; empty diff 100; missing report is error | high | |
| T-10 | pinned base | unit | `tests/unit/qg-driver-infection.bats` | with `GUARD_CONFIG_PIN` set, changed lines come from the pin, not `QG_BASE` | high | |

## Refs

- `/home/kdabrow/workspace/vault-quality-gates/vault/architecture/guard-file-formats.md` — the
  `checks.tsv` columns and why a `kind: diff` row never reads a baseline.
- `/home/kdabrow/workspace/vault-quality-gates/vault/architecture/qg-driver-contract.md` — the
  environment and `result.json` every driver follows.
- `/home/kdabrow/workspace/agent-control/agent_control/quality_gate.py` `release_gate` — the factory
  step that runs the push rows and resumes the build on a red row.
