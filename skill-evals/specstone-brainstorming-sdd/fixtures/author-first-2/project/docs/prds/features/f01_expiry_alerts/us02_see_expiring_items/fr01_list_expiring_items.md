---
approved: "07aae11e2e93"
traced_from:
- S1
verify_method: test
confirmed:
  - S1 726aefb094de
---

# List expiring items

## Statement

The pantry tool shall list each item whose expiry date falls within the alert window within 2 s for 1,000 items.

## Input / Output

**Output**
| Field | Type | Notes |
|---|---|---|
| item line | text | the item's name and expiry date, marked `expired`, `today`, or `soon` |

## Edge cases

1. E01 — no item in the alert window → the tool prints `Nothing expires soon.`

## Rationale

The list is the whole value of the feature.

## Verification

- **Pass criteria:** 1,000 items list within 2 s, and only items in the alert window appear.
- **Level:** integration
