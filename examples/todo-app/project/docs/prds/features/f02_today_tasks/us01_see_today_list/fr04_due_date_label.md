---
approved: "ed7d7c26390d"
traced_from:
  - S5
verify_method: test
confirmed:
  - S5 c02f5496402e
---

# Due date label

## Statement

The Tidy web app shall label each task's due date in 1 of 4 forms, set by that date against today.

## Input / Output

**Output**

| Field | Notes |
|---|---|
| Due today | "Today" |
| Earlier date | "Overdue · <date>" for a not-done task; "<date>" in muted text for a done task |
| Later date | "<date>" |
| No due date | No label |
| Date form | The browser locale's day and short month, such as "12 Jan" |

## Edge cases

1. E01 — the browser locale is not English → the date follows that locale's day and short month, such as "12 janv." in French.

## Rationale

One label form per case lets a User read a task's timing at a glance on either list.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** unit
