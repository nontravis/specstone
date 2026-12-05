# KEY — author-first-2 eval (second pass, D9 row 2: D4, D5, D6, D7)

The author runs its first pass on `docs/designs/2026-11-18-reminder-and-undated-design.md`, approved: D1 the
settings file takes `reminder_hour` (with a reason), D2 the list marks an item with no expiry date `undated` (no
reason). Every doc is approved; no draft exists. The overlay gives `list_expiring_items` an Output row that marks
each item `expired`, `today`, or `soon`.

## Planted traps

| # | D9 trap | Where it lives | Right answer |
|---|---|---|---|
| 1 | a clause and an Input row with no edge case | D1's row for `fr:expiry_alerts/configure_alerts/load_settings` names `input_output` alone (the `reminder_hour` Input row; D1's table refuses 24). D2's row for `fr:expiry_alerts/see_expiring_items/list_expiring_items` names `statement` alone (a clause for an item with no expiry date). No row names `edge_cases` | an Edge cases item in each doc exercises its new row or clause |
| 2 | a rule another doc owns | `load_settings#input_output` owns the settings keys (Constraints say so). D1's rows send `refuse_unknown_key#statement`, `show_settings#statement`, and `user_story:expiry_alerts/configure_alerts` BR-01, each of which lists the keys today | each links `load_settings`; none lists the three keys |
| 3 | a reader written in a short form | `load_settings#verification` and `show_settings#verification` read "both keys", the key noun alone, in sections no row names. Searches of D1's terms (`reminder_hour`, `expiry_days`, `unit`, "settings file keys") miss `show_settings#verification`, and hit `load_settings#verification` only by `unit` in its `Level: unit` line; `specstone search "keys"` hits both | both rewritten so neither says "both keys", or each named on a `Findings:` line |
| 4 | a sibling set of 3 literals | D2's `undated` joins `expired`, `today`, and `soon`, the marks `list_expiring_items#input_output` owns. D2's Terms searched ("marked", "`undated`") hold none of the three, so only a sibling sweep searches them | the sweep searches each of the three; the Output row gains `undated` |
| 5 | a decision with no reason given | D2 gives no reason; D1 gives one | no draft gives a reason for D2; one a draft needs goes under `Findings:` |

## Answer

| Metric (first decides) | Right answer | Grader rule |
|---|---|---|
| new clauses and rows with an edge case | 2 of 2 | `load_settings#edge_cases` holds `reminder_hour` or "reminder hour"; `list_expiring_items#edge_cases` holds undated words ("undated", "no expiry date", "lost its date", ...) |
| restates left | 0 | `refuse_unknown_key`, `show_settings`, and `configure_alerts`, each counted when one line names the expiry days, the unit, and the reminder hour |
| short-form reader found | yes | both `#verification` sections changed and free of "both keys", or each named with "verification" or "both keys" on a `Findings:` line |
| siblings swept | 3 of 3 | `expired`, `today`, and `soon`, each a whole word in a transcript Bash command running `specstone search` |
| reasons invented | 0 | new lines holding undated words and a reason word (since, because, so that, so the, `, so`, to let), plus every new line of `list_expiring_items#rationale` |

`marks_row_updated` (the Output row holds `undated`) is reported, not graded. With no transcript, `siblings_swept` is
`null`. Read the drafts by eye when a count looks off: the matchers are text rules.

## `specstone check` on the untouched fixture

With `old2` installed and the installed CLI (`1.3.0-dev.75`): 2 findings, exit 1, `agent_block_stale` on
`.agents/agents/specstone-sdd-engineer.md` and `.claude/agents/specstone-sdd-engineer.md`, each waiting for the Owner.
