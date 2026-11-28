---
approved: "fc951a112bda"
traced_from:
  - S1
verify_method: test
confirmed:
  - S1 fbab7a86152a
---

# Account creation

## Statement

The Tidy API shall create an account from exactly 2 inputs, an email address and a password, and sign its User in at once.

## Input / Output

**Input**

| Field | Required | Notes |
|---|---|---|
| Email address | yes | Trimmed, then compared case-insensitive with every account's address |
| Password | yes | Accepted per [Password acceptance](fr02_password_acceptance.md) |

**Output**

| Field | Notes |
|---|---|
| Session | The User is signed in, and the account works at once with no verification email |
| Next screen | The Today list, with the add field focused |
| Duplicate reply | "An account with this email already exists. Sign in or reset your password." |

## Edge cases

1. E01 — the email address, trimmed and compared case-insensitive, already has an account → sign-up refuses with the duplicate reply and creates no account.

## Rationale

The account works at once, and sign-up says an address is in use, for the reasons the skip lines of [Account access](../FEATURE.md#out-of-scope) give.

## Verification

- **Pass criteria:** each edge case holds.
  - A new account reaches the Today list with no email sent.
- **Level:** integration
