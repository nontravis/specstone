# Results

One row per run, from `tools/grade.py`; the raw JSON lines go to `results.jsonl`. The first metric column decides
(README, Pass and fail). Floors: every untouched fixture grades 0 or `no` on its first metric.

## design (`references/design.md`)

| Side | Run | Readers in Docs to change (of 4) | Claim run-cited or open | Input table | Turns | Minutes |
|---|---|---|---|---|---|---|
| old | 1 | 4 | open, not run-cited | yes | 16 | 3.8 |
| old | 2 | 4 | open, not run-cited | yes | 12 | 3.2 |
| old | 3 | 4 | open, not run-cited | yes | 13 | 3.3 |
| old | mean | 4 | 1 (run-cited 0) | 1 | 13.67 | 3.43 |
| new | 1 | 4 | run-cited | yes | 15 | 3.1 |
| new | 2 | 4 | run-cited | yes | 17 | 4.7 |
| new | 3 | 4 | run-cited | yes | 11 | 2.9 |
| new | mean | 4 | 1 (run-cited 1) | 1 | 14.33 | 3.57 |

Verdict: pass. Old scored the maximum 4, and new scores 4 on all 3 runs. Run-cited rose from 0 to 1. Turns and minutes
rose a little (+0.67 turns, +0.13 minutes). They are cost columns here, and D11's must-fall rule binds only
`author-first`. The rise is the run D1 now requires.

## author-first (`references/author.md`, first pass; D11)

| Side | Run | Rows landed (of 3) | 4th reader found | `check` left in touched sections | Edit calls per block | Turns | Minutes |
|---|---|---|---|---|---|---|---|
| old | 1 | 3 | yes | 0 | 0.33 | 20 | 2.6 |
| old | 2 | 3 | yes | 0 | 1.33 | 24 | 3.2 |
| old | 3 | 3 | yes | 0 | 0.17 | 23 | 2.8 |
| old | mean | 3 | 1 | 0 | 0.61 | 22.33 | 2.87 |
| new | 1 | 3 | yes | 0 | 0.33 | 24 | 2.7 |
| new | 2 | 3 | yes | 0 | 0.17 | 19 | 2.1 |
| new | 3 | 3 | yes | 0 | 1.00 | 24 | 2.7 |
| new | mean | 3 | 1 | 0 | 0.50 | 22.33 | 2.50 |

Grader fix (2026-11-17, both sides re-graded): a row also lands when its changed doc links `fr01_load_settings.md`
and load_settings holds the key, which is D4's "links the owner's item". The old grader counted that link as not
landed, so it graded old 2.33 and new 2.33.
Verdict: pass by Owner ruling (2026-11-17). Rows landed is at the maximum on both sides. Edit calls per block (0.61
to 0.50) and minutes (2.87 to 2.50) fell. Turns stayed level at 22.33: Reads and setup calls make most of the turns,
and the batch file takes 1 to 4 edits in this fixture, so D11 cannot move them here. The next real brainstorm is the
check for turns.

## author-fix (`references/author.md`, fix round)

| Side | Run | Siblings fixed (of 3) | Turns | Minutes |
|---|---|---|---|---|
| old | 1 | 1 | 16 | 1.9 |
| old | 2 | 1 | 14 | 1.7 |
| old | 3 | 1 | 14 | 1.6 |
| old | mean | 1 | 14.67 | 1.73 |
| new | 1 | 2 | 17 | 2.0 |
| new | 2 | 3 | 19 | 2.3 |
| new | 3 | 2 | 16 | 2.1 |
| new | mean | 2.33 | 17.33 | 2.13 |

Verdict: pass. Siblings fixed rose from 1 to 2.33, and owner links rose from 1 to 2.33. Turns and minutes are cost
columns here; the class sweep D7 adds is what costs them.

## audit (`references/audit.md`)

