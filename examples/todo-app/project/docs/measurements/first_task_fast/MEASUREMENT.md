---
approved: "48f8dc82be51"
---

# First task fast

[First task fast](../../prds/GOAL.md#pg-01--first-task-fast)

## Scope

- Time from a new user's first open of Tidy to their first added task, in production.
- Every new account created in the measured week.

## Method

1. Log the time of the first page load for each new account.
2. Log the time of that account's first task creation.
3. Take the difference per account for the week's new accounts.
4. Report the median in seconds.

## Results

Newest first. Met: median time from first open to first added task ≤ 30 seconds.

| Date | Version | Run | Median seconds | Met |
|---|---|---|---|---|

## Open causes

N/A
