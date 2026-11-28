---
approved: "62698ed5c147"
vision:
  - PV-01
goals:
  - PG-01
persona:
  - agent_builder
---

# Developer repeats a run from the blog

## Use Case

- **As a** Developer
- **I want to** repeat a real run step by step from a blog walkthrough
- **so that** I can run spec-driven development on my own project

## Acceptance Criteria

### Scenario 1 — [happy] a walkthrough each month

- **Given** a calendar month of blog posts
- **When** the month ends
- **Then** the Developer finds at least one walkthrough published that month

### Scenario 2 — [happy] each step shows its run

- **Given** a published walkthrough
- **When** the Developer follows its steps
- **Then** each step shows the command and its output
- **And** its end names the Specstone release the run used, with a link to it

Error cases: N/A — the Developer only reads the walkthrough, so the blog takes no input it could refuse.
