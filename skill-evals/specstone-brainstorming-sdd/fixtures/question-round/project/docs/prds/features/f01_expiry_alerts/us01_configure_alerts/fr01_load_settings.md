---
approved: "c0e7901d2055"
traced_from:
- S1
verify_method: test
confirmed:
  - S1 3b6b5c8e7ce1
---

# Load settings

## Statement

The pantry tool shall read the settings file keys `expiry_days` and `unit` within 1 s of start.

## Input / Output

**Input**
| Field | Type | Required | Notes |
|---|---|---|---|
| `expiry_days` | integer | no | 1 to 30; default 3 |
| `unit` | string | no | `days` or `weeks`; default `days` |

## Edge cases

1. E01 — no settings file → the tool uses `expiry_days` 3 and `unit` `days`.
2. E02 — `expiry_days` outside 1 to 30 → the tool refuses the file and names the key.

## Rationale

The Cook tunes the alert window without editing code.

## Verification

- **Pass criteria:** each edge case holds.
  - a settings file with both keys loads within 1 s, and each key takes its value.
- **Level:** unit
