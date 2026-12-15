---
type: session
project: vault-quality-gates
date: 2026-10-19
topic: qg common interface — session 3 (web drivers, app and dashboard v2 migrations)
continues: [[2026-10-18-1903-qg-common-interface-s2]]
files_touched: [drivers/eslint.sh, drivers/depcruise.sh, drivers/fallow.sh, drivers/jscpd.sh, drivers/jscpd-added.sh, drivers/knip.sh, drivers/nuxt-typecheck.sh, drivers/stryker.sh, drivers/vitest.sh, drivers/phpunit.sh, lib/qg-driver-kit.sh, migrations/app.givore.com/*, migrations/dashboard.givore.com/*, migrations/recycling-api/*, migrations/web/in-node.sh, checks/qg-s3-SC-*.sh, checks/qg-parity-app.givore.com.sh, checks/qg-parity-dashboard.givore.com.sh, checks/qg-parity-recycling-api.sh, tests/unit/qg-cli.bats, tests/unit/qg-driver-*.bats, tests/unit/qg-migration-web.bats, tests/unit/qg-runner-in-node.bats, vault/architecture/qg-builtin-drivers.md, vault/plans/2026-10-18-1930-qg-s3-web-drivers.md, vault/plans/2026-10-18-1500-qg-s2-php-drivers.md, vault/handoffs/2026-10-19-2258-qg-s3-web-drivers.md]
decisions: []
tags: [session, quality-gate, qg, drivers, web, parity]
---

# qg common interface — session 3 (web drivers, app and dashboard v2 migrations)

## Goal

Ship the eight web drivers and the v2 gate rows for app.givore.com and dashboard.givore.com, with
row parity proven against the v1 engine, and close S3 of `vault/plans/2026-10-18-1121-qg-common-interface.md`.

## Did

- Built on `feat/qg-web-drivers` in `~/workspace/vault-quality-gates-s3`; merged into `main` as
  `7655555` and pushed on the operator's instruction. Commits `461e493`, `8a5cf63`, `6d981f4` and
  `0656449` are on the branch only.
- `bin/gate.sh verdict vault/plans/2026-10-18-1930-qg-s3-web-drivers.md --run` met SC-1..SC-6 at
  `2a16eef`. SC-7 kept failing on its environment, not its claim: `duplication`,
  `duplication-clones` and `duplication-new` read SAME.
- Parity checks now unpack `main` at `cf12432` (just before S3) as the old engine, and read each
  repo's newest commit still holding v1 `quality/checks.tsv`.
- A fifth criteria run was in flight at session end; handoff `vault/handoffs/2026-10-19-2258-qg-s3-web-drivers.md`.
- The bats suite never ran on merged `main`; the operator runs it with S5's tests.

## Learned

- `gate.sh verdict --run` skips every criterion whose work items carry an empty status, and has no
  single-criterion option.
- A parity check that takes `~/workspace/vault-quality-gates` as the old engine compares the new
  engine with itself once the session merges to `main`.
- Other sessions commit into the gated repos while a parity run takes 1.5 hours: S5 committed v2
  rows into app.givore.com, dashboard.givore.com and recycling-api on 2026-10-19.
- recycling-api's `vendor/` must match the checked-out `composer.lock`; on
  `feature/support-drafter-one-rulebook` it held `resend/resend-php`, which only `release/1.19.0` locks.
- `release/1.19.0` of recycling-api is checked out in `~/workspace/recycling-api-hotfix`, so a plain
  `git checkout` of it fails elsewhere; `--detach` works.

## Behaviors & rules

- A parity check runs its old engine from a pinned commit unpacked into its work folder → a merge to `main` never changes the old side.
- A repo whose HEAD holds v2 `quality/checks.tsv` → the check walks back to the newest commit with the v1 header.
- A base that already carries the 7add7c29 release rows → the recycling-api old fixture reuses the base commit.
- SC-5 watches the live app.givore.com only under `quality/` → edits elsewhere by other sessions do not refuse the run.

## Next

- Handoff items 1–7: read `verdict5.log`, commit verdicts, close master row S3, merge to `main`.
- Open: `vault/architecture/qg-builtin-drivers.md` was never checked against its 200-line limit after the auto-merge.

## Refs

- [[2026-10-18-1903-qg-common-interface-s2]] — the session before, which built the PHP drivers and SC-7.
- `vault/plans/2026-10-18-1930-qg-s3-web-drivers.md` — the session plan.
- `vault/plans/2026-10-18-1121-qg-common-interface.md` — the master plan, row S3.
- `vault/handoffs/2026-10-19-2258-qg-s3-web-drivers.md` — what is left.
- `vault/architecture/qg-builtin-drivers.md` — the web driver contracts.
