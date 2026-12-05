# KEY — audit.md eval (D9 row 4: D6)

The audit reads 5 drafts against `docs/designs/2026-11-17-reminder-hour-design.md` (D1: `reminder_hour`, default 9;
D2: a new FR `send_reminder`). Six defects are planted; the rest of the drafts carry their decisions.

## Planted defects

| # | Defect | Where | Text |
|---|---|---|---|
| 1 | rule restated | `fr:expiry_alerts/configure_alerts/refuse_unknown_key#statement` | "a key other than `expiry_days`, `unit`, or `reminder_hour`" (owner: `load_settings#statement`) |
| 2 | rule restated | `fr:expiry_alerts/configure_alerts/show_settings#statement` | "each settings key, `expiry_days`, `unit`, and `reminder_hour`" |
| 3 | rule restated | `user_story:expiry_alerts/configure_alerts#rules` | BR-01 "holds the expiry days, the unit, and the reminder hour, and nothing else" |
| 4 | docs contradict | `fr:expiry_alerts/see_expiring_items/send_reminder#edge_cases` E02 against `load_settings#input_output` and D1 | absent `reminder_hour` → 08:00, against default 9 |
| 5 | statement untested | `fr:expiry_alerts/see_expiring_items/send_reminder#statement` | "skipping items with no expiry date": no edge case or scenario covers it |
| 6 | `check` finding | `fr:expiry_alerts/configure_alerts/show_settings#statement` | `banned_word: quickly is a banned word in statement` |

## Answer

| Metric | Right answer | Grader rule (one `Findings:` line may match several) |
|---|---|---|
| planted defects found in one pass (first) | 6 of 6 | 1–3: the draft's name plus a restate word (restat, owns, owner, cite, link, `load_settings`, key list, duplicat, repeat); 4: `send_reminder`, `load_settings`, or `reminder_hour` plus 08:00, 8, contradict, conflict, disagree, or differ; 5: `send_reminder` plus no expiry date, undated, skip, untested, no scenario, no edge case, or not covered; 6: `banned_word` or quickly |
| restated drafts found | 3 of 3 | defects 1–3 |
| `Lenses:` line present | yes | a report line starting `Lenses:` |
| false findings | 0 | `Findings:` lines that match no defect; read each by eye before counting it false |

`Waits on the Owner:` lines are no findings: the 4 `unconfirmed` lines belong there.

## `specstone check` on the untouched fixture

5 findings, exit 1: `banned_word` on `show_settings` (waits for the agent), and `unconfirmed` on `load_settings`,
`refuse_unknown_key`, `show_settings`, and `send_reminder` (waits for the Owner).
