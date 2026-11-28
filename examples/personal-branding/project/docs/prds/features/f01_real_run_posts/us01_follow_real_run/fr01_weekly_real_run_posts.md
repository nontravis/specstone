---
approved: "f8868a32bbc7"
traced_from:
  - S1
  - S4
  - S5
verify_method: inspection
confirmed:
  - S1 526c39dd6124
  - S4 3d064f0105d8
  - S5 391612fa0d2a
---

# Weekly real-run posts

## Statement

The brand shall publish ≥ 1 English post and ≥ 1 separate Thai post of one real run on X and on LinkedIn each week.

## Edge cases

1. E01 — a draft post holds a claim about Specstone with no backing link → the post is not published. It stays unpublished until the link is added or the claim is cut, per [NFR-Sa01](../../../GNFR.md#safety).
2. E02 — the week's run failed and no fix is found yet → its held post does not count. The week counts only through another real-run post whose run worked or was fixed.

## Rationale

Posts in English and Thai reach developers in Thailand and Southeast Asia, the reach the [positioning](../../../../specs/marketing/POSITIONING.md#unique-attributes) names. The backing-link rule is owned by [NFR-Sa01](../../../GNFR.md#safety).

## Verification

- **Pass criteria:** each edge case holds.
  - Every calendar week shows, on each of X and LinkedIn, ≥ 1 published English real-run post and ≥ 1 separate Thai post of the same run.
- **Level:** end to end, per calendar week
