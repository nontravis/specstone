---
approved: "eb036ef2e621"
traced_from:
  - S1
  - S2
verify_method: test
confirmed:
  - S1 91e6a83f4f08
  - S2 768a04dad273
---

# Sign-out

## Statement

The Tidy API shall end the session on the server for 100 % of sign-out requests, before the sign-in form opens.

## Input / Output

**Input**

| Field | Required | Notes |
|---|---|---|
| Sign out | yes | Picked from the header shown on every signed-in screen |

**Output**

| Field | Notes |
|---|---|
| Next screen | The sign-in form |

## Edge cases

1. E01 — a later request arrives on the ended session → no task is shown, and the sign-in form opens.

## Rationale

A session the server kept after sign-out would still open the account's tasks on that browser.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** end to end
