---
approved: "d6eb2d558f49"
summary: Real-run talks at developer meetups give organizers a live demo to repeat.
vision:
  - PV-01
goals:
  - PG-02
persona:
  - meetup_organizer
system: Meetup talks
---

# Meetup talks

## Problem

A [meetup organizer](../../personas/meetup_organizer/PERSONA.md) in Thailand or Southeast Asia must fill a speaker slot each event. A talk with no live demo leaves the audience nothing to repeat.

## Benefit hypothesis

We believe more developer meetups will invite Nonthawit if a Meetup organizer attains a live-run talk its audience repeats with Meetup talks.

## Success measures

- Developer meetups host Nonthawit's talks — the target and date of [PG-02](../../GOAL.md#long-term-goals), counted by [Meetup talks](../../../measurements/meetup_talks/MEASUREMENT.md)

## Current alternatives

- Inviting a speaker the organizer already knows — a real-run talk gives the audience a live run it can repeat
- Running the event with one talk fewer — a talk proposal arrives with a title, an abstract, and a real-run post to judge it by

## Feature flow

```mermaid
flowchart LR
  Propose["Owner proposes a talk"] --> Inquiry["Organizer sends an inquiry"] --> Reply["Reply with title, abstract, and date"] --> Talk["Talk with a live run"] --> Repo["Slides end with the repository link"]
```

## Out-of-scope

- A podcast appearance — not planned, per the project's [Out-of-scope](../../PROJECT.md#out-of-scope)
- A talk outside spec-driven development with AI coding agents — not planned
