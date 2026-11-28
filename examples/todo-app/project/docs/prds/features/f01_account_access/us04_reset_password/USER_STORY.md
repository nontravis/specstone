---
approved: "3e32b5723aef"
vision:
  - PV-01
goals:
  - PG-01
---

# Reset a forgotten password

## Use Case

- **As a** User who forgot their password
- **I want to** set a new password through a link sent to my email address
- **so that** I get back to my tasks without anyone's help

## Rules

- **BR-01** — A reset request gets the same reply in the same response time, whether or not an account exists for the email address.
- **BR-02** — A reset link is random, tied to one account, single use, and valid for 60 minutes.
- **BR-03** — Once an account has had 3 reset emails within the last hour, a further request gets the same reply and sends no email.
- **BR-04** — A new password meets the sign-up password rules; setting it ends every session of the account and signs the User in on this browser.
- **BR-05** — A completed reset emails the account a notice with no password in it, saying to reset again and reply if the change was not theirs.
- **BR-06** — A used, expired, or unknown reset link offers to send a new one.
- **BR-07** — Neither sign-up, sign-in, nor a reset asks a security question or shows a password hint.

## Acceptance Criteria

### Scenario 1 — [happy] reset requested for an account

- **Given** an account for mai@example.com
- **When** a reset is requested for mai@example.com
- **Then** Tidy says that if an account exists, a reset link was sent
- **And** mai@example.com receives a reset link

### Scenario 2 — [edge] no account or too many requests (BR-01)

- **Given** no account for the address, or an account with 3 reset emails in the last hour
- **When** a reset is requested for that address
- **Then** Tidy gives the same reply in the same response time
- **But** no email is sent

### Scenario 3 — [happy] new password through a valid link (BR-04)

- **Given** a User with a valid reset link and sessions on two browsers
- **When** they set a new 20-character password through the link
- **Then** both earlier sessions end
- **And** they are signed in on this browser and the Today list opens

### Scenario 4 — [happy] reset notice (BR-05)

- **Given** a User who just completed a reset
- **When** they open their email
- **Then** they find a notice with no password in it, saying to reset again and reply if the change was not theirs

### Scenario 5 — [error] used, expired, or unknown link (BR-06)

- **Given** a reset link that was used, has expired, or is unknown
- **When** the User opens it
- **Then** Tidy says the link does not work and offers to send a new one

### Scenario 6 — [error] new password too short (BR-04)

- **Given** a User with a valid reset link
- **When** they choose a 10-character password
- **Then** Tidy refuses it and states the allowed length
