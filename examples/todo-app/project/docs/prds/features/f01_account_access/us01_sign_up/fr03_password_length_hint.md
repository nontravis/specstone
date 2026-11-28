---
approved: "1329fd778424"
traced_from:
  - S3
verify_method: test
confirmed:
  - S3 405fbf75cd2f
---

# Password length hint

## Statement

The Tidy web app shall show, while a password is typed, how many more characters reach the 15-character minimum.

## Edge cases

1. E01 — the password holds no digit, symbol, or capital letter → the hint asks for no mix of character types.

## Rationale

The hint counts toward the minimum of [Password acceptance](fr02_password_acceptance.md), the one rule a person must meet while typing.

## Verification

- **Pass criteria:** each edge case holds.
  - A 10-character password shows 5 more characters needed.
- **Level:** end to end