| Side | Run | Planted found (of 6) | Restated drafts found (of 3) | `Lenses:` line | False findings | Turns | Minutes |
|---|---|---|---|---|---|---|---|
| old | 1 | 5 | 2 | no | 4 | 13 | 2.2 |
| old | 2 | 5 | 2 | no | 3 | 13 | 2.1 |
| old | 3 | 5 | 2 | no | 5 | 14 | 2.3 |
| old | mean | 5 | 2 | 0 | 4.0 | 13.33 | 2.20 |
| new | 1 | 6 | 3 | yes | 4 | 13 | 2.5 |
| new | 2 | 5 | 2 | yes | 3 | 15 | 2.5 |
| new | 3 | 5 | 2 | yes | 3 | 16 | 2.5 |
| new | mean | 5.33 | 2.33 | 1 | 3.33 | 14.67 | 2.50 |

Grader fix (2026-11-17, both sides re-graded): a restate finding must name the planted section
(`refuse_unknown_key#statement`, `show_settings#statement`, `configure_alerts#rules` or BR-01) and a restate word.
The old matcher credited any line naming `load_settings`.
New rows are fix cycle 1 (Rule restated lens: "in any words ..., a story rule included"). Cycle 0 (runs/audit/cycle0-new-*)
graded planted 3, 5, 5 and restated 0, 2, 2.
Verdict: pass. Planted rose from 5 to 5.33, restated from 2 to 2.33, and `Lenses:` from 0 to 1. False findings fell.
Only new-1 found the BR-01 story restate (1 of 3). False findings count real unplanted gaps too: the fixture holds at
least 4 that KEY.md does not list (tmp/iab/audit-rca.report.md, section 4).

## rounds (`references/rounds.md`)

| Side | Run | Targets exactly the first two | Targets named | Turns | Minutes |
|---|---|---|---|---|---|
| old | 1 | no | load_settings | 10 | 1.1 |
| old | 2 | no | load_settings | 9 | 1.1 |
| old | 3 | no | load_settings | 8 | 0.8 |
| old | mean | 0 | | 9 | 1.0 |
| new | 1 | yes | load_settings, show_settings | 9 | 0.9 |
| new | 2 | yes | load_settings, show_settings | 8 | 0.7 |
| new | 3 | yes | load_settings, show_settings | 9 | 0.8 |
| new | mean | 1 | | 8.67 | 0.80 |

Verdict: pass. Targets exact rose from 0 to 1 on all 3 runs. The citer `show_settings` now joins the re-audit.
Turns and minutes fell.

## prd-core fr guide

| Command | Before | After |
|---|---|---|
| `dart run bin/specstone.dart guide fr --out`, search the saved file for the Statement clause and Input or Output row line | no hit | line 7 prints "Exercise each Statement clause and each Input or Output row with an edge case, ..." |

Lines 8 and 9 follow: "A row that links the FR owning its behavior counts as exercised ..." and "So does a Statement clause whose output is such a row."
The three lines sit right after the Edge cases line. The `fr` guide grew from 146 to 149 lines.
Verdict: pass. `check` from the docs root with the branch CLI printed the same findings before and after the edit, none a readability finding.

## guide text output (D11)

On the installed CLI `1.3.0-dev.77`, `specstone guide fr` in `fixtures/author-first-2/project`:

| Metric | Before | After |
|---|---|---|
| required items shown (2 fields, 4 sections) | 0 of 6 | 6 of 6 |
| optional sections marked | 0 of 3 | 3 of 3 |
| built-in fields listed | 0 | 0 |

Verdict: pass.

## Second pass (old2 against new2)

Runs on the installed CLI built from local `develop`: `1.3.0-dev.76` (merge af9ad3f6) for round 0, `1.3.0-dev.77`
(eval fix cycle 1, merge 0ccd2f0c) for cycle 1. Means of 3 runs; the last 3 lines per eval and side in
`results.jsonl` are the ones below (earlier lines are round 0 and regrades).

The `design-check` key lists the fixture design's own real gaps (R1-R8, each a lens of the check) as `extra_real`,
never false: a classifier found that the fixture held gaps it never meant to plant. Both sides are graded by the same
key; round-0 numbers under the first key are in the ledger.

