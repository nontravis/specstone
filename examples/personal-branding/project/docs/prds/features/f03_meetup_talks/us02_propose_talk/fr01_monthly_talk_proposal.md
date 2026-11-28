---
approved: "f6e614912516"
traced_from:
  - S1
verify_method: inspection
confirmed:
  - S1 43813d65ed02
---

# Monthly talk proposal

## Statement

The brand shall send ≥ 1 talk proposal to a developer meetup in Thailand or Southeast Asia in each calendar month.

## Input / Output

**Output**
| Field | Notes |
|---|---|
| Title | The talk's title. |
| Abstract | The talk's abstract. |
| Real-run post | A link to one published real-run post. |

## Edge cases

No edge case: the decided behavior names no refusal, limit, default, or fallback beyond the Statement and the Output rows.

## Rationale

Each tie with a meetup organizer can lead to a talk, as the [relationships](../../../../specs/marketing/RELATIONSHIPS.md#people) doc names.

## Verification

- **Pass criteria:** each edge case holds.
  - Every calendar month shows ≥ 1 sent proposal holding a title, an abstract, and a real-run post link.
- **Level:** end to end, per calendar month
