---
approved: "9ac4a3934c62"
vision:
  - PV-01
goals:
  - PG-03
persona:
  - team_lead
---

# Team approves its first spec in the workshop

## Use Case

- **As a** Team lead who booked the workshop
- **I want to** have my team approve its first Specstone doc during the workshop
- **so that** the team leaves with one spec every member and every agent reads

## Acceptance Criteria

### Scenario 1 — [happy] the team approves a doc in its own repository

- **Given** a booked half-day workshop with the team
- **When** the workshop ends, 4 hours ± 30 minutes after it starts
- **Then** the team's own repository holds at least one Specstone doc the team approved during the workshop

### Scenario 2 — [error] Specstone cannot run on the team's repository

- **Given** the team cannot run Specstone on its own repository during the workshop
- **When** the workshop goes on
- **Then** the team runs Specstone on a new empty repository instead
- **And** that repository holds at least one Specstone doc the team approved when the workshop ends
