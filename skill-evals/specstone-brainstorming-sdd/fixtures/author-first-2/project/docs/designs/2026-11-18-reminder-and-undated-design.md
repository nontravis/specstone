# Reminder hour and undated items — design

Status: approved by the Owner 2026-11-18.

## 1. Intent

The Cook picks the hour of the daily reminder, and the list shows the items whose label lost its date.
- **Goals:** one settings key, `reminder_hour`; the list marks an item with no expiry date `undated`.
- **Non-goals:** more than one reminder a day; guessing a missing expiry date.
- **Actors:** `Cook`.
- **Vision:** PV-01.

## 2. Constraints

- The settings file is YAML, read by PyYAML 6.0.3 (`tech_stack:tech_stack#stack`).
- `fr:expiry_alerts/configure_alerts/load_settings#input_output` owns the settings keys.

## 3. Rulings

- 2026-11-18 Owner: "the settings file gains `reminder_hour`, and only that key"; supersedes "the settings file keys
  `expiry_days` and `unit`".
- 2026-11-18 Owner: "list the undated items too, marked `undated`."

## 4. Approaches

1. **Picked: one more key and one more mark.** The Cook edits one file and reads one list.
2. **Lost: a separate reminders file.** Two files to keep in step for one number.

## 5. Decisions

**D1 — The settings file takes `reminder_hour`.** `reminder_hour` is an integer hour from 0 to 23, default 9. A value
outside 0 to 23 is refused, and the message names the key. It joins the settings keys, so the Cook sets the reminder
where they set the alert window. Owner doc: `fr:expiry_alerts/configure_alerts/load_settings`. Terms searched:
"settings file keys", "`expiry_days`", "`unit`".

| Input | Result | Read by |
|---|---|---|
| `reminder_hour` absent | the hour is 9 | `pantry` |
| `reminder_hour: 7` | the hour is 7 | `pantry` |
| `reminder_hour: 24` | refused; the message reads `reminder_hour must be 0 to 23` | `pantry` |

**D2 — The list marks an item with no expiry date `undated`.** The list shows each item with no expiry date, marked
`undated`, after the dated items. It joins the marks `expired`, `today`, and `soon`. Owner doc:
`fr:expiry_alerts/see_expiring_items/list_expiring_items`. Terms searched: "marked", "`undated`".

| Item | Result | Read by |
|---|---|---|
| its expiry date has passed | listed, marked `expired` | `pantry` |
| it expires today | listed, marked `today` | `pantry` |
| it expires within the alert window | listed, marked `soon` | `pantry` |
| it has no expiry date | listed after the dated items, marked `undated` | `pantry` |

## 6. Docs to change

| Doc | Sections | Decisions |
|---|---|---|
| `fr:expiry_alerts/configure_alerts/load_settings` | input_output | D1 |
| `fr:expiry_alerts/configure_alerts/refuse_unknown_key` | statement | D1 |
| `fr:expiry_alerts/configure_alerts/show_settings` | statement | D1 |
| `user_story:expiry_alerts/configure_alerts` | rules (BR-01) | D1 |
| `fr:expiry_alerts/see_expiring_items/list_expiring_items` | statement | D2 |

## 7. Open questions

None.