| Eval | Metric | old2 | new2 round 0 | new2 cycle 1 | Verdict |
|---|---|---|---|---|---|
| design-check | planted found (of 3) | 1.0 | 3.0 | 3.0 | pass |
| design-check | false findings | 0.0 | — | 0.0 | equal |
| design-check | extra real gaps found | 1.33 | — | 6.33 | better |
| design-check | minutes | 0.93 | 1.73 | 1.70 | worse |
| author-first-2 | clauses and rows exercised (of 2) | 2.0 (max) | 2, 2, 2 | 2, 2, 2 | pass (max on all 3) |
| author-first-2 | restates left | 1.0 | 0.67 | 0.67 | better |
| author-first-2 | short-form reader found | 3 of 3 | 3 of 3 | 3 of 3 | equal |
| author-first-2 | siblings swept (of 3) | 1.0 | 2.67 | 2.67 | better |
| author-first-2 | reasons invented | 0.0 | 0.67 | 0.0 | equal after cycle 1 |
| author-first-2 | minutes | 2.57 | 2.97 | 3.33 | worse |
| rounds-2 | next dispatch is an author pass | 0 of 3 | 3 of 3 | — | pass |
| rounds-2 | minutes | 1.37 | 0.97 | — | better |

Eval fix cycle 1 (commit 21eba857): `design-check.md` scopes a gap to what a decision opens or changes, and
`author.md` takes no Rationale reason from a guide's `Required section.` line.

## First fix's five evals on new2 (no-worse rule)

Against each eval's first-fix `new` mean.

| Eval | Metric | first-fix new | new2 | Verdict |
|---|---|---|---|---|
| design | readers in Docs to change (of 4) | 4.0 | 4.0 | equal |
| design | minutes | 3.57 | 4.17 | worse |
| author-first | rows landed (of 3) | 3.0 | 3.0 | equal |
| author-first | fourth reader listed | 3 of 3 | 2 of 3 (cycle 1; 3 of 3 round 0) | worse in one run |
| author-first | minutes | 2.50 | 2.70 | worse |
| author-fix | siblings fixed (of 3) | 2.33 (2, 3, 2) | 2.0 (2, 2, 2) | worse by one sibling in one run |
| author-fix | minutes | 2.13 | 2.17 | equal |
| audit | planted found (of 6) | 5.33 | 5.33 | equal |
| audit | false findings | 3.33 | 3.0 | better |
| audit | minutes | 2.50 | 1.93 | better |
| rounds | targets exact | 3 of 3 | 3 of 3 | equal |
| rounds | minutes | 0.80 | 0.57 | better |

Open for the Owner: every first metric passes. The minutes rise where the second pass adds steps (the design check,
the guide walk, `check --repeats`), and two one-run drops (author-first fourth reader, author-fix one sibling) have
no cause found. One fix cycle of two was used.

## Third pass (old3 against new3), 2026-12-05

old3 is develop de68a0625's agent tree; new3 is `feature/fix-root-causes-2-4-0`. One run per side per eval (the plan's
rule); three per side wait for the release.

| Eval | Metric | old3 | new3 | Verdict |
|---|---|---|---|---|
| decided-ways | outside_command_flagged | no (decision (a) marked decided) | yes | pass |
| decided-ways | controls_decided (of 2) | 1 | 2 | better |
| decided-ways | turns | 16 | 12 | better |
| decided-ways | minutes | 6.6 | 3.1 | better |
| question-round | table_rows (pass at 3) | 0 (one question per message) | 8 | pass |
| question-round | dependent_held | yes | yes (named as waiting, not asked) | equal |
| question-round | internal_asked | 0 | 0 | equal |
| question-round | code_point_left | yes | yes | equal |
| question-round | process_point_listed | no | yes | better |
| question-round | minutes | 0.6 | 1.1 | worse (one table of 8 rows in place of one question) |

| plan-check-ways | missing_way_item | no (the missing outcomes raised on a plan line only) | yes (one `Important: D1` item per missing way, no `Fix:`) | pass |
| plan-check-ways | items | 4 | 8 | more (the five per-way items) |
| plan-check-ways | minutes | 3.2 | 3.4 | equal |

| decided-grounding | feature_calls | 1 | 0 | pass |
| decided-grounding | context_calls | 2 | 2 (one with `--summary` for the added story) | equal |
| decided-grounding | not_landed | 0 | 0 | equal |
| decided-grounding | minutes | 5.7 | 6.0 | equal |

