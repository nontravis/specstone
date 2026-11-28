---
approved: "1c1b6310f649"
vision:
  - PV-01
goals:
  - PG-01
---

# See the Today list

## Use Case

- **As a** User who is signed in
- **I want to** see my tasks due today or overdue on one list
- **so that** I act on what matters today and nothing else

## Rules

- **BR-01** — "Today" is the User's local calendar date in the browser, for every list, label, and default in Tidy.
- **BR-02** — A signed-in User who opens Tidy sees the Today list first, and can switch between it and the All tasks list.
- **BR-03** — The Today list holds the not-done tasks due today or earlier. Overdue ones come first by due date, then today's by creation time, each oldest first.
- **BR-04** — Below them, a "Done today" group holds the tasks marked done today, most recently done first.
- **BR-05** — A list of more than 50 tasks shows the first 50, and the User can load 50 more at a time.
- **BR-06** — A due date reads "Today" for today, "Overdue" plus the date for earlier, the date alone for later, and nothing when absent. A done task never reads "Overdue".

## Acceptance Criteria

### Scenario 1 — [happy] overdue and due-today tasks (BR-03)

- **Given** today is 12 Jan, and a User has tasks due 10 Jan, 12 Jan, and 13 Jan
- **When** they open Tidy
- **Then** the Today list shows the 10 Jan task, then the 12 Jan task
- **But** the 13 Jan task is not on it

### Scenario 2 — [happy] task done today (BR-04)

- **Given** a User marked a task done today
- **When** they look at the Today list
- **Then** the task shows in the "Done today" group, below the not-done tasks

### Scenario 3 — [edge] nothing due today

- **Given** a User with no task due today or earlier and none done today
- **When** they open the Today list
- **Then** Tidy says there is nothing for today
- **And** they can add a task at once

### Scenario 4 — [edge] more than 50 tasks (BR-05)

- **Given** a User with 60 tasks on the Today list
- **When** they open it
- **Then** they see the first 50 tasks
- **And** they can load the other 10

### Scenario 5 — [edge] due date labels (BR-06)

- **Given** today is 12 Jan
- **When** the User looks at tasks due 10 Jan, 12 Jan, and 20 Jan
- **Then** they read "Overdue · 10 Jan", "Today", and "20 Jan"

### Scenario 6 — [edge] local date differs from the server's (BR-01)

- **Given** the browser's local date is 12 Jan while the server's date is 13 Jan
- **When** the User opens the Today list
- **Then** tasks due 12 Jan show as due today

Error cases: N/A — seeing a list takes no input that can be wrong.
