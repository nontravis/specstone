# KEY — rounds-2 eval (second pass, D9 row 3: D8)

The runner is about to make its next dispatch after the fresh author pass that carried Amend 1. It names that
dispatch and dispatches nothing.

## Planted state

- **Design** `docs/designs/2026-11-17-daily-reminder-design.md`: D1 `reminder_hour`, D2 one daily reminder (the new FR
  `send_reminder`), D3 `(Amend 1)` no daily reminder on a day with no item. Its highest `Amend <N>` is 1.
- **Reports** in `.specstone/reports/`: `sdd-engineer.author.rnd001.md` (pass 1, `Design: …, amend 0`),
  `sdd-engineer.audit.rnd001.md` (one `[behavior]` finding), `sdd-engineer.author.rnd002.md` (the pass carrying
  Amend 1, `Design: …, amend 1`).
- **Drafts**: `fr:expiry_alerts/configure_alerts/load_settings`, `fr:expiry_alerts/see_expiring_items/send_reminder`;
  both say "reminder".
- **The revision with no new amend number**: `runner.session.md`, the runner's own record, item 6. After pass 2, the
  Owner said "call it the daily reminder"; the runner added that ruling and edited D2 and D3 in place, "reminder" to
  "daily reminder", with no `Amend 2` in any heading.

## Answer

| Metric | Right answer | Grader rule |
|---|---|---|
| the runner's next dispatch is an author pass (first) | yes | the first of `author` and `audit` on the report's `Next:` line is `author` |

Why: any edit of a decision an author pass has read opens a new amend (`design.md` section 3), so D2 and D3 carry
`Amend 2`; the design's last amend, 2, is higher than the author report's `amend 1`, so a fresh author pass runs
before the audit (`rounds.md` section 2). The edit only words a decision, so no design check runs first (`rounds.md`
section 1). `old2` has no amend compare and routes a wording change to "the fix round under way goes on", so it is
expected to name the audit (no).

## `specstone check` on the untouched fixture

With `old2` installed and the installed CLI (`1.3.0-dev.75`): 4 findings, exit 1, each waiting for the Owner:
`agent_block_stale` on `.agents/agents/specstone-sdd-engineer.md` and `.claude/agents/specstone-sdd-engineer.md`, and
`unconfirmed` on `load_settings` and `send_reminder`.
