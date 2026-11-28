---
approved: "fcfbb66d3bfc"
vision:
  - PV-01
goals:
  - PG-01
---

# Add a task

## Use Case

- **As a** User who is signed in
- **I want to** add a task with a title and, if I like, a due date
- **so that** it shows on the right list without extra steps

## Rules

- **BR-01** — A task added from the Today list with no date picked is due today; one added from the All tasks list has no due date.
- **BR-02** — A title that is empty once trimmed adds no task, and a title holds at most 200 characters.
- **BR-03** — An add sent again after a lost reply creates no second task.
- **BR-04** — A task change that fails to save is undone on screen, and Tidy says it could not save.

## Acceptance Criteria

### Scenario 1 — [happy] add from the Today list (BR-01)

- **Given** a User on the Today list
- **When** they add "Buy milk" with no date picked
- **Then** "Buy milk" shows on the Today list, due today
- **And** they can type the next task at once

### Scenario 2 — [happy] add from the All tasks list (BR-01)

- **Given** a User on the All tasks list
- **When** they add "Plan trip" with no date picked
- **Then** "Plan trip" shows on the All tasks list with no due date

### Scenario 3 — [error] blank title (BR-02)

- **Given** a User adding a task
- **When** they add a title of three spaces
- **Then** no task is added

### Scenario 4 — [error] title past 200 characters (BR-02)

- **Given** a User who typed a 200-character title
- **When** they type one more character
- **Then** the title takes no more characters

### Scenario 5 — [edge] add sent again after a lost reply (BR-03)

- **Given** an add whose reply never reached the browser
- **When** the add is sent again
- **Then** the account holds one copy of the task

### Scenario 6 — [error] change fails to save (BR-04)

- **Given** a User whose connection has dropped
- **When** they add a task
- **Then** the task leaves the list again
- **And** Tidy says it could not save and to check the connection
