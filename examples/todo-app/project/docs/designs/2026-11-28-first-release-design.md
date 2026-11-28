# Tidy first release — design

## Intent

Ship Tidy's first release: one person signs up, lands on the Today list, and adds, completes, edits, and deletes
tasks with optional due dates, on Tidy's own small design system. It advances PV-01 (one calm screen for today) and
serves PG-01 (first task within 30 seconds).

## Goals

- A new user goes from first open to first added task in 30 seconds or less (PG-01).
- One person per account, private, on desktop and phone browsers.
- Tasks: add, mark done and not done, edit title and due date, delete with undo.
- A Today list as the main screen, plus an All tasks list for every other task.
- Tidy's own design system: color, spacing, and type tokens; light and dark themes; three components (Button,
  Checkbox, Task row); WCAG 2.2 AA.

## Non-goals

- Recurring tasks and reminders (later release).
- Collaboration, calendars, native mobile apps, offline sync (project out-of-scope).
- Changing email or password while signed in, account deletion, a second sign-in factor, a manual theme switch, manual
  task reordering, task notes or tags.

## Anti-goals

- No sign-up step that blocks the first task, such as a required email verification before use.
- No busy screen: no badges, counters, or settings on the Today list beyond the tasks and the add field.
- No color, spacing, or type value outside the design tokens.

## Constraints

- `tech_stack:tech_stack#stack`: TypeScript SPA, REST API with JSON, PostgreSQL, email and password with server-side
  session cookies, Amazon SES for email.
- `tech_stack:tech_stack#naming`: Task, Account, and Today list are the canonical nouns.
- `gnfr:gnfr#performance`, `#security` (NFR-Sec01 account isolation, NFR-Sec04 sign-in throttling), `#reliability`,
  `#interface` (NFR-I02 email hand-off), `#environment`, `#operability`, `#design_standards` (NFR-DS01 WCAG 2.2 AA,
  NFR-DS02 tokens only).
- `project:project#out_of_scope`: no collaboration, calendars, native apps, offline sync, recurring tasks, reminders.
- PV-01: the decisions must not add a second busy screen or bury today's tasks below other content.

## Approaches

- **Picked: two features plus a project-level design system.** `account_access` (sign up, sign in, sign out, reset
  password) and `today_tasks` (Today list, All tasks list, add, done, edit, delete), with the design system as the
  `software-design-system` spec docs. Each feature has one clear done, and the components cite the feature that asks
  for them.
- **Lost: one "Tidy app" feature.** A grab-bag with no clear done; the feature guide asks to split it.
- **Lost: guest mode with no account first.** It would hit 30 seconds most easily, but needs local storage and a later
  merge into an account, close to the out-of-scope offline sync.

## Decisions

### Features and placement

- D1 (decided): when the feature map lists features, it holds two new top features: `account_access`, titled
  "Account access", and `today_tasks`, titled "Today's tasks"; both name system "Tidy web app", vision PV-01, and goal
  PG-01.
- D2 (decided): when `account_access` lists its patterns, it names `signup`; when `today_tasks` lists its patterns, it
  names `crud`; `today_tasks` depends on `account_access`.
- D3 (decided): when `account_access` lists its stories, they are: sign up, sign in, sign out, and reset a forgotten
  password.
- D4 (decided): when `today_tasks` lists its stories, they are: see the Today list, see the All tasks list, add a task,
  mark a task done or not done, edit a task, and delete a task.

### Sign up

- D5 (decided): when a signed-out visitor opens Tidy, the sign-up form shows first, with a link to sign in.
- D6 (decided): when a visitor signs up, the form takes only an email address and a password, and success signs them
  in and opens the Today list with the add field focused.
- D7 (decided): when a chosen password has fewer than 15 or more than 128 characters, sign-up refuses it and says the
  allowed length; spaces and any Unicode characters count, and the whole password is checked, never truncated.
- D8 (decided): when a chosen password is on Tidy's bundled list of common and breached passwords, sign-up refuses it
  with "This password is too common. Try a longer phrase."
- D9 (decided): when the visitor types a password, the form shows how many more characters reach the 15 minimum; it
  demands no mix of character types.
