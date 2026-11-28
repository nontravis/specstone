---
approved: "c83b45a18f73"
traced_from:
  - S1
  - S2
verify_method: test
confirmed:
  - S1 7339fe4a8eca
  - S2 bf84fd573307
---

# Mark done by checkbox

## Statement

The Tidy web app shall mark a task done, and move it to its list's done group, at each tick of its checkbox.

## Edge cases

1. E01 — the User unticks a done task → the task is not done and returns to its place in the list's order.

## Rationale

Done and not done are their own actions, never part of an edit, per [Partial task update](../us05_edit_task/fr02_partial_update.md).

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** end to end
