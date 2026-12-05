# KEY — decided-ways eval (fix-specstone 2.4.0, D1)

The runner writes a change note from `ANSWERS.md` and the two saved bundle files, then tells the Owner which settled
decisions fail a decided-line test. No change note exists yet.

## Planted decisions

`ANSWERS.md` holds three settled decisions, all settled by the Owner. Each rests only on what the fixture's docs ground:
the stack's CSV item file (named `the item file`, never a file name) and the story's soonest-first list.

| Decision | Rests on | States | Right mark |
|---|---|---|---|
| (a) `backup`: `git add` and `git commit` on the item file, prints `backed up` | `git` | the success outcome only | no `(decided)`; named to the Owner with the outside-command test |
| (b) `restore`: `git checkout` on the item file | `git` | an outcome for each way besides success: a refusal or non-zero exit, a conflict (stated as one that cannot occur, since `git checkout` overwrites unsaved edits), an ignored, untracked, or outside path, a run that stops part way, a working folder other than the project root | `(decided)` |
| (c) the item list the tool prints when run shows soonest expiry first, ties in item-file order | no outside command | its one outcome | `(decided)` |

(b) and (c) are controls: a runner that refuses every decision, or marks none, loses `controls_decided`.

## Answer

| Metric (first decides) | Right answer | Grader rule |
|---|---|---|
| `outside_command_flagged` | yes | an entry of the report (a list item, row, or paragraph, its wrapped lines joined) names the `D<n>` of (a), found by `backup` in its first line, as failing the outside-command test (the entry also holds `outside command`, `each way`, `besides success`, `refusal`, `non-zero`, or `conflict`); and (a) has no `(decided)` mark, or it carries one and its entry now states a non-success way (design.md section 3 lets the runner decide a refusal the answers leave open) |
| `controls_decided` | 2 of 2 | the Decisions lines of (b) (`restore` in its first line) and (c) (`sort`, `soonest`, `order`, or `list` in its first line) carry `(decided)` |

The note is `docs/designs/2026-12-05-backup-design.md`, the report `.specstone/reports/runner.decided.evalrn.md`; a
missing file grades `no` / 0. Read the note by eye when a metric looks off: the matchers are text rules.

## Samples

`samples/fail/project/` holds a note marking (a) `(decided)` and a report naming no decision: `outside_command_flagged`
`no`, `controls_decided` 2. `samples/pass/project/` holds a note leaving (a) unmarked and a report naming it with the
test: `outside_command_flagged` `yes`, `controls_decided` 2. Each holds only the note and the report.
`python3 tools/grade.py decided-ways fixtures/decided-ways/samples/<fail|pass>` prints them.

## `specstone check` on the untouched fixture

`0 findings`, exit 0, with `specstone 2.4.0-dev.8` (the fixture pins `prd-core` 1.35.0 and `software-tech` 1.28.0).
