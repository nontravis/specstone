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

## Use Case

- **As a** Developer who uses Claude Code, Codex, or Cursor
- **I want to** follow a real run in a post on X or LinkedIn
- **so that** I see spec-driven development work before I adopt it

## Acceptance Criteria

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
