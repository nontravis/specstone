---
approved: "c9a4823913fd"
vision:
  - PV-01
goals:
  - PG-01
---

# Delete a task

## Use Case

- **As a** User who is signed in
- **I want to** delete a task, with a moment to undo it
- **so that** my lists hold only tasks I still mean to do

## Rules

- **BR-01** — A deleted task can be restored with Undo for 5 seconds; after that the delete stays.
- **BR-02** — A deleted task leaves every list at once, and Tidy purges it within 24 hours; only Undo restores it.

## Acceptance Criteria

### Scenario 1 — [happy] delete a task (BR-01)

- **Given** a task "Buy milk"
- **When** the User deletes it
- **Then** its place says the task was deleted, with Undo, for 5 seconds
- **And** after 5 seconds the task leaves the list

### Scenario 2 — [happy] undo a delete (BR-01)

- **Given** a task deleted 2 seconds ago
- **When** the User picks Undo
- **Then** the task returns to its place

### Scenario 3 — [edge] deleted task on the other list (BR-02)

- **Given** a task deleted from the Today list
- **When** the User opens the All tasks list
- **Then** the task is not there

### Scenario 4 — [error] delete fails to save

- **Given** a User whose connection has dropped
- **When** they delete a task
- **Then** the task returns to its place
- **And** Tidy says it could not save, per [Add a task](../us03_add_task/USER_STORY.md#rules) BR-04
