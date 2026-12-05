---
approved: "dbe62792a07a"
traced_from:
- S2
verify_method: test
confirmed:
  - S2 d61cc8252edc
---

# Refuse unknown key

## Statement

The pantry tool shall refuse a settings file that holds a key other than `expiry_days` or `unit` within 1 s of start.

## Edge cases

1. E01 — two unknown keys → the tool names both keys in one message.

## Rationale

A typo in a key name would otherwise pass unseen.

## Verification

- **Pass criteria:** each edge case holds.
  - a settings file with the key `colour` is refused, and the message names `colour`.
- **Level:** unit
