---
approved: "e8fe035b61a9"
retired_ids:
  - NFR-Sa01
---

# Project-wide non-functional requirements

## Performance

### NFR-P01 — Task change response

- **Statement:** The Tidy web app shall show the result of any task change within 200 ms ± 50 ms at the 95th percentile.
- **Rationale:** A calm screen answers each tap at once; the app may show the change before the API confirms it.
- **Traced from:** PV-01
- **Verification:** test; p95 ≤ 250 ms over 100 scripted task changes on a mid-range phone profile; system
- **Owner:**
- **TBR:** none

### NFR-P02 — Today list load

- **Statement:** The Tidy web app shall render the Today list within 1.5 s ± 0.2 s at p95 on 4G, for up to 500 tasks.
- **Rationale:** The Today list is the first screen; a slow first screen breaks the first-task goal.
- **Traced from:** PG-01
- **Verification:** test; p95 ≤ 1.7 s in a throttled 4G browser run against a 500-task account; system
- **Owner:**
- **TBR:** none

## Security

### NFR-Sec01 — Account isolation

- **Statement:** The Tidy API shall return or change 0 tasks of another account in answer to any request.
- **Rationale:** Each account is private to one person; there is no sharing.
- **Traced from:** PV-01
- **Verification:** test; every task endpoint, called with a second account's session, returns not found and changes 0 rows; integration
- **Owner:**
- **TBR:** none

### NFR-Sec02 — Password storage

- **Statement:** The Tidy API shall store 0 passwords in plain text, keeping only salted one-way hashes.
- **Rationale:** A leaked database must not expose any user's password.
- **Traced from:** OWASP Application Security Verification Standard 4.0, V2.4
- **Verification:** inspection; the account table and logs hold no plain-text password; release
- **Owner:**
- **TBR:** none

### NFR-Sec03 — Encrypted transport

- **Statement:** The Tidy web app and Tidy API shall serve 100 % of requests over HTTPS with TLS 1.2 or later.
- **Rationale:** Session cookies and task text cross public networks.
- **Traced from:** self-derived
- **Verification:** test; a plain-HTTP request is redirected or refused, and a TLS scan reports no protocol below 1.2; system
- **Owner:**
- **TBR:** none

### NFR-Sec04 — Sign-in throttling

- **Statement:** The Tidy API shall refuse sign-in per account for 15 minutes ± 1 minute after 10 failures within 15 minutes, or until a password reset.
- **Rationale:** A cap on guesses limits password-guessing attacks on one account.
- **Traced from:** OWASP Application Security Verification Standard 4.0, V2.2.1
- **Verification:** test; the 11th failed attempt within 15 minutes is refused, and a sign-in right after a completed password reset succeeds; integration
- **Owner:**
- **TBR:** none

## Reliability

### NFR-R01 — Monthly availability

- **Statement:** The Tidy API shall answer requests for at least 99.5 % ± 0.1 % of each calendar month.
- **Rationale:** One person relies on the list daily; a solo maker can staff this target without on-call rotation.
- **Traced from:** self-derived
- **Verification:** analysis; uptime monitor checks every minute and the monthly ratio is ≥ 99.5 %; operations
- **Owner:**
- **TBR:** none

### NFR-R02 — Task data loss

- **Statement:** The Tidy API shall lose no more than 24 hours of task changes after a full database failure.
- **Rationale:** A daily backup bounds the loss a single-person product can accept.
- **Traced from:** self-derived
- **Verification:** demonstration; a quarterly restore drill restores the latest backup, at most 24 hours old; operations
- **Owner:**
- **TBR:** none

## Maintainability

### NFR-M01 — Automated test coverage

- **Statement:** The Tidy codebase shall keep automated test line coverage at or above 80 % for each release.
- **Rationale:** One maker changes every part of the code; tests catch regressions no reviewer will.
- **Traced from:** self-derived
- **Verification:** analysis; the CI coverage report for the release commit shows ≥ 80 %; release
- **Owner:**
- **TBR:** none

### NFR-M02 — Release time

- **Statement:** The Tidy codebase shall go from a merged change to a production release in 15 minutes or less.
- **Rationale:** A short path to production keeps fixes cheap for a solo maker.
- **Traced from:** self-derived
- **Verification:** analysis; the CI pipeline time from merge to deploy is ≤ 15 minutes for each release; release
- **Owner:**
- **TBR:** none

## Interface

### NFR-I01 — API format

- **Statement:** The Tidy API shall answer 100 % of requests with a JSON body, and each error with a stable error code.
- **Rationale:** The web app shows a clear message for each known error code.
- **Traced from:** self-derived
- **Verification:** test; contract tests cover each endpoint's success and error bodies; integration
- **Owner:**
- **TBR:** none

### NFR-I02 — Email hand-off

- **Statement:** The Tidy API shall hand each account email to the email delivery service within 10 s ± 2 s of the request that causes it.
- **Rationale:** A user waiting on a password reset link expects it within the minute.
- **Traced from:** self-derived
- **Verification:** test; the email service's sandbox receives the message within 12 s; integration
- **Owner:**
- **TBR:** none

## Environment

### NFR-E01 — Supported browsers

- **Statement:** The Tidy web app shall operate in the latest 2 major versions of Chrome, Safari, Firefox, and Edge on desktop and phone.
- **Rationale:** Users reach Tidy from any current desktop or phone browser; there is no native app.
- **Traced from:** PV-01
- **Verification:** test; the end-to-end suite passes in each listed browser; system
- **Owner:**
- **TBR:** none

### NFR-E02 — Screen widths

- **Statement:** The Tidy web app shall operate at viewport widths from 320 px to 1920 px with 0 px of horizontal scroll.
- **Rationale:** One layout serves both phone and desktop screens.
- **Traced from:** PV-01
- **Verification:** test; visual tests at 320, 768, and 1920 px show no horizontal scroll; system
- **Owner:**
- **TBR:** none

## Safety

N/A — Tidy controls no device, money, or health data; the data-loss limit is [NFR-R02](#nfr-r02--task-data-loss).

## Operability

### NFR-O01 — No training needed

- **Statement:** The Tidy web app shall let 5 of 5 first-time test users add, edit, complete, and delete a task unaided.
- **Rationale:** A one-person app has no onboarding staff; the screen must explain itself.
- **Traced from:** PG-01
- **Verification:** demonstration; a moderated test with 5 new users before release; system
- **Owner:**
- **TBR:** none

## Design standards

### NFR-DS01 — WCAG 2.2 AA

- **Statement:** The Tidy web app shall meet 100 % of WCAG 2.2 level AA success criteria on every screen, in light and dark mode.
- **Rationale:** Calm and high-contrast must hold for every user, keyboard and screen-reader users included.
- **Traced from:** WCAG 2.2
- **Verification:** inspection; an automated audit shows 0 violations and a manual audit passes each criterion per release; system
- **Owner:**
- **TBR:** none

### NFR-DS02 — Design tokens only

- **Statement:** The Tidy web app shall use 0 color, spacing, or type values outside the Tidy design system tokens.
- **Rationale:** One small token set keeps every screen calm and lets light and dark mode switch in one place.
- **Traced from:** self-derived
- **Verification:** inspection; a style lint run reports 0 raw color, spacing, or font values; release
- **Owner:**
- **TBR:** none
