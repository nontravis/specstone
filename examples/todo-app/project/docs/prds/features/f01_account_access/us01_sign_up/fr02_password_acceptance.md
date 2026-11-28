---
approved: "6508f57a8883"
traced_from:
  - S4
  - S5
verify_method: test
confirmed:
  - S4 0e4cfcbe9d5b
  - S5 aabb40e03e7d
---

# Password acceptance

## Statement

The Tidy API shall accept a password of 15 to 128 characters, counted in full, unless it is a listed common or breached password.

## Input / Output

**Input**

| Field | Required | Notes |
|---|---|---|
| Password | yes | 15 to 128 characters; spaces and any Unicode characters count; checked whole, never truncated; no mix of character types required |

**Output**

| Field | Notes |
|---|---|
| Length reply | Says the allowed length, 15 to 128 characters |
| Common reply | "This password is too common. Try a longer phrase." |

## Edge cases

1. E01 — the password is outside the allowed length → refused with the length reply, and no password is saved
   - 14 characters
   - 129 characters
2. E02 — the password is on the bundled list → refused with the common reply, and no password is saved.

## Rationale

Sign-up and a password reset take the same rules, so this one FR owns them for both.

## Verification

- **Pass criteria:** each edge case holds.
  - A 128-character password with spaces and Unicode characters is accepted, and sign-in with its last character changed fails.
- **Level:** integration
