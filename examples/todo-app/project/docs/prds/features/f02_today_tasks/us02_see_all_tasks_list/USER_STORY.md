---
approved: "b28fc1262483"
vision:
  - PV-01
goals:
  - PG-01
---

# See the All tasks list

## Use Case

- **As a** User who is signed in
- **I want to** see every task I have, dated or not
- **so that** I can plan beyond today without crowding the Today list

## Rules

- **BR-01** — The All tasks list holds every not-done task: dated ones first by due date, oldest first, then undated ones by creation time, oldest first.
- **BR-02** — Below them, a "Done" group holds every done task, most recently done first.

## Acceptance Criteria

### Scenario 1 — [happy] dated and undated tasks (BR-01)

- **Given** a User with tasks due 10 Jan and 20 Jan, and one with no due date
- **When** they open the All tasks list
- **Then** they see the 10 Jan task, the 20 Jan task, then the undated task

### Scenario 2 — [happy] done tasks below (BR-02)

- **Given** a User who marked two tasks done, one yesterday and one today
- **When** they open the All tasks list
- **Then** both show in the "Done" group, below every not-done task
- **And** today's one shows first

### Scenario 3 — [edge] switch back to today

- **Given** a User on the All tasks list
- **When** they switch to the Today list
- **Then** only the tasks due today or earlier, and those done today, show

Error cases: N/A — seeing a list takes no input that can be wrong.
