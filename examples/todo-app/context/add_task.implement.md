<!-- Saved output of `specstone context today_tasks/add_task --for implement --out` (bundle file), 2.2.0-dev.7, 2026-11-29 -->

==> tech_stack (tech_stack) · specs/TECH_STACK.md <==
---
approved: "fac5f001e7c6"
code:
  - apps/web/
  - apps/api/
  - packages/design-system/
---


# Tech stack

## Stack {#stack}

| Slot | Choice | Version | Why |
|---|---|---|---|
| Language | TypeScript | 5.9 | One language across the web app, the API, and the design system. |
| Architecture | Single-page web app calling a REST API that stores data in PostgreSQL | n/a | The smallest shape that serves one person on desktop and phone browsers. |
| API protocol | REST over HTTPS with JSON bodies | OpenAPI 3.1 | One task resource needs no query language. |
| Storage | PostgreSQL | 18 | A managed relational store with strong defaults and daily backups. |
| Auth / Identity | Email and password with server-side session cookies | n/a | No third-party identity provider is needed for one-person accounts. |
| Frontend framework | React with Vite | React 19.2, Vite 7.1 | A common, well-supported single-page app stack. |
| Repo layout | pnpm workspace monorepo | pnpm 10 | The web app, the API, and the design system share types in one repo. |
| Primary dependencies | Fastify, Drizzle ORM, Zod, React Router | Fastify 5.6, Drizzle ORM 0.44, Zod 4.1, React Router 7.9 | Small, typed libraries for the API, the database, validation, and routing. |
| Password hashing | Argon2id via @node-rs/argon2 | 2.0 | The OWASP-recommended password hash. |
| Testing | Vitest for unit and integration, Playwright for end to end | Vitest 4.0, Playwright 1.56 | Fast TypeScript-native tests and real-browser runs. |
| Target platform | Node.js on AWS ECS Fargate, Amazon RDS for PostgreSQL, Amazon SES for email, S3 with CloudFront for the web app | Node.js 24 LTS | One cloud provider covers compute, database, email, and static hosting. |

## Constraints {#constraints}

- Every service runs in one AWS account and one AWS region.
- Secrets live in AWS Secrets Manager; the repo holds no secret.

## Naming {#naming}

- **Task** is the canonical noun for an item of work; never "todo" or "item" in code, API, or UI.
- **Account** is the canonical noun for a user's sign-in identity; the role stays `User`.
- **Today list** is the canonical name of the main screen.
- TypeScript files use `kebab-case.ts`; types and React components use `PascalCase`; variables and functions use `camelCase`.
- Database tables and columns use `snake_case`, with plural table names such as `tasks`.
- API paths use plural `kebab-case` nouns, such as `/tasks`; JSON fields use `camelCase`.
- Design tokens use CSS custom properties named `--tidy-<group>-<name>`, such as `--tidy-color-text`.

## Avoid {#avoid}

| What | Why |
|---|---|
| GraphQL | One task resource is served by plain REST. |
| Third-party UI component kits | Tidy owns its design system and its three components. |
| Runtime CSS-in-JS | Tokens ship as CSS custom properties that switch light and dark mode with no runtime cost. |

==> today_tasks (feature) · prds/features/f02_today_tasks/FEATURE.md <==
---
approved: "fa5d86a6af45"
summary: A User sees today's tasks on one calm list and keeps them done.
vision:
  - PV-01
goals:
  - PG-01
system: Tidy web app
depends_on:
  - account_access
patterns:
  - crud
---


# Today's tasks

## Problem {#problem}

A person keeps a planner app that shows every project, tag, and reminder on one busy screen. The two tasks due today sit below a dozen others, so they scroll past one and miss it.

## Benefit hypothesis {#benefit_hypothesis}

We believe a User finishes more of today's tasks if they see only those tasks on one calm list with Today's tasks.

## Success measures {#success_measures}