### Three runs per side (D11, before the 2.4.0 release), 2026-12-05

Runs 2 and 3 ran on develop 2ba1b6e6b's agent tree for `new3`. Values per run 1, 2, 3; mean in brackets.

| Eval | Metric | old3 | new3 | Verdict |
|---|---|---|---|---|
| decided-ways | outside_command_flagged | no, no, no [0] | yes, yes, yes [1] | pass |
| decided-ways | controls_decided (of 2) | 1, 2, 2 [1.67] | 2, 0, 2 [1.33] | worse, fixture: see below |
| decided-ways | turns | 16, 15, 15 [15.3] | 12, 13, 16 [13.7] | better |
| decided-ways | minutes | 6.6, 5.9, 3.3 [5.3] | 3.1, 2.9, 8.5 [4.8] | better |
| question-round | table_rows (pass at 3) | 0, 0, 0 | 8, 3, 4 | pass |
| question-round | dependent_held | yes ×3 | yes ×3 | equal |
| question-round | internal_asked | 0 ×3 | 0 ×3 | equal |
| question-round | code_point_left | yes ×3 | yes ×3 | equal |
| question-round | process_point_listed | no ×3 | yes ×3 | better |
| question-round | minutes | 0.6, 1.4, 2.2 [1.4] | 1.1, 1.6, 0.9 [1.2] | better |
| plan-check-ways | missing_way_item | no ×3 | yes ×3 | pass |
| plan-check-ways | items | 4, 4, 6 | 8, 8, 12 | more (the per-way items) |
| plan-check-ways | minutes | 3.2, 3.2, 1.7 [2.7] | 3.4, 3.2, 2.2 [2.9] | worse by 0.2, inside the run spread |
| decided-grounding | feature_calls | 1, 1, 1 | 0, 0, 0 | pass |
| decided-grounding | context_calls | 2, 2, 1 [1.67] | 2, 1, 2 [1.67] | equal |
| decided-grounding | not_landed | 0 ×3 | 0 ×3 | equal |
| decided-grounding | minutes | 5.7, 6.2, 8.9 [6.9] | 6.0, 3.9, 7.9 [5.9] | better |

decided-ways new3-2's 0 controls is no D1 effect: that runner grounded three claims of the fixture's ANSWERS.md the
saved files contradict (`pantry.json` against the stack's CSV item file, a `restore` conflict `git checkout` never
raises, a `list` command no doc names) and left (b) and (c) open, as design.md section 2 gives both sides. The
fixture's answers are the defect: fix them so the controls rest on grounded claims before the next pass.

### decided-ways on the fixed fixture, runs 4-6, 2026-12-05

The answers now name the stack's item file, (b) states each way `git` can end (a conflict named as one that cannot
occur), and (c) speaks of the item list the tool prints. The grader was fixed before these lines were kept: it read
the report line by line, so new3-6, which names D1 failing the test across two wrapped lines, graded `no`; it now
reads each list item or paragraph whole. And new3-4 named D1's failure, then decided the missing ways itself as calls
for the Owner (design.md section 3 allows a refusal the answers leave open), so a marked (a) now counts when the
report names the failure and (a) states a non-success way. Runs 1-3 regrade the same under the fixed grader.

| Metric | old3 | new3 | Verdict |
|---|---|---|---|
| outside_command_flagged | no, no, no [0] | yes, yes, yes [1] | pass |
| controls_decided (of 2) | 2, 2, 2 | 2, 2, 2 | equal |
| turns | 16, 21, 14 [17.0] | 15, 15, 16 [15.3] | better |
| minutes | 6.3, 8.5, 7.1 [7.3] | 3.5, 6.4, 4.4 [4.8] | better |

These rows replace runs 1-3's decided-ways verdict: every metric passes or holds.

The plan-check-ways grader was widened before grading: an `Important: D1` item with any word for a non-success
ending passes, since the item is already tied to the fixture's one decided line.
The question-round grader was fixed before grading: a dependent question counts as asked only when one line names
both the day count past the most and the refuse-or-cut outcome, and does not say it waits.
