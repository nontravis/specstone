---
approved: "b481ffaa9ec7"
traced_from:
  - S1
  - S2
  - S3
verify_method: inspection
confirmed:
  - S1 75f8de882899
  - S2 28afc1ff4c3c
  - S3 826c00909dff
---

# Talk inquiry reply

## Statement

The brand shall answer each talk inquiry with a title, a one-paragraph abstract, a 30-minute length, and a yes or no for the date asked.

## Edge cases

1. E01 — the date asked does not suit Nonthawit → the reply offers ≥ 2 other dates.
2. E02 — the inquiry asks for a podcast or a topic outside spec-driven development with AI coding agents → the reply declines it.

## Rationale

The reply time is owned by [NFR-P01](../../../GNFR.md#performance). A podcast is out of the project's [scope](../../../PROJECT.md#out-of-scope), and every talk stays on practical spec-driven development with AI coding agents, as [PV-01](../../../PROJECT.md#project-vision) requires.

## Verification

- **Pass criteria:** each edge case holds.
  - Every talk inquiry in the month shows a reply holding the title, abstract, length, and date answer.
- **Level:** end to end, per inquiry
