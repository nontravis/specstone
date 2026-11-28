---
approved: "249b922c2786"
traced_from:
  - S1
  - S2
  - S3
  - S5
verify_method: test
confirmed:
  - S1 1ef95d60982f
  - S2 7f1fc0aa9f87
  - S3 400e5ea7986e
  - S5 bb0fc70a312d
---

# Sign-in

## Statement

The Tidy API shall sign a User in when the email address and password match 1 account, starting a new session at once.

## Input / Output

**Input**

| Field | Required | Notes |
|---|---|---|
| Email address | yes | The account's email address |
| Password | yes | The account's password |

**Output**

| Field | Notes |
|---|---|
| Session | A new session; the session the browser held before ends |
| Next screen | The Today list |
| Failure reply | "Email or password is wrong." |

## Edge cases

1. E01 — sign-in fails → the failure reply, with the same status and response time for every trigger, and no session starts
   - an email address with no account
   - a wrong password
   - an account locked per [NFR-Sec04](../../../GNFR.md#security)

## Rationale

The lock, counted per account, and its end at a completed password reset follow [NFR-Sec04](../../../GNFR.md#security).

## Verification

- **Pass criteria:** each edge case holds.
  - After a sign-in, a request with the browser's earlier session is refused.
- **Level:** integration