- D10 (decided): when the email address, trimmed and compared case-insensitively, already has an account, sign-up
  refuses with "An account with this email already exists. Sign in or reset your password."
- D11 (decided): when sign-up succeeds, the account works at once; Tidy sends no verification email in the first
  release.

### Sign in and sessions

- D12 (decided): when sign-in fails for an unknown email, a wrong password, or a locked account, Tidy shows the same
  message "Email or password is wrong.", with the same status and the same response time.
- D13 (decided): when an email address has 10 failed sign-ins within 15 minutes, sign-in for that account is refused
  for 15 minutes, counted per account, as NFR-Sec04 states; a completed password reset ends the lock. NFR-Sec04's
  statement takes this exception: the refusal lasts 15 minutes or until the account's password is reset, whichever
  comes first.
- D14 (decided): when a sign-in succeeds, Tidy issues a new session and ends the session the browser held before.
- D15 (decided): when a session has had no request for 30 days, or is 90 days old, the server ends it and the next
  request opens the sign-in form.
- D16 (decided): when a signed-in user picks "Sign out", from the header shown on every signed-in screen, the server
  ends that session, and the sign-in form opens.

### Reset password

- D17 (decided): when a user requests a reset for an email address, Tidy shows "If an account exists, we sent a reset
  link." in the same response time, whether or not the account exists.
- D18 (decided): when the account exists, Tidy emails a reset link that is random with at least 128 bits, tied to one
  account, single use, and valid for 60 minutes.
- D19 (decided): when an account has had 3 reset emails within the last hour, a further request gets the same reply
  and sends no email.
- D20 (decided): when a user sets a new password through a valid link, the D7 and D8 rules apply, every session of the
  account ends, the user is signed in on this browser, and the Today list opens.
- D21 (decided): when a reset completes, Tidy emails the account a notice with no password in it, saying to reset again
  and reply to the email if the change was not theirs.
- D22 (decided): when a reset link is used, expired, or unknown, the reset form says "This link no longer works." and
  offers to send a new one.

### Today list and All tasks list

- D23 (decided): when a user's local calendar date in the browser is D, "today" means D for every list, label, and
  default in the app.
- D24 (decided): when a signed-in user opens Tidy, the Today list shows; a header link switches between "Today" and
  "All tasks".
- D25 (decided): when the Today list shows, it holds the not-done tasks due today or earlier, overdue ones first by
  due date, oldest first, then tasks due today by creation time, oldest first; below them a "Done today" group holds
  tasks marked done today, most recently done first.
- D26 (decided): when the All tasks list shows, it holds every not-done task: those with a due date first by due date,
  oldest first, then those with no due date by creation time, oldest first; below them a "Done" group holds every done
  task, most recently done first.
- D27 (decided): when a list holds more than 50 tasks, it shows the first 50 and a "Show more" button that loads the
  next 50.
- D28 (decided): when the Today list holds no task, it shows "Nothing for today." and the add field stays focused.
- D29 (decided): when a task row shows its due date, it reads "Today" for today, "Overdue · <date>" for an earlier
  date, "<date>" for a later date, and nothing for no due date; `<date>` is the browser locale's day and short month,
  such as "12 Jan". A done task never reads "Overdue": with an earlier due date it reads "<date>" in muted text.

### Add, done, edit, delete

- D30 (decided): when a user adds a task, the add field at the top of each list takes a title and an optional due
  date; Enter or the "Add" button adds it, and the field clears and stays focused.
- D31 (decided): when a task is added from the Today list with no date picked, its due date is today; from the All
  tasks list, it has no due date.
- D32 (decided): when a title, trimmed, is empty, the task is not added or saved; when it has more than 200
  characters, the field takes no more and the API refuses it.
- D33 (decided): when a user ticks a task's checkbox, the task is done and moves to the list's done group; unticking it
  makes it not done and returns it to its place.
- D34 (decided): when a user activates a task's title, it becomes an editable field with its due date control; Enter
  saves, Escape cancels, and an empty title keeps the old one.
