---
approved: "e420cc87335b"
traced_from:
  - S1
verify_method: test
confirmed:
  - S1 8d4a826bf654
---

# Partial task update

## Statement

The Tidy API shall change only the fields an update names, out of a task's title and due date.

## Edge cases

1. E01 — an update names no field → the task stays as it was.
2. E02 — an update names a field it cannot set → that field stays as it was
   - the done state, which marking done and not done change
   - the owner
   - the task ID
   - a timestamp

## Rationale

Marking done and not done are their own actions, so an edit never changes the done state.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** integration
