---
approved: "8428773223be"
traced_from:
  - S1
verify_method: test
confirmed:
  - S1 8d4a826bf654
---

# Read after a task change

## Statement

The Tidy API shall answer 100 % of reads right after a task's create or update with the task's new state.

## Edge cases

1. E01 — a read, update, or delete names a deleted task, or a task that never existed → the API answers not found, and changes nothing.

## Rationale

A read right after each change lets the app check the change took hold.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** integration
