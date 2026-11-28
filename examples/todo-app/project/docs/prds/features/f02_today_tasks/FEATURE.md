---
approved: "fa5d86a6af45"
summary: A User sees today's tasks on one calm list and keeps them done.
vision:
  - PV-01
goals:
  - PG-01
system: Tidy web app
depends_on:
  - account_access
patterns:
  - crud
---

# Today's tasks

## Problem

A person keeps a planner app that shows every project, tag, and reminder on one busy screen. The two tasks due today sit below a dozen others, so they scroll past one and miss it.

## Benefit hypothesis

We believe a User finishes more of today's tasks if they see only those tasks on one calm list with Today's tasks.

## Success measures

- New users add a first task from the Today list — median time within the [PG-01](../../GOAL.md#short-term-goals) metric by the first release
- First-time users add, edit, complete, and delete a task unaided — the [NFR-O01](../../GNFR.md#operability) target by the first release

## Current alternatives

- A busy planner app — Today's tasks shows only the tasks due today or overdue, and nothing else competes with them.
- A paper list — Today's tasks keeps an unfinished task in view the next day and works in every browser.

## Feature flow

```mermaid
flowchart LR
  Open["Open Tidy"] --> Today["Today list"]
  Today --> Add["Add a task"]
  Today --> Done["Mark a task done"]
  Today --> Edit["Edit a task"]
  Today --> Delete["Delete a task"]
  Today --> All["All tasks list"]
  All --> Today
```

## Out-of-scope

- Manual task reordering — not planned
- Task notes or tags — not planned
- `crud/stale_version` — one person edits their own tasks; the last write wins
- `crud/delete_with_children` — a task has no child records
