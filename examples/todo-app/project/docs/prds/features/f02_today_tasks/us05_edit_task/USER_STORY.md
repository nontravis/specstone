---
approved: "972afbfb48f3"
vision:
  - PV-01
goals:
  - PG-01
---

# Edit a task

## Use Case

- **As a** User who is signed in
- **I want to** change a task's title or due date
- **so that** the task stays right when plans change

## Rules

- **BR-01** — An edit changes a task's title or due date alone; marking done or not done is its own action.
- **BR-02** — An edit that leaves the title empty keeps the old title.

## Acceptance Criteria

### Scenario 1 — [happy] change the title (BR-01)

- **Given** a task "Buy milk"
- **When** the User changes its title to "Buy oat milk" and saves
- **Then** the task reads "Buy oat milk"

### Scenario 2 — [happy] move the due date to tomorrow (BR-01)

- **Given** a task due today on the Today list
- **When** the User changes its due date to tomorrow and saves
- **Then** the task leaves the Today list
- **And** it shows on the All tasks list with tomorrow's date

### Scenario 3 — [edge] cancel an edit

- **Given** a User editing a task's title
- **When** they cancel the edit
- **Then** the task keeps its title and due date

### Scenario 4 — [edge] empty title (BR-02)

- **Given** a User editing the task "Buy milk"
- **When** they clear the title and save
- **Then** the task still reads "Buy milk"

### Scenario 5 — [error] task of another account

- **Given** a task that belongs to another account
- **When** a request edits it
- **Then** Tidy answers that the task is not found, per [NFR-Sec01](../../../GNFR.md#security)