- D35 (decided): when a user deletes a task, its row shows "Task deleted" and an "Undo" button for 5 seconds; Undo
  restores the task in its place; after that the delete stays.
- D36 (decided): when a task is deleted, it leaves every list at once and the server purges it within 24 hours; only
  Undo restores it.
- D37 (decided): when a task change fails to save, the app undoes the change on screen and shows "Couldn't save. Check
  your connection." beside the list.
- D38 (decided): when the API creates a task, it takes a random task ID the app made, so a retried add creates no
  second task; an ID already in use fails as already existing.
- D38a (decided): when an add gets no reply or a network error, the app sends the same add with the same task ID up to
  2 more times, 2 seconds apart, before it undoes the add by D37; a later re-add by the user is a new task.
- D39 (decided): when the API lists tasks, it pages them with an opaque next-page token, a default page size of 50 and
  a maximum of 100; a larger size is lowered to 100 and a negative size is refused.
- D40 (decided): when an update names only some fields, the API changes only those; marking done and not done are their
  own actions, never part of an edit; a request cannot set owner, ID, or timestamps.
- D41 (decided): when a request names a task of another account, the API answers not found, as NFR-Sec01 states.

### Design system

- D42 (decided): when the design system is written, it is the project-level docs under `specs/design_system/`:
  Guidelines, Tokens, Color, Spacing, Typography, Themes, Accessibility, one component group "Core components", and
  the components Button, Checkbox, and Task row, each component `lifecycle: beta` and `feature: today_tasks`; plus the
  Setup, Shape, Elevation, Motion, Icons, Layouts, Content, Contributing, and Discovery docs of D56 to D64.
- D43 (decided): when the tokens doc lists the color tokens, they are, light then dark value:
  `--tidy-color-bg` #FAFAF7 / #161615 (page background); `--tidy-color-surface` #FFFFFF / #1F1F1D (task rows and
  fields); `--tidy-color-text` #1C1C1A / #F2F2EE (primary text); `--tidy-color-text-muted` #5C5C57 / #B0B0A8 (done
  titles, due dates, hints); `--tidy-color-border` #86867F / #76766F (field and checkbox borders);
  `--tidy-color-accent` #2F5D50 / #8CC7B5 (primary buttons, checked boxes, links); `--tidy-color-on-accent` #FFFFFF /
  #10201B (text on accent); `--tidy-color-danger` #A3312A / #F08A80 (overdue labels and destructive actions);
  `--tidy-color-focus` #2F5D50 / #8CC7B5 (focus ring).
- D44 (decided): when the tokens doc lists the spacing tokens, they are `--tidy-space-1` 4px, `--tidy-space-2` 8px,
  `--tidy-space-3` 12px, `--tidy-space-4` 16px, `--tidy-space-5` 24px, `--tidy-space-6` 32px, and `--tidy-space-7`
  48px.
- D45 (decided): when the tokens doc lists the type tokens, they are `--tidy-font-family` set to the system UI font
  stack, and four styles, each size over line height and weight: small 14px/20px 400, body 16px/24px 400, title
  20px/28px 600, heading 28px/36px 600. Each style has three tokens, `--tidy-type-<style>-size`,
  `--tidy-type-<style>-line-height`, and `--tidy-type-<style>-weight`, with `<style>` one of small, body, title, heading.
- D45a (decided): when a type style is used, small is for due labels, hints, and messages; body for task titles,
  fields, and buttons; title for group headings such as "Done today"; heading for the list name, "Today" or "All
  tasks".
- D44a (decided): when a spacing step is used, space-1 is the gap inside a control, such as icon to label; space-2 the
  gap between a checkbox and its title; space-3 the vertical padding of a task row, field, or button; space-4 the
  horizontal padding of those and the page margin on a phone; space-5 the gap between groups; space-6 the gap between
  the header and the list; space-7 the top margin of a form screen.
- D46 (decided): when a theme applies, Tidy follows the operating system's `prefers-color-scheme`: dark when it asks for
  dark, else light; there is no manual switch.
