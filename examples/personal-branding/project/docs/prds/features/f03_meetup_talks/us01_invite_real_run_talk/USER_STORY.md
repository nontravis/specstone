---
approved: "96499c2e8457"
vision:
  - PV-01
goals:
  - PG-02
persona:
  - meetup_organizer
---

# Meetup organizer invites a real-run talk

## Use Case

- **As a** Meetup organizer
- **I want to** invite a talk that shows a real Specstone run
- **so that** my audience sees a live demo it can repeat

## Acceptance Criteria

### Scenario 1 — [happy] the inquiry gets a talk offer

- **Given** a Meetup organizer sends a talk inquiry for a date
- **When** the reply arrives, within the bound of [NFR-P01](../../../GNFR.md#performance)
- **Then** the organizer reads a talk title, a one-paragraph abstract, a 30-minute length, and a yes or no for the date asked

### Scenario 2 — [edge] the date does not suit

- **Given** a talk inquiry asks for a date that does not suit Nonthawit
- **When** the reply arrives
- **Then** the organizer reads at least two other dates on offer

### Scenario 3 — [error] the inquiry asks for a podcast or another topic

- **Given** a talk inquiry asks for a podcast or a topic outside spec-driven development with AI coding agents
- **When** the reply arrives
- **Then** the organizer reads that the request is declined

### Scenario 4 — [happy] the talk shows a live run

- **Given** a talk the organizer booked
- **When** the talk is given
- **Then** the audience sees a live Specstone run
- **And** the talk's slides end with a link to the repository
