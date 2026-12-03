---
approved: "2bc99e4a9847"
summary: A monthly blog walkthrough lets developers repeat one real run step by step.
vision:
  - PV-01
goals:
  - PG-01
persona:
  - agent_builder
  - team_lead
system: Blog
---

# Monthly blog walkthrough

## Problem

A [developer](../../personas/agent_builder/PERSONA.md) sees a short real-run post but cannot repeat the run on their own project from a few lines. AI coding content that teaches theory or prompt tips gives them no step-by-step run to follow.

## Benefit hypothesis

We believe more developers will follow Nonthawit if a Developer attains a run they repeat step by step with the Monthly blog walkthrough.

## Success measures

- Developers follow Nonthawit on X and LinkedIn — the target and date of [PG-01](../../GOAL.md#long-term-goals), counted by [Followers](../../../measurements/followers/MEASUREMENT.md)

## Current alternatives

- Reading AI coding content that teaches theory or prompt tips — a walkthrough shows each step's command and output
- Prompting the agent from chat with no written spec — a walkthrough shows the spec-driven run from start to end

## Feature flow

```mermaid
flowchart LR
  Run["Real run"] --> Steps["Write each step with its command and output"] --> Release["Name the release used"] --> Publish["Publish on the blog"] --> Repeat["Developer repeats the run"]
```

## Out-of-scope

- A short post of one run — Real-run posts
- A walkthrough in Thai — not planned
