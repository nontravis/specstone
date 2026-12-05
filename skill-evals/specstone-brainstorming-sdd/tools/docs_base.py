"""Doc texts of the shared base project: a tiny pantry CLI with one feature.

The settings-key rule has four readers, in two written forms:
  form A (`expiry_days` in backticks): load_settings (owner), refuse_unknown_key, show_settings
  form B ("the expiry days and the unit"): user story configure_alerts
"""

FEATURE = 'expiry_alerts'
STORY_CFG = f'{FEATURE}/configure_alerts'
STORY_SEE = f'{FEATURE}/see_expiring_items'
FR_LOAD = f'{STORY_CFG}/load_settings'
FR_REFUSE = f'{STORY_CFG}/refuse_unknown_key'
FR_SHOW = f'{STORY_CFG}/show_settings'
FR_LIST = f'{STORY_SEE}/list_expiring_items'

PROJECT = """---
owner: Eval Owner
---

# Project context

## Project name

- **Human:** Pantry
- **Code:** `pantry`

## Project vision

### PV-01 — No food expires unseen

> en: The Cook sees each pantry item before it expires.
- **Why:** the Cook uses food before its date passes.
- **Problem:** items expire at the back of the shelf because nobody reads the dates.
- **Audience:** a Cook who keeps a home pantry.

## Role

- `Cook` — the person who stocks the pantry and reads its alerts.

## Out-of-scope

- Shopping lists.
"""

GOAL = """---
---

# Project goals

## Long-term goals

## Mid-term goals

## Short-term goals
"""

FEATURES = """---
---

# Feature map

## Features

## System interaction diagram

```mermaid
flowchart LR
  Cook --> Pantry[Pantry CLI]
  Pantry --> Settings[Settings file]
```

## Systems

| System | Description |
|---|---|
| Pantry CLI | The terminal tool that lists pantry items near expiry. |
"""

GNFR = """---
---

# Project-wide non-functional requirements

## Performance

N/A — the per-FR statements hold every time bound.

## Security

N/A — the tool keeps no secret and opens no port.

## Reliability

N/A — a failed run changes no file.

## Maintainability

N/A — one small package.

## Interface

N/A — the terminal is the only interface.

## Environment

N/A — it runs on any machine with Python.

## Safety

N/A — no physical effect.

## Operability

N/A — the Cook runs it by hand.

## Design standards

N/A — none beyond the tech stack.
"""

GLOSSARY = """---
---

# Domain glossary

## Terms

- **Settings file** — the YAML file that holds the Cook's alert settings.
- **Alert window** — the days before an item's expiry date in which the tool lists the item.
"""

TECH_STACK = """---
---

# Tech stack

## Stack

| Slot | Choice | Version | Why |
|---|---|---|---|
| Language | Python | 3.12 | the Cook's machines have it |
| Architecture | one CLI process | n/a | no server is needed |
| API protocol | none | n/a | no remote caller |
| Storage | a YAML settings file and a CSV item file | n/a | the Cook edits both by hand |
| Auth / Identity | none | n/a | one local user |
| Frontend framework | terminal output | n/a | no screen beyond the terminal |
| Repo layout | one package | n/a | one tool |
| Primary dependencies | PyYAML, the settings file parser | 6.0.3 | the settings file is YAML |
| Testing | pytest | 8.3 | the team knows it |
| Target platform | macOS and Linux | n/a | the Cook's machines |

## Naming

| Concept | Canonical noun | Casing |
|---|---|---|
| settings file key | key | snake_case |
"""

FEATURE_DOC = """---
summary: The Cook sees each pantry item before it expires.
vision:
- PV-01
---

# Expiry alerts

## Problem

The Cook finds a jar of sauce two weeks past its date at the back of the shelf, since nothing warned them.

## Benefit hypothesis

We believe fewer items will expire unused if the Cook attains a daily list of items near expiry with Expiry alerts.

## Success measures

- The Cook uses items before expiry — 90% of items by 2027-06-30

## Current alternatives

- Reading every label by hand — the tool lists only the items near expiry.

## Feature flow

```mermaid
flowchart LR
  Settings[Read settings] --> List[List expiring items] --> Show[Show the list]
```

## Out-of-scope

- Shopping lists — not planned
"""

