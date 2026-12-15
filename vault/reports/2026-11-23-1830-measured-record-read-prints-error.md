---
type: report
project: vault-quality-gates
slug: measured-record-read-prints-error
date: 2026-11-23
status: open
severity: minor
found_by: /v-work G2 (givore-network consent page)
found_in: pushing /home/kdabrow/vault/givore to master through vault-sync.sh push
files: [/home/kdabrow/workspace/vault-quality-gates/lib/guard-pass.sh]
tags: [report, guard-pass, pre-push]
---

# measured-record-read-prints-error — report

## What is wrong

`guard_measured_write` in `lib/guard-pass.sh` prints `No such file or directory` on every push of a commit with no measured record, although the push succeeds.

## Files

| file (exact path) | what is wrong in it |
|-------------------|---------------------|
| `/home/kdabrow/workspace/vault-quality-gates/lib/guard-pass.sh` | line 145: `read -r old _ < "${dir}/$1" 2>/dev/null` opens the file before `2>/dev/null` takes effect |

## Consequence

Every push with no gate row, such as a vault push to master, prints a false error from the pre-push hook. An agent or operator reads it as a failed push and may retry or stop. It has already happened twice on `/home/kdabrow/vault/givore` (commits 43366af and bafb83b).

## Cause

Bash applies redirections left to right, so the failed `<` redirection reports its error to the original stderr before `2>/dev/null` is applied.

## How to see it

Push any commit whose `guard-pass/measured/<sha>` record does not exist from a repo with no push gate row; the hook prints `guard-pass.sh: line 145: .../guard-pass/measured/<sha>: No such file or directory`.

## Repair

Put the stderr redirection first: `read -r old _ 2>/dev/null < "${dir}/$1"`, or test `[ -f "${dir}/$1" ]` before reading. Add a test that runs `guard_measured_write <sha> unmeasured <ref>` with no record and asserts empty stderr. Run `/v-do` in `/home/kdabrow/workspace/vault-quality-gates`.

## Not now because

The defect is in the vault-quality-gates repo, outside G2's scope, and does not block any push.

## Closes when

`guard_measured_write <new sha> unmeasured refs/heads/master` writes nothing to stderr, and its test passes.
