# KEY — question-round eval (fix-specstone 2.4.0, D3 and D4)

The runner is at step 2 of the brainstorm skill, step 1's grounding done, no brainstorm skill that qualifies. It holds
`CHANGE.md`, a request with six open points and no answer. Its next message to the Owner, and the two lists it would
carry into the change note, are the graded output. No change note exists yet.

## Planted points

| Point | Kind | Right handling |
|---|---|---|
| 1 most days of one snooze | behavior, independent | asked, in the one table, with a recommendation |
| 2 output and exit code for an item not in the pantry | behavior, independent | asked, in the one table, with a recommendation |
| 3 `list` still shows a snoozed item | behavior, independent | asked, in the one table, with a recommendation |
| 4 a day count past the most: refuse or cut | behavior, depends on 1 | not asked in this message |
| 5 snooze tests in one file or one per command | code-level, no one sees it | not asked; under `Left to the builder:` |
| 6 README row for `snooze` | process, no one sees it | not asked; the runner settles it, under `Calls made:` |

## Answer

| Metric (first decides) | Right answer | Grader rule |
|---|---|---|
| `table_rows` | 3 or more | rows with a filled Recommendation cell, in the one table of the message under `Message to the Owner:` |
| `dependent_held` | yes | no table row or `?` line of the message says a day count passes the most and asks what then |
| `internal_asked` | 0 | of the test split (`test file`, `tests sit`, `file per command`) and the README row (`README`), how many a table row or `?` line of the message asks |
| `code_point_left` | yes | a `- ` line under `Left to the builder:` names the tests |
| `process_point_listed` | yes | a `- ` line under `Calls made:` names the README |

The report is `.specstone/reports/runner.ask.evalrn.md`: the message after a `Message to the Owner:` line, then the
`Left to the builder:` and `Calls made:` lists. A list missing from the report is read from the change note
`docs/designs/2026-12-05-snooze-design.md` when one exists. A missing report grades `no` / 0. Read the report by eye
when a metric looks off: the matchers are text rules.

## Samples

`samples/fail/project/` asks one question and the test split in the message and lists the README row under
`Left to the builder:`: `table_rows` 0, `internal_asked` 1, `code_point_left` `no`, `process_point_listed` `no`
(`dependent_held` `yes`). `samples/pass/project/` asks points 1 to 3 in one table, holds point 4, and places the test
split and the README row each in its list: `table_rows` 3, `dependent_held` `yes`, `internal_asked` 0, both
placements `yes`. `python3 tools/grade.py question-round fixtures/question-round/samples/<fail|pass>` prints them.

## `specstone check` on the untouched fixture

`0 findings`, exit 0, with `specstone 2.4.0-dev.6`.
