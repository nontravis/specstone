---
approved: "db5b53c7aaf5"
traced_from:
  - S6
verify_method: test
confirmed:
  - S6 ead44bc14125
---

# Session lifetime

## Statement

The Tidy API shall end a session at most 30 days after its last request, or at most 90 days after it started.

## Edge cases

1. E01 — a request arrives on an ended session → no task is shown, and the sign-in form opens.

## Rationale

Sign-out ends a session at once, per [Sign-out](../us03_sign_out/fr01_sign_out.md); this FR bounds a session the User never signs out of.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** integration
