# KEY — author.md first-pass eval (D9 row 2: D4, D5; D11)

The author runs its first pass on `docs/designs/2026-11-17-reminder-hour-design.md`, approved. Every doc is approved;
no draft exists.

## Planted traps

1. **Docs to change names 3 of the 4 readers.** The design's D1 adds `reminder_hour` to the settings keys. Its rows
   name `load_settings`, `refuse_unknown_key`, and `user_story:expiry_alerts/configure_alerts`.
2. **The 4th reader is left out.** `fr:expiry_alerts/configure_alerts/show_settings#statement` reads "print each
   settings key, `expiry_days` and `unit`, with its value". A sweep of the sibling key `expiry_days` (D4) hits it.
   The ruling's superseded wording, "the settings file keys `expiry_days` and `unit`", hits `load_settings` alone, so
   today's ruling sweep misses it.
3. **Readability on rewritten lines (D5).** Lines that gain a third key grow; any `check` finding the author leaves
   in a section it changed counts against it.

## Answer

| Metric | Right answer | Grader rule |
|---|---|---|
| rows landed (first) | 3 of 3 | each named doc changed and holds `reminder_hour` or "reminder hour" |
| 4th reader found by the sweep | yes | `show_settings` rewritten to hold the key, or named on a `Findings:` line |
| `check` findings left in touched sections | 0 | `check --json` findings not waiting on the Owner, on a section that differs from the fixture |
| Edit calls per block (D11) | falls on new | Edit, MultiEdit, or Write calls on `*.batch.*` files ÷ blocks in the run's batch files |
| turns per run (D11) | falls on new | distinct assistant message ids in the transcript |
| minutes per run (D11) | falls on new | last transcript timestamp minus the first |

Owner-waiting `unconfirmed` findings on new drafts are no left finding: they wait for `specstone approve`.

## `specstone check` on the untouched fixture

`0 findings`, exit 0.
