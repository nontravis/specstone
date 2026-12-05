# Daily reminder hour — design

Status: approved by the Owner 2026-11-17; Amend 1 (D3) approved 2026-11-18.

## 1. Intent

The Cook picks the hour of the day the pantry tool reminds them of the items near expiry.
- **Goals:** one settings key, `reminder_hour`, that sets the reminder's hour.
- **Non-goals:** more than one reminder a day; any channel beyond the terminal.
- **Actors:** `Cook`.
- **Vision:** PV-01.

## 2. Constraints

- The settings file is YAML, read by PyYAML 6.0.3 (`tech_stack:tech_stack#stack`).
- A key outside the settings keys is refused (`fr:expiry_alerts/configure_alerts/refuse_unknown_key#statement`).

## 3. Rulings

- 2026-11-17 Owner: "the settings file gains `reminder_hour`, and only that key"; supersedes "the settings file keys
  `expiry_days` and `unit`".
- 2026-11-18 Owner (Amend 1): "a day with nothing to show gets no reminder."
- 2026-11-18 Owner: "call it the daily reminder"; supersedes "the reminder".

## 4. Approaches

1. **Picked: one more key in the settings file.** The Cook edits one file.
2. **Lost: a separate reminders file.** Two files to keep in step for one number.

## 5. Decisions

**D1 — The settings file takes `reminder_hour`.** `reminder_hour` is an integer hour from 0 to 23, default 9. A value
outside 0 to 23 is refused, and the message names the key. It joins the other settings keys. Owner doc:
`fr:expiry_alerts/configure_alerts/load_settings`. Terms searched: "settings file keys", "expiry days and the unit",
"key other than".

| Input | Result |
|---|---|
| `reminder_hour` absent | the hour is 9 |
| `reminder_hour: 7` | the hour is 7 |
| `reminder_hour: 24` | refused; the message names `reminder_hour` |

**D2 — The tool shows one daily reminder.** At `reminder_hour`, the tool shows one daily reminder that lists the items
in the alert window; an item with no expiry date is skipped. A new FR `send_reminder` under
`user_story:expiry_alerts/see_expiring_items` states it, traced from its Scenario 1. Owner doc: the new FR. Terms
searched: "reminder".

**D3 — A day with no item shows no daily reminder (Amend 1).** A day with no item in the alert window shows no daily
reminder. Owner doc: `fr:expiry_alerts/see_expiring_items/send_reminder`. Terms searched: "no item in the alert
window".

## 6. Docs to change

| Doc | Sections | Decisions |
|---|---|---|
| `fr:expiry_alerts/configure_alerts/load_settings` | statement, input_output, edge_cases, verification | D1 |
| new `fr` under `user_story:expiry_alerts/see_expiring_items`: `send_reminder` | all | D2, D3 |

## 7. Open questions

None.
