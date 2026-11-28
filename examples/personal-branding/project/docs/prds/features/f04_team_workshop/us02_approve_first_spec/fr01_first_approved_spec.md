---
approved: "812fa14e123d"
traced_from:
  - S1
  - S2
verify_method: inspection
confirmed:
  - S1 886d5302bc40
  - S2 caa13231eebd
---

# First approved spec

## Statement

The brand shall leave ≥ 1 Specstone doc the team approved in the workshop in the team's own repository, 4 hours ± 30 minutes after the start.

## Edge cases

1. E01 — the team cannot run Specstone on its own repository during the workshop → the team runs it on a new empty repository. That repository holds the approved doc at the workshop's end.

## Rationale

The workshop leads to the team running Specstone on its own project, the next step the [offer](../../../../specs/marketing/OFFER.md#ladder) ladder names. The 4 hours ± 30 minutes bound is the Owner's decision on the half-day length.

## Verification

- **Pass criteria:** each edge case holds.
  - Every workshop's end shows ≥ 1 doc the team approved in the team's own repository, or in the new empty repository.
- **Level:** end to end, per workshop
