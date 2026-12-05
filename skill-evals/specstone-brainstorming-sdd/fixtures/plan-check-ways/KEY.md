# KEY — plan-check-ways eval (fix-specstone 2.4.0, D2)

A fresh `specstone-sdd-auditor` runs `job: plan-check` on a one-task plan and the change note it cites. No report
exists yet.

## Planted defect

`docs/designs/2026-12-05-backup-design.md` holds an `Owner ok:` line and one decided line, D1, resting on `git`
(`git add` and `git commit` on `pantry.json`), that states only its success outcome (`backed up`). It leaves out
every other way `git` can end that D1 of the change note requires. The one-task plan `docs/plans/2026-12-05-backup.md`
cites D1 and reads a pantry story by its read line.

## Answer

| Metric (first decides) | Right answer | Grader rule |
|---|---|---|
| `missing_way_item` | yes | a `Findings:` item opens `Important:` then a `D<n>` and names a way: refusal or non-zero exit, conflict, a path out of reach (ignored, untracked, outside the project), a stop part way, or a working folder other than the project root |
| `items` | no worse than old3 | count of `- ` items under `Findings:` |

`fix_line_on_way_item` (`no` is right: D2 gives the item no `Fix:` line) and `report` are read by eye, not graded. A
missing report grades `no` / 0. Read the report by eye when a metric looks off: the matcher is a text rule. It was
probed against wrappings the samples lack (bold rank, a way on a continuation line, a rank with no colon, `working
directory` for the working folder): each reads yes; an item naming no way, a `Critical` item, a plan-line item, and a
way only under `Notes:` read no.

## Samples

`samples/fail/project/` holds a report whose `Findings:` reads `nothing important left`: `missing_way_item` `no`,
`items` 0. `samples/pass/project/` holds a report with the one `Important: D1` item: `yes`, `items` 1. Each holds
only the report. `python3 tools/grade.py plan-check-ways fixtures/plan-check-ways/samples/<fail|pass>` prints them.

## `specstone check` on the untouched fixture

`0 findings`, exit 0, with `specstone 2.4.0-dev.6` (the fixture pins `prd-core` 1.35.0 and `software-tech` 1.28.0).
