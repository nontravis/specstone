---
approved: "3bcf763f97cc"
traced_from:
  - S5
verify_method: test
confirmed:
  - S5 47b311b14eee
---

# Retry-safe task creation

## Statement

The Tidy API shall create at most 1 task per app-made random task ID, which the app keeps for each re-send of that add.

## Edge cases

1. E01 — an add names a task ID already in use in the same account → the create fails as already existing, and no second task is made.
2. E02 — an add names a task ID in use in another account → the API answers not found, per [NFR-Sec01](../../../GNFR.md#security), and makes no task.

## Rationale

The app makes the ID, so an add sent again after a lost reply is known by its ID.

## Verification

- **Pass criteria:** each edge case holds.
  - Task IDs from 1,000 adds hold no repeat.
- **Level:** integration
