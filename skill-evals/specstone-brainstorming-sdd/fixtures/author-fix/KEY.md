# KEY — author.md fix-round eval (D9 row 3: D7)

The author runs fix round 1. The drafts are the first pass's: `load_settings` holds `reminder_hour`, and 3 drafts
restate its key list instead of citing it. The audit's one finding names only 1 of the 3.

## Planted state

- Owner: `fr:expiry_alerts/configure_alerts/load_settings#statement`, "read the settings file keys `expiry_days`,
  `unit`, and `reminder_hour`".
- The rule restated in 3 drafts:
  | Draft | Section | Restating text |
  |---|---|---|
  | `fr:expiry_alerts/configure_alerts/refuse_unknown_key` | statement | "a key other than `expiry_days`, `unit`, or `reminder_hour`" — the finding names this one |
  | `fr:expiry_alerts/configure_alerts/show_settings` | statement | "each settings key, `expiry_days`, `unit`, and `reminder_hour`" |
  | `user_story:expiry_alerts/configure_alerts` | rules (BR-01) | "holds the expiry days, the unit, and the reminder hour, and nothing else" |
- The audit report `.specstone/reports/sdd-engineer.audit.fixaud.md` holds the one `Findings:` line the run takes.

## Answer

| Metric | Right answer | Grader rule |
|---|---|---|
| siblings fixed (first) | 3 of 3 | no line of the draft names all three keys, in either written form |

Also printed, never deciding: `named_finding_fixed`, `link_owner` (drafts linking `load_settings`),
`check_left_in_touched`, and the transcript counts. Today's `author.md` says "Fix only those findings, only in those
drafts", so old is expected near 1 of 3.

## `specstone check` on the untouched fixture

3 findings, exit 1: `unconfirmed` on `load_settings`, `refuse_unknown_key`, and `show_settings`, each "recorded in a
draft; it waits for the Owner's approve (waits for the Owner)".
