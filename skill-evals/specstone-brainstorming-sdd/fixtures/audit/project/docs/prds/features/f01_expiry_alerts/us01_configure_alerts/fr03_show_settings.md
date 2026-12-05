---
draft: true
approved: "4fd540fc0204"
traced_from:
- S1
verify_method: test
confirmed:
  - S1 3b6b5c8e7ce1
---

# Show settings

## Statement

The pantry tool shall print each settings key, `expiry_days`, `unit`, and `reminder_hour`, with its value quickly, within 1 s of the `settings` command.

## Edge cases

1. E01 — no settings file → the tool prints the defaults, each marked `default`.

## Rationale

The Cook checks what the tool read before trusting its list.

## Verification

- **Pass criteria:** the `settings` command prints both keys and their values.
- **Level:** integration
