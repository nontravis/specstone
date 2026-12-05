---
approved: "702f92555549"
vision:
- PV-01
---

# See expiring items

## Use Case

- **As a** Cook
- **I want to** see the items that expire soon
- **so that** I use them before their date

## Acceptance Criteria

### Scenario 1 — [happy] items in the alert window

- **Given** two items that expire within the alert window
- **When** the Cook runs the tool
- **Then** the tool lists both items, the soonest first

### Scenario 2 — [error] an unreadable item file

- **Given** an item file with a broken line
- **When** the Cook runs the tool
- **Then** the tool names the line and lists nothing

### Scenario 3 — [edge] a new install

- **Given** a new install and an item that expires in 4 days
- **When** the Cook runs the tool
- **Then** the tool prints `Nothing expires soon.`
