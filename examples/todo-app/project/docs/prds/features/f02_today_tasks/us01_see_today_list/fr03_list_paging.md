---
approved: "5932e2bec89c"
traced_from:
  - S4
verify_method: test
confirmed:
  - S4 fe8a917845e4
---

# List paging

## Statement

The Tidy web app shall show at most 50 tasks of a list at first, and 50 more each time the User picks "Show more".

## Input / Output

**Input**

| Field | Required | Notes |
|---|---|---|
| Page size | no | Tasks per page the API returns; default 50, at most 100 |
| Next-page token | no | Opaque; the previous page gives it; absent means the first page |

**Output**

| Field | Notes |
|---|---|
| Page | Up to the page size of tasks, and a next-page token while more remain |
| Show more | A button shown while the list holds more tasks than it shows |

## Edge cases

1. E01 — the page size is over 100 → the API lowers it to 100.
2. E02 — the page size is negative → the API refuses the request and returns no page.
3. E03 — the list holds 50 tasks or fewer → no "Show more" button shows.
4. E04 — the list has a done group → the shown tasks follow the list's order, so done tasks show only after every not-done task.

## Rationale

The Today list and the All tasks list share this rule, so one FR owns it for both.

## Verification

- **Pass criteria:** each edge case holds.
- **Level:** integration
