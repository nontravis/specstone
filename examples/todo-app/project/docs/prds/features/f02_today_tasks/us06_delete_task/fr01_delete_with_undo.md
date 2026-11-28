---
approved: "ada9401998a5"
traced_from:
  - S1
  - S2
  - S3
verify_method: test
confirmed:
  - S1 d04a69b75807
  - S2 50c6d94584c3
  - S3 ef97e5c40806
---

# Delete with undo

## Statement

The Tidy web app shall show "Task deleted" and an "Undo" button in a deleted task's place for 5 s, then keep the delete.

## Edge cases

1. E01 — the User picks Undo within the 5 s → the task returns to its place.
2. E02 — the task also shows on the other list → it leaves every list at once.

## Rationale

Undo for a short time guards against a slip without a confirm step.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** end to end
