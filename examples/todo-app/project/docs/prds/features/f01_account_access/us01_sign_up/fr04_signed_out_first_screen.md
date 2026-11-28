---
approved: "990efb684273"
traced_from:
  - S2
verify_method: test
confirmed:
  - S2 9ede736517fd
---

# Sign-up as the signed-out first screen

## Statement

The Tidy web app shall show the sign-up form, with a sign-in link, first on 100 % of start-page visits from a browser with no session.

## Edge cases

1. E01 — the visitor picks the sign-in link → the sign-in form opens in place of sign-up.
2. E02 — the browser holds an ended session → the sign-in form opens, per [Session lifetime](../us02_sign_in/fr02_session_lifetime.md) and [Sign-out](../us03_sign_out/fr01_sign_out.md).
3. E03 — the visit opens a reset link → the reset form opens, per [Set a new password](../us04_reset_password/fr02_set_new_password.md).

## Rationale

A new person meets sign-up first, the shortest path to a first task; a returning User takes the link.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** end to end
