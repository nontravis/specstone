---
approved: "76d41a52ce6c"
traced_from:
  - S1
  - S2
verify_method: test
confirmed:
  - S1 b6430691d17f
  - S2 4c49fa8b1d7f
---

# Reset link request

## Statement

The Tidy API shall email an existing account a reset link holding at least 128 random bits, valid for at most 60 minutes.

## Input / Output

**Input**

| Field | Required | Notes |
|---|---|---|
| Email address | yes | The address to send the reset link to |

**Output**

| Field | Notes |
|---|---|
| Reply | "If an account exists, we sent a reset link." in the same response time for every request |
| Reset link | Tied to one account and single use; handed off per [NFR-I02](../../../GNFR.md#interface) |

## Edge cases

1. E01 — the request sends no email → the same reply in the same response time
   - an email address with no account
   - an account that had 3 reset emails within the last hour

## Rationale

One reply in one response time keeps a reset request from telling which addresses hold an account. The cap of 3 emails an hour keeps anyone from flooding a User's inbox.

## Verification

- **Pass criteria:** each edge case holds.
  - A reset link opened after 60 minutes, or a second time, fails per [Set a new password](fr02_set_new_password.md).
- **Level:** integration
