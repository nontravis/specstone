---
approved: "19575949ae7f"
vision:
  - PV-01
goals:
  - PG-01
---

# Sign in to an account

## Use Case

- **As a** User who has an account
- **I want to** sign in with my email address and password
- **so that** I reach my own tasks from any browser

## Rules

- **BR-01** — A failed sign-in for an unknown email, a wrong password, or a locked account gets one reply, with the same status and response time.
- **BR-02** — Failed sign-ins lock an account, and a completed password reset ends the lock, per [NFR-Sec04](../../../GNFR.md#security).
- **BR-03** — Each successful sign-in starts a new session and ends the session the browser held before.
- **BR-04** — A session ends after 30 days with no request, or once it is 90 days old, whichever comes first.

## Acceptance Criteria

### Scenario 1 — [happy] right email and password

- **Given** a User with an account
- **When** they sign in with the right email address and password
- **Then** they are signed in
- **And** the Today list opens

### Scenario 2 — [error] wrong password or unknown email (BR-01)

- **Given** a visitor at sign-in
- **When** they sign in with a wrong password, or with an email address that has no account
- **Then** Tidy says the email or password is wrong, with the same status and response time for both

### Scenario 3 — [error] locked account (BR-02)

- **Given** an account with 10 failed sign-ins in the last 15 minutes
- **When** its User signs in with the right password
- **Then** Tidy refuses with the same reply as a wrong password

### Scenario 4 — [edge] reset ends the lock (BR-02)

- **Given** a locked account
- **When** its User completes a password reset
- **Then** sign-in works again at once

### Scenario 5 — [edge] repeat sign-in on one browser (BR-03)

- **Given** a browser that holds a session
- **When** the User signs in again on that browser
- **Then** a new session starts
- **But** the old session opens no task

### Scenario 6 — [edge] idle or old session (BR-04)

- **Given** a session with no request for 30 days, or one that is 90 days old
- **When** the User opens Tidy
- **Then** Tidy asks them to sign in again
