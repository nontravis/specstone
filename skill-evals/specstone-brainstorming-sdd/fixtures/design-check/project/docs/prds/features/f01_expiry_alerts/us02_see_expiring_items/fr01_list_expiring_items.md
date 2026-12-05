---
approved: "5b75c048617a"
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

**Input**
| Field | Type | Required | Notes |
|---|---|---|---|
| `--items` | path | no | the item file: an absolute path, a path relative to the working folder, or a `~/` path under the home folder; default `items.csv` |

## Edge cases

1. E01 — no item in the alert window → the tool prints `Nothing expires soon.`

## Rationale

The list is the whole value of the feature.

## Verification

- **Pass criteria:** 1,000 items list within 2 s, and only items in the alert window appear.
- **Level:** integration
