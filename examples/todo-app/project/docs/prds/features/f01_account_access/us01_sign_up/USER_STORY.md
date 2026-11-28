---
approved: "26f2ce9f3dd4"
vision:
  - PV-01
goals:
  - PG-01
---

# Sign up for an account

## Use Case

- **As a** User who has no account
- **I want to** sign up with only an email address and a password
- **so that** I can add my first task at once

## Rules

- **BR-01** — A signed-out visitor who opens Tidy is offered sign-up first, with a way to sign in instead.
- **BR-02** — Sign-up takes only an email address and a password, and the new account works at once with no verification step.
- **BR-03** — A chosen password has 15 to 128 characters, where spaces and any Unicode characters count, and the whole password is checked.
- **BR-04** — A chosen password on Tidy's list of common and breached passwords is refused, and the reply says why.
- **BR-05** — While a password is typed, sign-up shows how many more characters reach the minimum, and it demands no mix of character types.
- **BR-06** — An email address that already has an account, compared trimmed and case-insensitive, is refused with a pointer to sign-in and password reset.

## Acceptance Criteria

### Scenario 1 — [happy] new email and a long password (BR-02)

- **Given** a visitor with no account
- **When** they sign up with a new email address and a 20-character password that is not on the list
- **Then** their account is created and they are signed in
- **And** the Today list opens, ready for a first task

### Scenario 2 — [happy] signed-out visitor opens Tidy (BR-01)

- **Given** a signed-out visitor
- **When** they open Tidy
- **Then** sign-up shows first
- **And** a way to sign in instead is offered

### Scenario 3 — [edge] password still short while typing (BR-05)

- **Given** a visitor signing up
- **When** they have typed a 10-character password
- **Then** sign-up shows that 5 more characters are needed

### Scenario 4 — [error] password outside the allowed length (BR-03)

- **Given** a visitor signing up
- **When** they choose a 14-character password
- **Then** sign-up refuses it and states the allowed length

### Scenario 5 — [error] common password (BR-04)

- **Given** a visitor signing up
- **When** they choose a password on Tidy's list of common and breached passwords
- **Then** sign-up refuses it and says the password is too common

### Scenario 6 — [error] email already has an account (BR-06)

- **Given** an account exists for mai@example.com
- **When** a visitor signs up with " Mai@Example.com "
- **Then** sign-up refuses it and says an account with this email already exists
- **And** it points them to sign-in or password reset
