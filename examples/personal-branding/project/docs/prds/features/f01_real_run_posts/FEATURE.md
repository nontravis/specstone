---
approved: "87917c36f33c"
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

## Problem

A [developer](../../personas/agent_builder/PERSONA.md) builds daily with Claude Code, Codex, or Cursor, and the agent drifts from intent once a session ends. The AI coding posts they read teach theory or prompt tips with no real run, so they never see a method work before adopting it.

## Benefit hypothesis

We believe more developers will follow Nonthawit on X and LinkedIn if a Developer attains a repeatable real run with Real-run posts.

## Success measures

- Developers follow Nonthawit on X and LinkedIn — the target and date of [PG-01](../../GOAL.md#long-term-goals), counted by [Followers](../../../measurements/followers/MEASUREMENT.md)

## Current alternatives

- Prompting the agent from chat with no written spec — a real-run post shows the spec the agent built from and the result
- Reading AI coding content that teaches theory or prompt tips — a real-run post shows the command and its real output

## Feature flow

```mermaid
flowchart LR
  Run["Real run"] --> Draft["Draft post"] --> Links["Claims linked"] --> Publish["Publish on X and LinkedIn"] --> Follow["Developer follows"]
```

## Out-of-scope

- A step-by-step walkthrough of one run — Monthly blog walkthrough
- Paid promotion of a post — not planned, per the project's [Out-of-scope](../../PROJECT.md#out-of-scope)
