---
approved: "a39bfb254732"
vision:
  - PV-01
goals:
  - PG-01
---

# Mark a task done or not done

## Use Case

- **As a** User who is signed in
- **I want to** mark a task done, or not done again
- **so that** my list shows what is left today

## Acceptance Criteria

### Scenario 1 — [happy] mark a task done

- **Given** a not-done task on the Today list
- **When** the User marks it done
- **Then** the task is done and moves to the "Done today" group

### Scenario 2 — [happy] mark a done task not done

- **Given** a task in the list's done group
- **When** the User marks it not done
- **Then** the task is not done and returns to its place in the list

### Scenario 3 — [error] mark done fails to save

- **Given** a User whose connection has dropped
- **When** they mark a task done
- **Then** the task returns to not done
- **And** Tidy says it could not save, per [Add a task](../us03_add_task/USER_STORY.md#rules) BR-04