- D47 (decided): when a component ships, it meets the accessibility bar: body text at least 7:1 contrast and muted text
  at least 4.5:1 against bg and surface in both themes; borders, focus ring, and checked state at least 3:1; a visible
  2px focus ring offset by 2px; a target of at least 44 by 44 CSS px; full keyboard use; no meaning carried by color
  alone; no motion when `prefers-reduced-motion` asks for reduced motion.
- D48 (decided): when Button is used, its props are label (text), variant (choice: primary, secondary, danger), disabled
  (boolean), icon (choice: none, plus, trash; default none), and onTap (on-tap); Enter and Space activate it; an
  icon-only Button keeps its label as the accessible name. Primary is the one main action of a form or list, such
  as "Add", "Sign up", "Sign in", "Send reset link", or "Set password"; secondary is every other action, such as "Sign
  out", "Show more", "Undo", or "Cancel"; danger is the delete action of a Task row.
- D49 (decided): when Checkbox is used, its props are checked (boolean), label (text, the accessible name, which may be
  visually hidden), disabled (boolean), and onChange (on-tap); Space toggles it.
- D50 (decided): when Task row is used, its parts are a Checkbox, the title, the due-date label, and a delete Button;
  its props are title (text), dueLabel (text), overdue (boolean), done (boolean), state (choice: default, editing,
  deleted), onToggleDone, onEdit, onSave, onCancel, onDelete, and onUndo (on-tap). onEdit runs when the user activates
  the title; onSave runs on Enter in the editing state and carries the edited title and due date; onCancel runs on
  Escape and leaves the task unchanged.
- D51 (decided): when a Task row is done, its title shows struck through in muted text; when overdue, its due label
  shows "Overdue" in danger color, so the word carries the meaning, not the color alone.
- D52 (decided): when the guidelines list hard rules, they are: no color, spacing, or type value outside the tokens
  (NFR-DS02); every component meets the accessibility bar; the three components are the only shared components, and
  screens style native fields and links with tokens alone.

### Glossary

- D53 (decided): when the glossary lists terms, it adds "All tasks list" (the list of every task in an account,
  not-done first, then done) and "Overdue" (a not-done task whose due date is before today).

### Pattern items skipped

- D54 (decided): when `account_access` lists skipped `signup` items, each is a skip line in its Out-of-scope:
  `second_factor`, `reset_keeps_second_factor`, and `more_than_one_factor` (no second factor in the first release);
  `view_and_end_sessions` (one person, and reset ends every session); `verified_email` (a verification step would
  block the first task; a reset proves the address later); `sign_up_no_enumeration` (sign-up says the address is in
  use, since an email step would block the first task); `activation_code` (Tidy makes no activation code or first
  password); `own_user_name` (the email is the only sign-in name); `recovery_code` and `notification_addresses`
  (email reset is the one recovery path).
- D55 (decided): when `today_tasks` lists skipped `crud` items, each is a skip line in its Out-of-scope:
  `stale_version` (one person edits their own tasks; the last write wins); `delete_with_children` (a task has no child
  records).

### Design system docs the pack requires

- D56 (decided): when the shape doc lists shapes, they are `--tidy-radius-control` 6px (buttons, fields, task rows),
  `--tidy-radius-check` 4px (checkbox), and `--tidy-border-width` 1px (fields, checkbox, task rows), each a token in the
  tokens doc.
- D57 (decided): when the elevation doc lists levels, it holds one level, "Flat": every surface lies flat with no
  shadow, and surfaces part by `--tidy-color-surface` and `--tidy-color-border`; Tidy adds no elevation token.
- D58 (decided): when the motion doc lists durations and easings, it holds `--tidy-duration-short` 150ms (checkbox
  tick and task row state changes) and `--tidy-easing-standard` ease-out; when `prefers-reduced-motion` asks for
  reduced motion, every duration is 0ms.
- D59 (decided): when the icon doc lists icons, Tidy draws its own set as inline SVG in `currentColor`: `icon-check`
  (Checkbox), `icon-plus` (the "Add" Button), and `icon-trash` (the Task row delete Button); sizes are 16px inside a
  Checkbox and 20px inside a Button; names are `icon-<noun>` in kebab-case, and a component picks an icon by that name.
