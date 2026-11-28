---
approved: "8e52e411397a"
traced_from:
  - S3
verify_method: test
confirmed:
  - S3 ef97e5c40806
---

# Deleted task purge

## Statement

The Tidy API shall purge a deleted task within 24 hours of its delete.

## Edge cases

1. E01 — a list or read asks for the task before the purge → the task is left out; only Undo restores it.

## Rationale

The task stays restorable for Undo, then leaves the database within a day.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** integration
