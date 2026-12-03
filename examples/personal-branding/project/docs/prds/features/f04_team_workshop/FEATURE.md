---
approved: "9c48e8fccc6a"
summary: A half-day workshop leaves a dev team with its first approved spec.
vision:
  - PV-01
goals:
  - PG-03
persona:
  - team_lead
system: Workshop
---

# Team workshop

## Problem

A [team lead](../../personas/team_lead/PERSONA.md)'s members each use a different AI coding agent, and the team's agent output stops matching what the team agreed. With no shared written spec that the whole team and every agent reads, each member prompts their own agent from chat.

## Benefit hypothesis

We believe more dev teams will book the workshop if a Team lead attains a team-approved spec on its own project with the Team workshop.

## Success measures

- Dev teams book the workshop with a confirmed date — the target and date of [PG-03](../../GOAL.md#long-term-goals), counted by [Workshop bookings](../../../measurements/workshop_bookings/MEASUREMENT.md)

## Current alternatives

- Each member prompts their own agent from chat with no written spec — the workshop leaves one spec every member and agent reads
- Keeping an instructions file or notes by hand, which an agent may skip — the workshop leaves a Specstone doc the team approved

## Feature flow

```mermaid
flowchart LR
  Inquiry["Team lead sends an inquiry"] --> Reply["Reply with outline, dates, format, and quote"] --> Confirm["Team lead confirms a date"] --> Workshop["Half-day workshop"] --> Spec["Team approves its first spec"]
```

## Out-of-scope

- A paid course — not planned, per the project's [Out-of-scope](../../PROJECT.md#out-of-scope)