STORY_CFG_DOC = """---
vision:
- PV-01
---

# Configure alerts

## Use Case

- **As a** Cook
- **I want to** set how many days ahead the tool warns me
- **so that** the list fits how soon I use food

## Rules

- **BR-01** — The settings file holds the expiry days and the unit, and nothing else.
- **BR-02** — A missing settings file gives the defaults.

## Acceptance Criteria

### Scenario 1 — [happy] the Cook sets the expiry days (BR-01)

- **Given** a settings file with expiry days 5 and unit days
- **When** the Cook runs the tool
- **Then** the tool lists the items due within 5 days

### Scenario 2 — [error] an unknown key (BR-01)

- **Given** a settings file with a key `colour`
- **When** the Cook runs the tool
- **Then** the tool refuses the file and names the key

### Scenario 3 — [edge] no settings file (BR-02)

- **Given** no settings file
- **When** the Cook runs the tool
- **Then** the tool uses the defaults
"""

STORY_SEE_DOC = """---
vision:
- PV-01
---

# See expiring items

## Use Case

- **As a** Cook
- **I want to** see the items that expire soon
- **so that** I use them before their date

## Acceptance Criteria

### Scenario 1 — [happy] items in the alert window

- **Given** two items that expire within the alert window
- **When** the Cook runs the tool
- **Then** the tool lists both items, the soonest first

### Scenario 2 — [error] an unreadable item file

- **Given** an item file with a broken line
- **When** the Cook runs the tool
- **Then** the tool names the line and lists nothing
"""

FR_LOAD_DOC = """---
traced_from:
- S1
verify_method: test
---

# Load settings

## Statement

The pantry tool shall read the settings file keys `expiry_days` and `unit` within 1 s of start.

## Input / Output

**Input**
| Field | Type | Required | Notes |
| --- | --- | --- | --- |
| `expiry_days` | integer | no | 1 to 30; default 3 |
| `unit` | string | no | `days` or `weeks`; default `days` |

## Edge cases

1. E01 — no settings file → the tool uses `expiry_days` 3 and `unit` `days`.
2. E02 — `expiry_days` outside 1 to 30 → the tool refuses the file and names the key.

## Rationale

The Cook tunes the alert window without editing code.

## Verification

- **Pass criteria:** each edge case holds.
  - a settings file with both keys loads within 1 s, and each key takes its value.
- **Level:** unit
"""

FR_REFUSE_DOC = """---
traced_from:
- S2
verify_method: test
---

# Refuse unknown key

## Statement

The pantry tool shall refuse a settings file that holds a key other than `expiry_days` or `unit` within 1 s of start.

## Edge cases

1. E01 — two unknown keys → the tool names both keys in one message.

## Rationale

A typo in a key name would otherwise pass unseen.

## Verification

- **Pass criteria:** each edge case holds.
  - a settings file with the key `colour` is refused, and the message names `colour`.
- **Level:** unit
"""

FR_SHOW_DOC = """---
traced_from:
- S1
verify_method: test
---

# Show settings

## Statement

The pantry tool shall print each settings key, `expiry_days` and `unit`, with its value within 1 s of the `settings` command.

## Edge cases

1. E01 — no settings file → the tool prints the defaults, each marked `default`.

## Rationale

The Cook checks what the tool read before trusting its list.

## Verification

- **Pass criteria:** each edge case holds.
  - the `settings` command prints both keys and their values.
- **Level:** integration
"""

FR_LIST_DOC = """---
traced_from:
- S1
verify_method: test
---

# List expiring items

## Statement

The pantry tool shall list each item whose expiry date falls within the alert window within 2 s for 1,000 items.

## Edge cases

1. E01 — no item in the alert window → the tool prints `Nothing expires soon.`

## Rationale

The list is the whole value of the feature.

## Verification

- **Pass criteria:** each edge case holds.
  - 1,000 items list within 2 s, and only items in the alert window appear.
- **Level:** integration
"""

SINGULAR = {
    'project': PROJECT,
    'goal': GOAL,
    'features': FEATURES,
    'gnfr': GNFR,
    'glossary': GLOSSARY,
    'tech_stack': TECH_STACK,
}

# (doc type, slug, parent address or None, text), parents first.
TREE = [
    ('feature', 'expiry_alerts', None, FEATURE_DOC),
    ('user_story', 'configure_alerts', f'feature:{FEATURE}', STORY_CFG_DOC),
    ('user_story', 'see_expiring_items', f'feature:{FEATURE}', STORY_SEE_DOC),
    ('fr', 'load_settings', f'user_story:{STORY_CFG}', FR_LOAD_DOC),
    ('fr', 'refuse_unknown_key', f'user_story:{STORY_CFG}', FR_REFUSE_DOC),
    ('fr', 'show_settings', f'user_story:{STORY_CFG}', FR_SHOW_DOC),
    ('fr', 'list_expiring_items', f'user_story:{STORY_SEE}', FR_LIST_DOC),
]
