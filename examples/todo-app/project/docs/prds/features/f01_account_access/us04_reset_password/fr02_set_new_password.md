---
approved: "07cdf2009bd0"
traced_from:
  - S3
  - S5
  - S6
verify_method: test
confirmed:
  - S3 5cf5a486046b
  - S5 5168abb7cde9
  - S6 7bfd2a45d811
---

# Set a new password

## Statement

The Tidy API shall set a new password through a valid reset link, ending 100 % of the account's sessions and signing the User in here.

## Input / Output

**Input**

| Field | Required | Notes |
|---|---|---|
| Reset link | yes | Unused, unexpired, and issued per [Reset link request](fr01_reset_request.md) |
| New password | yes | Accepted per [Password acceptance](../us01_sign_up/fr02_password_acceptance.md) |

**Output**

| Field | Notes |
|---|---|
| Next screen | The Today list, signed in on this browser |
| Dead-link reply | `This link no longer works.` with an offer to send a new link |

## Edge cases

1. E01 — the link was used, has expired, or is unknown → the dead-link reply, and the password stays as it was.
2. E02 — the account is locked against sign-in → the completed reset ends the lock, per [NFR-Sec04](../../../GNFR.md#security).

## Rationale

Ending every session after a reset shuts out anyone who held the old password. A reset proves the address, so it may end a sign-in lock.

## Verification

- **Pass criteria:** each edge case holds.
  - After a reset, a session from another browser is refused.
- **Level:** integration
