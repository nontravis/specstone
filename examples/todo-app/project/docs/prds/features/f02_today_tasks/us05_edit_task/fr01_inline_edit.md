---
approved: "1a5f7f2ae757"
traced_from:
  - S1
  - S2
  - S3
  - S4
verify_method: test
confirmed:
  - S1 8d4a826bf654
  - S2 ccf206cba465
  - S3 dc10a0f0eea7
  - S4 3209752aaa54
---

# Inline task edit

## Statement

The Tidy web app shall turn a task's title into an editable field, with its due date control, when the User activates the title.

## Input / Output

**Input**

| Field | Required | Notes |
|---|---|---|
| Enter | no | Saves the edit |
| Escape | no | Cancels the edit; the task keeps its title and due date |

## Edge cases

1. E01 — the User saves an empty title → the task keeps its old title.
2. E02 — the title reaches 200 characters → the field takes no more, and the API refuses a longer title, as in [Add a task from a list](../us03_add_task/fr01_add_task.md).

## Rationale

Editing in place keeps the User on the list, with no second screen.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** end to end
