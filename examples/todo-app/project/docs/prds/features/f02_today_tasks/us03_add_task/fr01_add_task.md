---
approved: "3f4630aeb9da"
traced_from:
  - S1
  - S2
  - S3
  - S4
verify_method: test
confirmed:
  - S1 b99aefbf49a7
  - S2 9c8387a57098
  - S3 60b8a6144dbe
  - S4 654a1f95b28c
---

# Add a task from a list

## Statement

The Tidy web app shall add a task from a title of 1 to 200 characters, once trimmed, when the User presses Enter or "Add".

## Input / Output

**Input**

| Field | Required | Notes |
|---|---|---|
| Title | yes | 1 to 200 characters once trimmed |
| Due date | no | Default: today on the Today list; none on the All tasks list |

**Output**

| Field | Notes |
|---|---|
| Add field | At the top of each list; after an add it clears and stays focused |

## Edge cases

1. E01 — the title is empty once trimmed → no task is added, and nothing is saved.
2. E02 — the title reaches 200 characters → the field takes no more, and the API refuses a longer title.

## Rationale

Each list's default due date matches what the list shows, so a new task stays on the list it was added from.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** end to end
