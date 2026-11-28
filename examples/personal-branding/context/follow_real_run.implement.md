<!-- Saved output of `specstone context real_run_posts/follow_real_run --for implement --out` (bundle file), 2.2.0-dev.0, 2026-11-28 -->

==> real_run_posts (feature) · prds/features/f01_real_run_posts/FEATURE.md <==
---
approved: "59ce0a83031d"
summary: Weekly real-run posts on X and LinkedIn show developers Specstone at work.
vision:
  - PV-01
goals:
  - PG-01
persona:
  - agent_builder
system: Social posts
---


# Real-run posts

## Problem {#problem}

A developer builds daily with Claude Code, Codex, or Cursor, and the agent drifts from intent once a session ends. The AI coding posts they read teach theory or prompt tips with no real run, so they never see a method work before adopting it.

## Benefit hypothesis {#benefit_hypothesis}

We believe more developers will follow Nonthawit on X and LinkedIn if a Developer attains a repeatable real run with Real-run posts.

## Success measures {#success_measures}

- Developers follow Nonthawit on X and LinkedIn — the target and date of [PG-01](../../GOAL.md#long-term-goals), counted by [Followers](../../../measurements/followers/MEASUREMENT.md)

## Current alternatives {#current_alternatives}

- Prompting the agent from chat with no written spec — a real-run post shows the spec the agent built from and the result
- Reading AI coding content that teaches theory or prompt tips — a real-run post shows the command and its real output

## Feature flow {#flow}

```mermaid
flowchart LR
  Run["Real run"] --> Draft["Draft post"] --> Links["Claims linked"] --> Publish["Publish on X and LinkedIn"] --> Follow["Developer follows"]
```

## Out-of-scope {#out_of_scope}

- A step-by-step walkthrough of one run — Monthly blog walkthrough
- Paid promotion of a post — not planned, per the project's [Out-of-scope](../../PROJECT.md#out-of-scope)

==> real_run_posts/follow_real_run (user_story) · prds/features/f01_real_run_posts/us01_follow_real_run/USER_STORY.md <==
---
approved: "5b3bcdb34f0a"
vision:
  - PV-01
goals:
  - PG-01
persona:
  - agent_builder
---


# Developer follows a real run in a post

## Use Case {#use_case}

- **As a** Developer who uses Claude Code, Codex, or Cursor
- **I want to** follow a real run in a post on X or LinkedIn
- **so that** I see spec-driven development work before I adopt it

## Acceptance Criteria {#acceptance_criteria}

### Scenario 1 — [happy] a week of posts on both channels

- **Given** a calendar week of posting on X and LinkedIn
- **When** the week ends
- **Then** the Developer finds an English real-run post from that week on each of X and LinkedIn
- **And** a separate Thai post of the same run sits beside it on each channel

### Scenario 2 — [happy] the post shows the run

- **Given** a real run of Specstone
- **When** its post is published
- **Then** the Developer sees at least one command with its unedited output from the run

### Scenario 3 — [edge] the run failed

- **Given** the run in a post failed
- **When** the post is published
- **Then** the Developer sees the failure and the step that fixed it
- **But** never a rerun that hides the failure

### Scenario 4 — [error] a claim with no backing link

- **Given** a draft post holds a claim about Specstone with no backing link
- **When** the Owner goes to publish it
- **Then** the post stays unpublished until the link is added or the claim is cut, per [NFR-Sa01](../../../GNFR.md#safety)

### Scenario 5 — [edge] the failed run has no fix yet

- **Given** the run for a post failed and no fix is found yet
- **When** the Owner goes to publish the post
- **Then** the post is held until a fix is found
- **And** that week counts only through another real-run post whose run worked or was fixed

==> real_run_posts/follow_real_run/weekly_real_run_posts (fr) · prds/features/f01_real_run_posts/us01_follow_real_run/fr01_weekly_real_run_posts.md <==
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

## Statement {#statement}

The brand shall publish ≥ 1 English post and ≥ 1 separate Thai post of one real run on X and on LinkedIn each week.

## Edge cases {#edge_cases}

1. E01 — a draft post holds a claim about Specstone with no backing link → the post is not published. It stays unpublished until the link is added or the claim is cut, per [NFR-Sa01](../../../GNFR.md#safety).
2. E02 — the week's run failed and no fix is found yet → its held post does not count. The week counts only through another real-run post whose run worked or was fixed.

## Rationale {#rationale}

Posts in English and Thai reach developers in Thailand and Southeast Asia, the reach the [positioning](../../../../specs/marketing/POSITIONING.md#unique-attributes) names. The backing-link rule is owned by [NFR-Sa01](../../../GNFR.md#safety).

## Verification {#verification}

- **Pass criteria:** each edge case holds.
  - Every calendar week shows, on each of X and LinkedIn, ≥ 1 published English real-run post and ≥ 1 separate Thai post of the same run.
- **Level:** end to end, per calendar week

==> real_run_posts/follow_real_run/run_output_in_post (fr) · prds/features/f01_real_run_posts/us01_follow_real_run/fr02_run_output_in_post.md <==
---
approved: "010bc322ec5f"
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

## Statement {#statement}

The brand shall show ≥ 1 command with its unedited output from the run in each published real-run post.

## Edge cases {#edge_cases}

1. E01 — the run in the post failed → the post shows the failure and the step that fixed it, never a rerun that hides the failure.
2. E02 — the run failed and no fix is found yet → the post is held until a fix is found.

## Rationale {#rationale}

A reader can repeat the run on their own project only from the real command and output, the value the [positioning](../../../../specs/marketing/POSITIONING.md#value) names.

## Verification {#verification}

- **Pass criteria:** each edge case holds.
  - Every published real-run post shows ≥ 1 command with its unedited output from the run.
- **Level:** end to end, per published post
==> bundle: 4 docs, 1579 tokens <==
- real_run_posts (feature)
- real_run_posts/follow_real_run (user_story)
- real_run_posts/follow_real_run/weekly_real_run_posts (fr)
- real_run_posts/follow_real_run/run_output_in_post (fr)
