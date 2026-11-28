---
approved: "e73ba9a5e72e"
traced_from:
  - S4
verify_method: test
confirmed:
  - S4 b4733d8f8c77
---

# Reset notice

## Statement

The Tidy API shall email 1 notice per completed reset, with no password, saying to reset again and reply if the change was not theirs.

## Edge cases

1. E01 — a reset link is requested but no new password is set → no notice is sent.

## Rationale

The notice lets the owner of the address catch a reset they did not make.

## Verification

- **Pass criteria:** each edge case holds.
  - The notice reaches the email service's sandbox per [NFR-I02](../../../GNFR.md#interface).
- **Level:** integration
