---
approved: "bd9c99219c6a"
retired_ids:
  - NFR-Sec01
  - NFR-R01
  - NFR-M01
  - NFR-I01
  - NFR-E01
  - NFR-O01
  - NFR-DS01
---

# Project-wide non-functional requirements

## Performance

### NFR-P01 — Inquiry reply time

- **Statement:** The brand shall answer each workshop or talk inquiry within 2 business days of its arrival.
- **Rationale:** A team lead or organizer who waits longer books someone else; Nonthawit works alone, so 2 business days fits his week.
- **Traced from:** PG-02, PG-03
- **Verification:** inspection; every inquiry in the month shows a reply sent ≤ 2 business days after it arrived; monthly review.
- **Owner:**
- **TBR:** none

## Security

N/A — the brand runs no system of its own; X, LinkedIn, GitHub, and the blog host guard their own accounts.

## Reliability

N/A — the brand runs no service that can fail; each channel doc holds its posting cadence.

## Maintainability

N/A — the brand ships no software; the Specstone repository holds its own maintainability targets.

## Interface

N/A — the brand publishes only through the web interfaces of X, LinkedIn, GitHub, and the blog host.

## Environment

N/A — the brand has no hardware or deployed system that meets an environmental condition.

## Safety

### NFR-Sa01 — Backed claims

- **Statement:** The brand shall link 100 % of published claims about Specstone to a repository page or release that backs each claim.
- **Rationale:** A claim with no proof harms the trust the brand rests on; the repository and its releases are the only proof the brand holds.
- **Traced from:** PV-01
- **Verification:** inspection; every post reviewed before publishing shows one backing link per claim; per post.
- **Owner:**
- **TBR:** none

## Operability

N/A — Nonthawit alone runs the brand, so no operator training or staffing target applies.

## Design standards

N/A — the voice spec holds the writing standard every post follows.
