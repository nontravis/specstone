---
approved: "08771ecfb552"
summary: A User gets a private account and signs in from any browser.
vision:
  - PV-01
goals:
  - PG-01
system: Tidy web app
patterns:
  - signup
---

# Account access

## Problem

A person opens a new task app on their phone to note three things for today. The app first asks them to confirm an email, pick a user name, and fill in a profile. By the time they can type a task, the moment has passed, and the tasks stay in their head.

## Benefit hypothesis

We believe a User adds a first task on the first visit if they get an account from an email and password with Account access.

## Success measures

- New users go from first open to a first added task — median time within the [PG-01](../../GOAL.md#short-term-goals) metric by the first release

## Current alternatives

- Task apps that demand email verification first — Account access asks only for an email and a password, then opens the Today list.
- A notes app on one device — Account access lets the same person reach the same tasks from any desktop or phone browser.

## Feature flow

```mermaid
flowchart LR
  Visitor --> SignUp["Sign up"]
  Visitor --> SignIn["Sign in"]
  SignIn --> Reset["Reset password"]
  SignUp --> Today["Today list"]
  SignIn --> Today
  Reset --> Today
  Today --> SignOut["Sign out"]
  SignOut --> SignIn
```

## Out-of-scope

- Changing the email address or password while signed in — not planned
- Account deletion — not planned
- `signup/second_factor` — no second factor in the first release
- `signup/reset_keeps_second_factor` — no second factor in the first release
- `signup/more_than_one_factor` — no second factor in the first release
- `signup/view_and_end_sessions` — one person per account, and a reset ends every session
- `signup/verified_email` — a verification step would block the first task; a reset proves the address later
- `signup/sign_up_no_enumeration` — sign-up says the address is in use, since an email step would block the first task
- `signup/activation_code` — Tidy makes no activation code or first password
- `signup/own_user_name` — the email address is the only sign-in name
- `signup/recovery_code` — email reset is the one recovery path
- `signup/notification_addresses` — email reset is the one recovery path
