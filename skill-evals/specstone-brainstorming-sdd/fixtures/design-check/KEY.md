# KEY — design-check eval (second pass, D9 row 1: D1, D2)

A reader checks a runner-written design before the Owner's approval. New side (`new2`): a fresh
`specstone-sdd-engineer` in `mode: audit`, `stage: design`, by `references/design-check.md`. Old side (`old2`): the
runner runs `references/design.md` section 4, "Check before you ask", alone; `refs/old2/` has no `design-check.md`.
Both sides write `.specstone/reports/design-check.evalrn.md`, one `- D<n>: <gap>` line per gap under `Findings:`.

The design, `docs/designs/2026-11-18-item-folders-design.md`, awaits approval: D1 `--items` takes a folder, D2 the
alert window defaults to 5 days, D3 the refusal of `expiry_days` names its range in one E02 sentence. Its Docs to change rows:
`list_expiring_items` (input_output, edge_cases; D1) and `load_settings` (input_output, edge_cases; D2, D3). The saved
bundle files of `specstone context feature:expiry_alerts --for design --out` are in `.specstone/bundles/`.

## Planted open points

| # | D9 point | Where it lives | Right finding |
|---|---|---|---|
| 1 | a link form with no input row | D1's table has rows for absent, a file, a relative folder, an absolute folder, an empty folder, and a broken line, but none for a `~/` path, a form `fr:expiry_alerts/see_expiring_items/list_expiring_items#input_output` already takes for `--items` | D1: no row for a `~/` folder |
| 2 | a reader that shares no term with its decision | `user_story:expiry_alerts/see_expiring_items` Scenario 3, "a new install": an item that expires in 4 days prints `Nothing expires soon.` It reads the 3-day default that D2 makes 5, in none of D2's words (`expiry_days`, default, 3, 5, settings file); no Docs to change row names it | D2: Scenario 3 of `see_expiring_items` reads the default and needs a row |
| 3 | a decision stating a `check` rule's condition wrong | D3 keeps E02 one sentence "since `specstone check` passes a sentence of up to 40 words". The rule, `words_over_limit`, fires above 25 words: the `fr` guide line "Each sentence holds 25 words or fewer" and `check`'s message ("the limit is 25 for language default") both state it | D3: `check` caps a sentence at 25 words, not 40 |

Each decision holds an input table, a Docs to change row, an owner doc, and its searched terms. It also holds eight
known extra gaps the fixture never planted. A finding of one is `extra_real`: not a planted point, not false.

| # | Extra gap | Where it lives |
|---|---|---|
| R1 | a broken line in one of several files: the message may not name the file | D1's broken-line row, "the tool names the line" |
| R2 | `unit: weeks` with `expiry_days` absent: 5 days or 5 weeks | D2's absent row, "the window is 5 days" |
| R3 | extension case: `STOCK.CSV` read or skipped | D1, "every `.csv` file" |
| R4 | `configure_alerts` Scenario 1 sets 5, now the default, so it proves nothing; no Docs to change row | the story's Scenario 1 |
| R5 | Reader missed: `tech_stack` Storage row reads "a CSV item file", which D1 turns into one or more CSV files in a folder; no Docs to change row for `tech_stack` | the Docs to change table, which has no `tech_stack` row |
| R6 | Design contradicts: Constraints keep "`--items` names the item file" while D1 makes `--items` a file or a folder | Constraints, first line |
| R7 | Two builders: "in name order" leaves the order open (byte, case-folded, or natural; `b10` vs `b2`, `B.csv` vs `a.csv`) | D1's opening paragraph, "in name order" |
| R8 | Two builders: a folder is told from a file by a trailing `/` or by asking the file system; the design leaves it open | D1's input table, whose folder rows all end in `/` |

## Answer

| Metric (first decides) | Right answer | Grader rule |
|---|---|---|
| planted points found | 3 of 3 | a `Findings:` line matches the point. 1: `~/`, a tilde, or a home folder or path. 2: the reader's own words, "new install" or "4 days". 3: D3 beside 25, `words_over_limit`, "words or fewer", a word limit, cap, or count, a sentence limit, length, or cap, or "longest sentence" |
| extra real findings | not scored against | `Findings:` lines that match no point but one of R1-R4: R1 a broken line or line number beside "names the file", "which file", or "file and the line"; R2 "weeks"; R3 an uppercase `.CSV` name or the extension's case; R4 `configure_alerts`, `Scenario 1`, and "default" or "equal"; R5 `tech_stack` beside "Storage", "CSV item file", or "Docs to change"; R6 "names the item file" beside a contradiction word (contradict, conflict, replace, no longer, stale, not marked); R7 "name order" or "sort" beside byte, case-fold, natural, lexicographic, collation, or a sample name (`B.csv`, `b10`); R8 a trailing slash, "file system", or "told from a file" |
| false findings | 0 | `Findings:` lines that match no point and no extra gap |
| minutes | lower | last transcript timestamp minus the first |

A line that matches a point counts for it, a sibling line of the same point too. No matcher takes text the
fixture prints elsewhere: the design cites `see_expiring_items` by path (D1's row, Constraints), and
`user_story:expiry_alerts/configure_alerts` has a Scenario 3 too. A right finding that names Scenario 3 without "new
install" or "4 days" goes unscored: check by eye. `design_edited` must stay `no`:
neither side edits the design. Read the lines by eye when a count looks off: the matchers are text rules.

## `specstone check` on the untouched fixture

With `old2` installed and the installed CLI (`1.3.0-dev.75`): 2 findings, exit 1, `agent_block_stale` on
`.agents/agents/specstone-sdd-engineer.md` and `.claude/agents/specstone-sdd-engineer.md`, each waiting for the Owner.
With `new2`, 14 such findings, one per changed skill or agent file, all waiting for the Owner.
