---
approved: "5e2ff2d7a90a"
traced_from:
  - S1
verify_method: inspection
confirmed:
  - S1 b904d2d1db10
---

# Monthly walkthrough

## Statement

The brand shall publish ≥ 1 walkthrough on the blog in each calendar month.

## Edge cases

1. E01 — a walkthrough is published after its calendar month ends → it counts toward the month of its publish date, and the month before stays missed.

## Rationale

A walkthrough each month brings readers back, the retention the [loyalty](../../../../specs/marketing/LOYALTY.md#retention) doc names. The [blog channel](../../../../specs/marketing/channels/blog.md) sets the cadence of 1 post a month.

## Verification

- **Pass criteria:** each edge case holds.
  - Every calendar month shows ≥ 1 walkthrough on the blog with a publish date in that month.
- **Level:** end to end, per calendar month
