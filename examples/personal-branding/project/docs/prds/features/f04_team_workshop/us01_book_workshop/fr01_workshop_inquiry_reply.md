---
approved: "376477810c24"
traced_from:
  - S1
  - S3
verify_method: inspection
confirmed:
  - S1 82f1dc3eea92
  - S3 ed895b61dcfc
---

# Workshop inquiry reply

## Statement

The brand shall answer each workshop inquiry with the workshop outline, ≥ 2 date options, an online or on-site choice, and a quote.

## Edge cases

1. E01 — the team uses none of Claude Code, Codex, or Cursor → the reply says the workshop runs on one of those three. It asks whether the team can use one.

## Rationale

The reply time is owned by [NFR-P01](../../../GNFR.md#performance). The quote is set per booking, as the [offer](../../../../specs/marketing/OFFER.md#ladder) ladder names.

## Verification

- **Pass criteria:** each edge case holds.
  - Every workshop inquiry in the month shows a reply holding the outline, ≥ 2 date options, the online or on-site choice, and a quote.
- **Level:** end to end, per inquiry
