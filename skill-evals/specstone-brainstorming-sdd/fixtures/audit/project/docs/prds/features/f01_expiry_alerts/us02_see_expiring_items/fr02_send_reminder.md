---
draft: true
traced_from:
- S1
verify_method: test
confirmed:
  - S1 726aefb094de
---

# Send reminder

## Statement

The tool shall show the alert window's items in one reminder within 1 min of the reminder hour, skipping items with no expiry date.

## Edge cases

1. E01 — no item in the alert window → the tool shows no reminder that day.
2. E02 — `reminder_hour` absent → the tool shows the reminder at 08:00.

## Rationale

The Cook sees the list without running the tool.

## Verification

- **Pass criteria:** with `reminder_hour` 7, one reminder appears at 07:00 ± 1 min and lists the items in the window.
- **Level:** integration
