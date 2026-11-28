---
approved: "7bf6af8f21fd"
traced_from:
  - S1
  - S2
  - S3
  - S6
verify_method: test
confirmed:
  - S1 177038e40911
  - S2 2d83ff8ae2a9
  - S3 00e9397caaab
  - S6 7a1ad700f981
---

# Today list contents

## Statement

The Tidy web app shall show on the Today list 100 % of the account's not-done tasks due today or earlier, then the tasks done today.

## Input / Output

**Output**

| Field | Notes |
|---|---|
| Not-done tasks | Overdue ones first by due date, oldest first; then tasks due today by creation time, oldest first |
| Done today group | Titled "Done today"; the tasks marked done today, most recently done first |
| Empty reply | "Nothing for today." |

## Edge cases

1. E01 — the list holds no task → the empty reply shows, and the add field stays focused.
2. E02 — the browser's local date differs from the server's → the browser's local date counts as today.

## Rationale

The list holds only overdue and due-today tasks, so other content never buries them.

## Verification

- **Pass criteria:** each edge case holds.
  - A task due tomorrow is absent from the Today list.
- **Level:** end to end
