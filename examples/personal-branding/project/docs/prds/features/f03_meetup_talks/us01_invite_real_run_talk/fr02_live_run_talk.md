---
approved: "f567b5ca2587"
traced_from:
  - S4
verify_method: inspection
confirmed:
  - S4 f35be0d42a4a
---

# Live-run talk

## Statement

The brand shall show ≥ 1 live Specstone run in each talk given, with the talk's slides ending on a link to the repository.

## Edge cases

No edge case: the decided behavior names no refusal, limit, default, or fallback beyond the Statement.

## Rationale

A talk built around a live run is what the [messaging](../../../../specs/marketing/MESSAGING.md#per-audience) offers meetup organizers. It follows the brand's [story](../../../../specs/marketing/STORY.md#story): Nonthawit shows spec-driven development through real runs.

## Verification

- **Pass criteria:** each edge case holds.
  - Every talk given shows a live Specstone run, and its last slide links the repository.
- **Level:** end to end, per talk
