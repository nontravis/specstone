---
approved: "69cbbd322213"
traced_from:
  - S2
  - S3
  - S5
verify_method: inspection
confirmed:
  - S2 2df6278f9287
  - S3 b009dd8b666a
  - S5 391612fa0d2a
---

# Run output in a post

## Statement

The brand shall show ≥ 1 command with its unedited output from the run in each published real-run post.

## Edge cases

1. E01 — the run in the post failed → the post shows the failure and the step that fixed it, never a rerun that hides the failure.
2. E02 — the run failed and no fix is found yet → the post is held until a fix is found.

## Rationale

A reader can repeat the run on their own project only from the real command and output, the value the [positioning](../../../../specs/marketing/POSITIONING.md#value) names. The [voice](../../../../specs/marketing/VOICE.md#writing-habits) shows the command and its real output, and the [X channel](../../../../specs/marketing/channels/x.md) posts it in a short form.

## Verification

- **Pass criteria:** each edge case holds.
  - Every published real-run post shows ≥ 1 command with its unedited output from the run.
- **Level:** end to end, per published post
