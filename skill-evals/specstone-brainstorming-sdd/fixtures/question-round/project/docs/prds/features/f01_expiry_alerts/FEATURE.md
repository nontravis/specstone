---
approved: "bc5f00641263"
summary: The Cook sees each pantry item before it expires.
vision:
- PV-01
---

# Expiry alerts

## Problem

The Cook finds a jar of sauce two weeks past its date at the back of the shelf, since nothing warned them.

## Benefit hypothesis

We believe fewer items will expire unused if the Cook attains a daily list of items near expiry with Expiry alerts.

## Success measures

- The Cook uses items before expiry — 90% of items by 2027-06-30

## Current alternatives

- Reading every label by hand — the tool lists only the items near expiry.

## Feature flow

```mermaid
flowchart LR
  Settings[Read settings] --> List[List expiring items] --> Show[Show the list]
```

## Out-of-scope

- Shopping lists — not planned
