---
approved: "ba983213b105"
traced_from:
  - S1
verify_method: test
confirmed:
  - S1 177038e40911
---

# Today list as the first screen

## Statement

The Tidy web app shall open the Today list as the first screen of 100 % of signed-in visits.

## Input / Output

**Output**

| Field | Notes |
|---|---|
| Header links | "Today" and "All tasks", on every signed-in screen, switch between the two lists |

## Edge cases

1. E01 — the User picks "All tasks" or "Today" in the header → that list opens in place of the other.

## Rationale

The Today list opens first, so a User sees today's tasks before any other content.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** end to end
