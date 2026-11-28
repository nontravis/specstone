---
approved: "1c972407ba44"
vision:
  - PV-01
goals:
  - PG-03
persona:
  - team_lead
---

# Team lead books a workshop

## Use Case

- **As a** Team lead who leads a dev team adopting AI coding agents
- **I want to** book the half-day workshop for my team
- **so that** my team learns to build from one shared written spec

## Acceptance Criteria

### Scenario 1 — [happy] the inquiry gets a workshop offer

- **Given** a Team lead sends a workshop inquiry
- **When** the reply arrives, within the bound of [NFR-P01](../../../GNFR.md#performance)
- **Then** the Team lead reads the workshop outline, at least two date options, the online or on-site choice, and a quote

### Scenario 2 — [happy] the Team lead confirms a date

- **Given** a Team lead who received a workshop offer
- **When** the Team lead confirms a date in writing
- **Then** the booking counts once in [Workshop bookings](../../../../measurements/workshop_bookings/MEASUREMENT.md)

### Scenario 3 — [error] the team uses none of the three agents

- **Given** a team that uses none of Claude Code, Codex, or Cursor
- **When** the reply to its workshop inquiry arrives
- **Then** the Team lead reads that the workshop runs on one of those three
- **And** the reply asks whether the team can use one
