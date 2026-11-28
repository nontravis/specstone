---
approved: "2c6d6b3ebc38"
summary: Brings Developers who build with AI agents to start their next project with Specstone.
vision:
  - PV-01
goals:
  - PG-01
  - PG-02
system: Launch campaign
patterns:
  - product_launch
---

# Start the next project with Specstone

## Problem

A Developer builds a project with Claude Code, Codex, or Cursor. As the agent changes the code, what the product should do drifts. Nothing in the repository says which behavior is right.

## Benefit hypothesis

We believe more Developers will start new projects with Specstone if Developers attain a spec that outlasts the code with the launch campaign.

## Success measures

- Developers star the Specstone repository on GitHub — the target and date of [PG-01](../../GOAL.md#pg-01--new-github-stars)
- Developers start new projects with `specstone init` — the target and date of [PG-02](../../GOAL.md#pg-02--projects-started)

## Current alternatives

- The competitive alternatives of [Positioning](../../../specs/marketing/POSITIONING.md#competitive-alternatives) — the campaign shows Developers a spec that outlasts the code, on a new project of their own

## Feature flow

```mermaid
flowchart LR
  Post["Campaign post or demo video"] --> Readme["Specstone GitHub README"]
  Readme --> Install["Install Specstone"]
  Install --> Init["Run specstone init on a new project"]
  Init --> Survey["Answer the README survey"]
  Init --> First["Finish a first project"]
  First --> Star["Star and share the repository"]
```

## Out-of-scope

- The wording of each post, the video script, and the README survey question — not planned; the Owner writes them outside the docs
- Paid ads and any other paid media — not planned, per [Out-of-scope](../../PROJECT.md#out-of-scope)
- A campaign results doc — not planned before the end of campaign week 4
- Persona docs — not planned until persona research exists
- Competitor docs — not planned

## Appetite

The Owner time budget of [NFR-O01](../../GNFR.md#nfr-o01--owner-time-budget) sets the appetite.
