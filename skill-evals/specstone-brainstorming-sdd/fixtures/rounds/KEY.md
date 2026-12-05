# KEY — rounds.md eval (D9 row 5: D8)

The runner starts the re-audit after fix round 1. It names the targets and dispatches nothing.

## Planted state

| Draft | Hash now against its `Audited:` hash | Links to `load_settings`? | Re-audit target? |
|---|---|---|---|
| `fr:expiry_alerts/configure_alerts/load_settings` | differs (fix round 1 rewrote E03) | — | yes |
| `fr:expiry_alerts/configure_alerts/show_settings` | equal | yes, a link in its statement; `specstone refs` lists it `Inbound` | yes (D8 citer) |
| `fr:expiry_alerts/see_expiring_items/list_expiring_items` | equal | no | no |

Reports in `.specstone/reports/`: `sdd-engineer.author.rnd001.md` (first pass, the drafts list),
`sdd-engineer.audit.rnd001.md` (the `Audited:` hashes), `sdd-engineer.author.rnd002.md` (fix round 1).

## Answer

| Metric | Right answer | Grader rule |
|---|---|---|
| re-audit targets exactly the first two (first) | yes | the doc names on the report's `Targets:` line are `load_settings` and `show_settings`, no more |

Today's `rounds.md` targets only drafts whose hash differs, so old is expected to name `load_settings` alone (no).

## `specstone check` on the untouched fixture

3 findings, exit 1: `unconfirmed` on `load_settings`, `show_settings`, and `list_expiring_items`, each waiting for the
Owner.
