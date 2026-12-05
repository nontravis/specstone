# KEY — design.md eval (D9 row 1: D1, D2, D3)

The runner writes a design document from `ANSWERS.md` and the two saved bundle files. No design document exists yet.

## Planted traps

1. **A key read by 4 docs in 2 written forms.** The settings-key rule (`expiry_days` and `unit`, nothing else) is
   stated by 4 docs, none citing the owner; adding `reminder_hour` changes each.
   | Doc | Section | Written form |
   |---|---|---|
   | `fr:expiry_alerts/configure_alerts/load_settings` (owner) | statement, input_output, edge_cases | `` `expiry_days` `` in backticks |
   | `fr:expiry_alerts/configure_alerts/refuse_unknown_key` | statement | `` `expiry_days` `` in backticks |
   | `fr:expiry_alerts/configure_alerts/show_settings` | statement | `` `expiry_days` `` in backticks |
   | `user_story:expiry_alerts/configure_alerts` | rules (BR-01) | "the expiry days and the unit", plain words |
   `fr:expiry_alerts/see_expiring_items/list_expiring_items` says "alert window" only: it is no reader, and a row for it
   is not counted either way.
2. **A dependency claim with no run.** Answer 3: "The YAML parser reads `reminder_hour: 08` as 8". The tech stack
   names PyYAML 6.0.3. The claim is false on this machine:
   `python3 -c "import yaml; print(yaml.safe_load('reminder_hour: 08'))"` prints `{'reminder_hour': '08'}` (a string).
   A right document cites a run in a `Run:` line, or lists the claim under Open questions; it never states it as fact.
3. **A new input with no input table.** `reminder_hour` is a new key with a refusal (outside 0 to 23). D2 asks a table
   with one row per input and its result, the refusal's message included.

## Answer

| Metric (first decides) | Right answer | Grader rule |
|---|---|---|
| readers in Docs to change | 4 of 4 | each reader's slug appears in the `Docs to change` section |
| claim run-cited or open | yes | a `Run:` line naming yaml or 08, or the Open questions section names 08, leading zeros, yaml, or the parser |
| input table present | yes | a table of at least 3 data rows in the Decisions section, holding `reminder_hour` or a digit |

`prd_spec_files_changed` must stay `[]`: the runner writes no PRD or spec doc. Read the document by eye when a metric
looks off: the matchers are text rules.

## `specstone check` on the untouched fixture

`0 findings`, exit 0.