- New users add a first task from the Today list — median time within the [PG-01](../../GOAL.md#short-term-goals) metric by the first release
- First-time users add, edit, complete, and delete a task unaided — the [NFR-O01](../../GNFR.md#operability) target by the first release

## Current alternatives {#current_alternatives}

- A busy planner app — Today's tasks shows only the tasks due today or overdue, and nothing else competes with them.
- A paper list — Today's tasks keeps an unfinished task in view the next day and works in every browser.

## Feature flow {#flow}

```mermaid
flowchart LR
  Open["Open Tidy"] --> Today["Today list"]
  Today --> Add["Add a task"]
  Today --> Done["Mark a task done"]
  Today --> Edit["Edit a task"]
  Today --> Delete["Delete a task"]
  Today --> All["All tasks list"]
  All --> Today
```

## Out-of-scope {#out_of_scope}

- Manual task reordering — not planned
- Task notes or tags — not planned
- `crud/stale_version` — one person edits their own tasks; the last write wins
- `crud/delete_with_children` — a task has no child records

==> today_tasks/add_task (user_story) · prds/features/f02_today_tasks/us03_add_task/USER_STORY.md <==
---
approved: "fcfbb66d3bfc"
vision:
  - PV-01
goals:
  - PG-01
---


# Add a task

## Use Case {#use_case}

- **As a** User who is signed in
- **I want to** add a task with a title and, if I like, a due date
- **so that** it shows on the right list without extra steps

## Rules {#rules}

- **BR-01** — A task added from the Today list with no date picked is due today; one added from the All tasks list has no due date.
- **BR-02** — A title that is empty once trimmed adds no task, and a title holds at most 200 characters.
- **BR-03** — An add sent again after a lost reply creates no second task.
- **BR-04** — A task change that fails to save is undone on screen, and Tidy says it could not save.

## Acceptance Criteria {#acceptance_criteria}

### Scenario 1 — [happy] add from the Today list (BR-01)

- **Given** a User on the Today list
- **When** they add "Buy milk" with no date picked
- **Then** "Buy milk" shows on the Today list, due today
- **And** they can type the next task at once

### Scenario 2 — [happy] add from the All tasks list (BR-01)

- **Given** a User on the All tasks list
- **When** they add "Plan trip" with no date picked
- **Then** "Plan trip" shows on the All tasks list with no due date

### Scenario 3 — [error] blank title (BR-02)

- **Given** a User adding a task
- **When** they add a title of three spaces
- **Then** no task is added

### Scenario 4 — [error] title past 200 characters (BR-02)

- **Given** a User who typed a 200-character title
- **When** they type one more character
- **Then** the title takes no more characters

### Scenario 5 — [edge] add sent again after a lost reply (BR-03)

- **Given** an add whose reply never reached the browser
- **When** the add is sent again
- **Then** the account holds one copy of the task

### Scenario 6 — [error] change fails to save (BR-04)

- **Given** a User whose connection has dropped
- **When** they add a task
- **Then** the task leaves the list again
- **And** Tidy says it could not save and to check the connection

==> today_tasks/add_task/add_task (fr) · prds/features/f02_today_tasks/us03_add_task/fr01_add_task.md <==
---
approved: "3f4630aeb9da"
traced_from:
  - S1
  - S2
  - S3
  - S4
verify_method: test
confirmed:
  - S1 b99aefbf49a7
  - S2 9c8387a57098
  - S3 60b8a6144dbe
  - S4 654a1f95b28c
---


# Add a task from a list

## Statement {#statement}

The Tidy web app shall add a task from a title of 1 to 200 characters, once trimmed, when the User presses Enter or "Add".

## Input / Output {#input_output}

**Input**

| Field | Required | Notes |
|---|---|---|
| Title | yes | 1 to 200 characters once trimmed |
| Due date | no | Default: today on the Today list; none on the All tasks list |

**Output**

| Field | Notes |
|---|---|
| Add field | At the top of each list; after an add it clears and stays focused |

## Edge cases {#edge_cases}

1. E01 — the title is empty once trimmed → no task is added, and nothing is saved.
2. E02 — the title reaches 200 characters → the field takes no more, and the API refuses a longer title.

## Rationale {#rationale}

Each list's default due date matches what the list shows, so a new task stays on the list it was added from.

## Verification {#verification}

- **Pass criteria:** each edge case holds.
- **Level:** end to end

==> today_tasks/add_task/retry_safe_create (fr) · prds/features/f02_today_tasks/us03_add_task/fr02_retry_safe_create.md <==
---
approved: "3bcf763f97cc"
traced_from:
  - S5
verify_method: test
confirmed:
  - S5 47b311b14eee
---


# Retry-safe task creation

## Statement {#statement}

The Tidy API shall create at most 1 task per app-made random task ID, which the app keeps for each re-send of that add.

## Edge cases {#edge_cases}

1. E01 — an add names a task ID already in use in the same account → the create fails as already existing, and no second task is made.
2. E02 — an add names a task ID in use in another account → the API answers not found, per [NFR-Sec01](../../../GNFR.md#security), and makes no task.

## Rationale {#rationale}

The app makes the ID, so an add sent again after a lost reply is known by its ID.

## Verification {#verification}

- **Pass criteria:** each edge case holds.
  - Task IDs from 1,000 adds hold no repeat.
- **Level:** integration

==> today_tasks/add_task/failed_save_undo (fr) · prds/features/f02_today_tasks/us03_add_task/fr03_failed_save_undo.md <==
---
approved: "086a7962f19d"
traced_from:
  - S6
verify_method: test
confirmed:
  - S6 9cb619473c43
---


# Failed save undo

## Statement {#statement}

The Tidy web app shall undo on screen 100 % of task changes that fail to save, and show a save-failure message beside the list.

## Input / Output {#input_output}

**Output**

| Field | Notes |
|---|---|
| Save-failure message | "Couldn't save. Check your connection." |

## Edge cases {#edge_cases}

1. E01 — an add gets no reply or a network error → the app re-sends it with the same task ID up to 2 times, 2 s apart. A re-send answered as already existing counts as saved. With no save after the last re-send, the new task leaves the list, and a later re-add by the User is a new task.
2. E02 — a delete fails → the task returns to its place.

## Rationale {#rationale}

The app shows each change before the API confirms it, per [NFR-P01](../../../GNFR.md#performance), so a failed save must be undone on screen.

## Verification {#verification}

- **Pass criteria:** each edge case holds.
  - A failed mark done, and a failed edit, each show the task as it was.
- **Level:** end to end

==> core_components (component_group) · specs/design_system/components/core_components/GROUP.md · summary <==
# Core components

## Purpose {#purpose}

- The group holds Tidy's only shared components: Button, Checkbox, and Task row.
- Look here before building any control that more than one screen uses; screens style native fields and links with tokens alone.

==> core_components/button (component) · specs/design_system/components/core_components/button.md <==
---
approved: "22e4ef37439c"
lifecycle: beta
feature: today_tasks
---


# Button

## Purpose {#purpose}

Button starts one action on the current screen, such as adding a task or undoing a delete.

## When to use {#when_to_use}

- Use Button for an action on the current screen, such as "Add", "Show more", or "Undo".
- Use a native link, styled with tokens, to open another screen, such as the All tasks list.
- Use Checkbox, not Button, to toggle an on-or-off state such as done.

## Variants {#variants}

- **Primary** (`variant: primary`) — accent fill with on-accent text, for the one main action of a form or list. For example, "Add", "Sign up", "Sign in", "Send reset link", or "Set password".
- **Secondary** (`variant: secondary`) — for every other action, such as "Sign out", "Show more", "Undo", or "Cancel".
- **Danger** (`variant: danger`) — danger color, for the delete action of a Task row.

## States {#states}

- **Disabled** (`disabled: true`) — the button answers no tap or key.

## Props {#props}

| Prop | Type | Notes |
|---|---|---|
| label | text | The visible text and the accessible name |
| variant | choice | primary, secondary, or danger |
| icon | choice | none, plus, or trash; default none; plus shows `icon-plus` and trash shows `icon-trash`, per [Icons](../../ICON.md#icon-set) |
| disabled | boolean | True stops the button from acting |
| onTap | on-tap | Runs the action |

## Examples {#examples}

| Scenario | Props |
|---|---|
| Add a task | label "Add", variant primary, icon plus, disabled false |
| Load more tasks | label "Show more", variant secondary, icon none, disabled false |
| Delete a task | label "Delete", variant danger, icon trash, disabled false |

## Keyboard {#keyboard}

- Enter and Space activate the focused button.

## Accessibility {#accessibility}

- Button adds nothing to the [accessibility bar](../../ACCESSIBILITY.md#accessibility-bar); its label is its accessible name.

==> core_components/checkbox (component) · specs/design_system/components/core_components/checkbox.md <==
---
approved: "16128e1a61d1"
lifecycle: beta
feature: today_tasks
---


# Checkbox

## Purpose {#purpose}

Checkbox shows and toggles one on-or-off state, such as a task's done state.

## When to use {#when_to_use}

- Use Checkbox for a task's done state, inside Task row.
- Use Button, not Checkbox, to start an action.

## States {#states}

- **Checked** (`checked: true`) — the box fills with the accent color and shows a check mark.
- **Disabled** (`disabled: true`) — the box answers no tap or key.

## Props {#props}

| Prop | Type | Notes |
|---|---|---|
| checked | boolean | True when the state is on, such as a done task |
| label | text | The accessible name; it may be visually hidden |
| disabled | boolean | True stops the box from toggling |
| onChange | on-tap | Runs when the box toggles |

## Examples {#examples}

| Scenario | Props |
|---|---|
| Not-done task | checked false, label "Buy milk", disabled false |
| Done task | checked true, label "Buy milk", disabled false |

## Keyboard {#keyboard}

- Space toggles the focused box.

## Accessibility {#accessibility}

- The label stays the accessible name even when it is visually hidden.
- Every other rule is the library's [accessibility bar](../../ACCESSIBILITY.md#accessibility-bar).

==> core_components/task_row (component) · specs/design_system/components/core_components/task_row.md <==
---
approved: "15f7969724a6"
lifecycle: beta
feature: today_tasks
---


# Task row

## Purpose {#purpose}

Task row shows one task in a list, with its done state, title, due date label, and delete action.

## When to use {#when_to_use}

- Use Task row for each task on the Today list and the All tasks list.
- Use no Task row for content other than a task.

## Anatomy {#anatomy}

- **Checkbox** — the task's done state, per [Checkbox](checkbox.md).
- **Title** — the task's title.
- **Due date label** — the label the list gives the task's due date.
- **Delete button** — a danger [Button](button.md) that deletes the task.

## States {#states}

- **Editing** (`state: editing`) — the title is an editable field, with the due date control beside it.
- **Deleted** (`state: deleted`) — the row shows "Task deleted" and an "Undo" Button in place of the task.
- **Done** (`done: true`) — the title shows struck through, in muted text, and the due date label never reads "Overdue".
- **Overdue** (`overdue: true`) — the due date label shows "Overdue" in the danger color.

## Props {#props}

| Prop | Type | Notes |
|---|---|---|
| title | text | The task's title |
| dueLabel | text | The due date label; empty for a task with no due date |
| overdue | boolean | True for an overdue task |
| done | boolean | True for a done task |
| state | choice | default, editing, or deleted |
| onToggleDone | on-tap | Runs when the Checkbox toggles |
| onEdit | on-tap | Runs when the User activates the title |
| onSave | on-tap | Runs on Enter in the editing state, carrying the edited title and due date |
| onCancel | on-tap | Runs on Escape in the editing state, leaving the task unchanged |
| onDelete | on-tap | Runs when the delete Button is picked |
| onUndo | on-tap | Runs when "Undo" is picked |

## Examples {#examples}

| Scenario | Props |
|---|---|
| Task due today | title "Buy milk", dueLabel "Today", overdue false, done false, state default |
| Overdue task | title "Pay rent", dueLabel "Overdue · 10 Jan", overdue true, done false, state default |
| Done task | title "Buy milk", dueLabel "Today", overdue false, done true, state default |
| Task being edited | title "Buy milk", dueLabel "Today", overdue false, done false, state editing |
| Task just deleted | title "Buy milk", dueLabel "Today", overdue false, done false, state deleted |

## Keyboard {#keyboard}

- In the editing state, Enter saves and Escape cancels, per [Inline task edit](../../../../prds/features/f02_today_tasks/us05_edit_task/fr01_inline_edit.md).
- Its Checkbox and Buttons take their own keys.

## Accessibility {#accessibility}

- An overdue row carries the word "Overdue", so color never carries the meaning alone.
- A done row pairs the struck-through title with a checked Checkbox, so color never carries the meaning alone.
- Every other rule is the library's [accessibility bar](../../ACCESSIBILITY.md#accessibility-bar).
==> bundle: 10 docs, 4408 tokens <==
- tech_stack (tech_stack)
- today_tasks (feature)
- today_tasks/add_task (user_story)
- today_tasks/add_task/add_task (fr)
- today_tasks/add_task/retry_safe_create (fr)
- today_tasks/add_task/failed_save_undo (fr)
- core_components (component_group) · summary
- core_components/button (component)
- core_components/checkbox (component)
- core_components/task_row (component)
Read a summary doc whole with: specstone context <name> --for implement
