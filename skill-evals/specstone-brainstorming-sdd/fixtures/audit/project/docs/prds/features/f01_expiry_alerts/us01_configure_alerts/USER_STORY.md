---
draft: true
approved: "9b4dcd8b5b4e"
vision:
- PV-01
---

# Configure alerts

## Use Case

- **As a** Cook
- **I want to** set how many days ahead the tool warns me
- **so that** the list fits how soon I use food

## Rules

- **BR-01** — The settings file holds the expiry days, the unit, and the reminder hour, and nothing else.
- **BR-02** — A missing settings file gives the defaults.

## Acceptance Criteria

### Scenario 1 — [happy] the Cook sets the expiry days (BR-01)

- **Given** a settings file with expiry days 5 and unit days
- **When** the Cook runs the tool
- **Then** the tool lists the items due within 5 days

### Scenario 2 — [error] an unknown key (BR-01)

- **Given** a settings file with a key `colour`
- **When** the Cook runs the tool
- **Then** the tool refuses the file and names the key

### Scenario 3 — [edge] no settings file (BR-02)

- **Given** no settings file
- **When** the Cook runs the tool
- **Then** the tool uses the defaults
