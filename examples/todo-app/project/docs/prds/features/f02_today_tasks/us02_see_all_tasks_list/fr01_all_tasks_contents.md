---
approved: "15eb04160d1a"
traced_from:
  - S1
  - S2
verify_method: test
confirmed:
  - S1 1a17c2eb93dd
  - S2 de3ce543a4d5
---

# All tasks list contents

## Statement

The Tidy web app shall show on the All tasks list 100 % of the account's tasks, with not-done tasks above a "Done" group.

## Input / Output

**Output**

| Field | Notes |
|---|---|
| Not-done tasks | Dated ones first by due date, oldest first; then undated ones by creation time, oldest first |
| Done group | Titled "Done"; every done task, most recently done first |

## Edge cases

1. E01 — the list holds more than 50 tasks → it pages per [List paging](../us01_see_today_list/fr03_list_paging.md).

## Rationale

The All tasks list holds every task, so the Today list can stay short.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** end to end
