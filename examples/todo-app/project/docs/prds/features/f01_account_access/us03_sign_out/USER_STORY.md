---
approved: "2f2ce9c5e26a"
vision:
  - PV-01
goals:
  - PG-01
---

# Sign out of an account

## Use Case

- **As a** User who is signed in
- **I want to** sign out
- **so that** nobody else on this browser reaches my tasks

## Acceptance Criteria

### Scenario 1 — [happy] sign out from any signed-in screen

- **Given** a signed-in User
- **When** they sign out
- **Then** Tidy ends their session on the server
- **And** Tidy asks them to sign in

### Scenario 2 — [edge] ended session is used again

- **Given** a User who signed out on this browser
- **When** someone on that browser goes back to a task page
- **Then** Tidy shows no task and asks them to sign in

Error cases: N/A — sign-out takes no input that can be wrong.