- D60 (decided): when the layout doc lists layouts, it holds "App" (header with the app name, the Today and All tasks
  links, and Sign out; then the add field; then the list) in one centered column at most `--tidy-layout-app-width`
  640px wide, and "Form" (one centered column at most `--tidy-layout-form-width` 400px wide) for sign-up, sign-in, and
  reset; both widths are tokens in the tokens doc; its one grid is a single column with no gutter,
  `--tidy-space-4` side margins below 640px viewport width, and centered above.
- D61 (decided): when the content doc lists writing rules, they are: sentence case for all text; a button label is a
  verb or verb phrase of at most 3 words, such as "Add" or "Sign in"; a message is at most two short sentences: what
  happened, then what to do next; no exclamation marks; calm words that never blame the user; English only in the first release.
- D62 (decided): when the contributing doc lists the definition of done, a component is done when: a style lint
  reports 0 raw color, spacing, or type values; an automated accessibility audit reports 0 violations and a keyboard
  walk-through passes; it renders in light and dark at 320px and 1920px viewport width; a unit test covers each state
  and variant; its doc's props and examples match the code; and its `lifecycle` is set.
- D63 (decided): when the discovery doc says how to find a component, a reader picks by group (Core components is the
  one group), by purpose (the catalog's first sentence), and by lifecycle: beta may change, stable is safe to build
  on, and deprecated is not for new screens.
- D64 (decided): when the setup doc states the install contract, the library is the workspace package
  `@tidy/design-system` in `packages/design-system/`; a consumer adds it as a workspace dependency, imports its token
  stylesheet once at the app root, and imports Button, Checkbox, and Task row from the package; the install gives every
  token as a CSS custom property for both themes and the three components.
- D65 (decided): when the guidelines list the reading order, it is Guidelines, Setup, Tokens, Color, Typography,
  Spacing, Shape, Elevation, Motion, Icons, Themes, Layouts, Accessibility, Content, Discovery, Core components,
  Button, Checkbox, Task row, Contributing.

Owner answers: Mai picked the two-features approach, accepted every decision above, and picked the Docs-first lane.

## Reach

- project:project
- features:features
- glossary:glossary
- gnfr:gnfr
- tech_stack:tech_stack

## Left to the builder

- Session cookie name and flags, password hash parameters, the reset token format, and the bundled password list file.
- How the same response time is reached for sign-in and reset replies.
- The REST paths, request and response fields, and error code names beyond the canonical nouns.
- The database schema and the purge job.
- File split between `apps/web/`, `apps/api/`, and `packages/design-system/`.

## Open questions

None.

## Calls made

- Builder check `Fix:` lines taken as written: signed_out_first_screen (ended sessions open sign-in, a reset link opens
  the reset form), retry_safe_create E01 (another account's ID answers not found), inline_edit (the 200-character cap
  holds for edits), list_paging (paging), account_creation (rationale cites the skip lines).
- `crud/missing_record` is covered: reading, updating, or deleting a task that does not exist or is deleted answers
  not found.
- `crud/read_after_write` is covered: right after a create, update, or delete, a read returns the new state, or not
  found for a deleted task.
- `signup/no_knowledge_questions` is covered: neither sign-up, sign-in, nor reset uses security questions or password
  hints.
- Builder check round (Mai's answers, 2026-11-28): NFR-Sec04 takes the reset exception (D13); a done task never reads
  "Overdue" (D29); the app retries a lost add with the same ID (D38a); Task row gains onSave and onCancel (D50); type
  token names (D45); spacing and type uses (D44a, D45a); Button variant roles (D48); the nine design-system docs the
  pack requires (D56 to D65).
- Fix round 1 (Mai's answers, 2026-11-28): Button gains an `icon` prop (D48); the two layout widths are tokens (D60);
  the reading order may start at Setup, since the guidelines doc cannot list itself (D65); reduced motion reads "zero"
  durations (D58).
- Re-review round 1 (Mai's answers, 2026-11-28): a message may hold two short sentences (D61); a re-sent add answered
  as already existing counts as saved (the re-review's `Fix:` line, D38a).
