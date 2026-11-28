---
approved: "3edc861118c3"
traced_from:
  - S2
verify_method: inspection
confirmed:
  - S2 abfa770f59f5
---

# Confirmed booking

## Statement

The brand shall count each workshop booking 1 time in [Workshop bookings](../../../../measurements/workshop_bookings/MEASUREMENT.md), once the Team lead confirms its date in writing.

## Edge cases

1. E01 — a booking has no date confirmed in writing → it is not counted.

## Rationale

A booking counts toward the workshop goal only with a confirmed date, as [PG-03](../../../GOAL.md#long-term-goals) states.

## Verification

- **Pass criteria:** each edge case holds.
  - Every counted booking shows the Team lead's written date confirmation.
- **Level:** end to end, per booking
