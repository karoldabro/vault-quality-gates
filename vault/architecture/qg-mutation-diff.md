---
type: architecture
project: vault-quality-gates
slug: qg-mutation-diff
status: current
tags: [quality, gates, drivers, mutation]
---

# `diff=yes`: mutation testing on the lines a change adds

`infection`, `stryker` and `mutation-test` take `diff=yes`. The driver mutates only the files a
change touched and scores only the mutants on the lines it adds. Use it in a `kind: diff` push row
whose `threshold` is the floor. Each driver's other keys are in
`vault/architecture/qg-builtin-drivers.md` and `vault/architecture/qg-dart-drivers.md`.

| step | what the driver does |
|---|---|
| changed lines | `qg_diff_lines` in `lib/qg-driver-kit.sh` runs `guard-added-lines.sh --added --target :index` against `GUARD_CONFIG_PIN`, the factory's recorded base commit, else `QG_BASE`, and keeps the files `include=` and `exclude=` select that exist in the tree |
| no changed line | `metric: 100`; the tool never runs |
| run | `infection`: `--filter=<files>` after the row's argv; `stryker`: one comma-joined `--mutate <file>:<start>-<end>,…` and `--force`; `mutation-test`: the files as paths and `-f xunit -o reports/mutation-diff` |
| report | `infection` reads its json log (`log=` is required; the Infection config writes it); `stryker` its JSON report; `mutation-test` `reports/mutation-diff/mutation-test.xunit.xml`. Each is deleted before the run |
| score | detected over counted mutants whose start line is a changed line, two decimals; 100 when none sits on one |
| findings | every undetected and uncovered mutant on a changed line, the first 50 |

## File defaults

| driver | `include=` | `exclude=` |
|---|---|---|
| `infection` | `^app/.*\.php$` | none |
| `stryker` | `\.(ts\|vue)$` | `(\.spec\|\.test)\.ts$\|^tests?/\|\.config\.(ts\|mjs\|js)$\|\.d\.ts$` |
| `mutation-test` | `^lib/.*\.dart$` | `\.(g\|freezed\|mocks)\.dart$` |

**Constraint: an Infection row's `include=` and `exclude=` mirror the `source` of its config.**
Infection exits 0 and writes no log when `--filter` names no file it is configured to mutate, which
the driver reports as `status: error`.

## What counts as detected

| tool | detected | not detected | left out |
|---|---|---|---|
| Infection | `killed`, `killedByStaticAnalysis`, `timeouted`, `errored`, `syntaxErrors` | `escaped`, `uncovered` | `ignored` |
| Stryker | `Killed`, `Timeout` | every other status | `Ignored`, `CompileError` |
| mutation_test | a testcase with no child, or an `error` of type `timeout` | a `failure`, or any other `error` | blocked mutations, which the report omits |

## Why the target and the base

**The target is always `:index`.** The factory stages a build's change and commits it only after the
release gate, so `HEAD` would show no change.

**The base is the pin.** A build from a release branch has a merge-base with the default branch far
behind its own base, and every line of the branch would count as changed.

## Failure modes

Each is `status: error`, which makes the row unmeasurable; none scores 100:
- the tool exits outside its measured codes;
- it writes no report, so an earlier run's report is never read;
- the report holds mutants and none lies in a changed file, which means the paths did not match;
- the report cannot be parsed into counts.
