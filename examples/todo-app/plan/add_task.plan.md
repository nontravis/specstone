# Plan: today_tasks/add_task — Add a task

Grounded with `specstone context today_tasks/add_task --for implement --out` (bundle + refs). Every rule below cites
the doc it comes from; re-ground from these IDs before each task, never from this file's wording.

- Story: `today_tasks/add_task` (BR-01..BR-04, Scenarios S1..S6)
- FRs: `today_tasks/add_task/add_task` (FR01), `today_tasks/add_task/retry_safe_create` (FR02),
  `today_tasks/add_task/failed_save_undo` (FR03)
- Specs: `tech_stack`, `core_components/button`, `core_components/checkbox`, `core_components/task_row`, `icon`,
  `accessibility`
- NFRs reached: NFR-P01, NFR-Sec01, NFR-Sec03, NFR-I01, NFR-M01, NFR-E01, NFR-E02, NFR-DS01, NFR-DS02 (`gnfr`)

## Stack (from `tech_stack#stack`)

TypeScript 5.9 · pnpm 10 workspace · React 19.2 + Vite 7.1 + React Router 7.9 (`apps/web/`) · Fastify 5.6 + Drizzle
ORM 0.44 + Zod 4.1 (`apps/api/`) · PostgreSQL 18 · design system in `packages/design-system/` · Vitest 4.0 (unit,
integration) · Playwright 1.56 (end to end) · Node.js 24 LTS.

## Prerequisites and open decisions (ask the Owner before Task 1)

1. **Sign-in session.** `today_tasks` `depends_on: account_access`. `POST /tasks` needs the signed-in account from the
   server-side session cookie (`tech_stack#stack` Auth row). This plan assumes a `requireAccount` Fastify hook from
   `account_access` that sets `request.accountId`. If that story is not built yet, tests inject `accountId` through a
   test-only hook; no auth is built here.
2. **List screens.** The Today list and All tasks list belong to their own stories. This plan adds the add field and
   the optimistic list state to them; if the screens do not exist yet, Task 10 creates minimal shells that render
   tasks with Task row and nothing more.
3. **"No reply" timeout.** FR03 E01 retries an add that "gets no reply", but no doc states how long the app waits.
   Plan: one named constant `ADD_REPLY_TIMEOUT_MS` in `apps/web/src/tasks/task-api.ts`; the Owner sets the value
   (or adds it to FR03 via `specstone-update-sdd`).
4. **Component test library.** No doc names a React component test library. Recommended: Vitest browser mode with
   the Playwright provider (both already in the stack) plus `vitest-browser-react`; alternative `@testing-library/react`
   + jsdom. Either adds a dependency the `tech_stack#stack` table lacks; record the pick there.
5. **Shared types location.** `tech_stack` lists code paths `apps/web/`, `apps/api/`, `packages/design-system/` only.
   The task contract (Zod schema + types) lives in `apps/api/src/tasks/task-contract.ts`, exported as the
   `@tidy/api/task-contract` subpath, so no new package appears outside the declared paths.

## Rules the code must honor

| # | Rule | Source |
|---|---|---|
| R1 | Added from the Today list with no date picked → due today; from the All tasks list → no due date. | story BR-01; FR01 input_output |
| R2 | "Today" is the calendar day in the User's local time zone; the web app computes it and sends `dueDate` as `YYYY-MM-DD`. | glossary `Due date` |
| R3 | Title is 1–200 characters once trimmed; a title empty once trimmed adds no task and saves nothing. | story BR-02; FR01 statement, E01 |
| R4 | The title field takes no more than 200 characters, and the API refuses a longer title. | FR01 E02; story S4 |
| R5 | An add happens on Enter or on the "Add" Button. | FR01 statement |
| R6 | The add field sits at the top of each list; after an add it clears and stays focused. | FR01 output; story S1 |
| R7 | The app makes a random task ID per add and keeps it for every re-send of that add. | FR02 statement, rationale |
| R8 | The API creates at most 1 task per task ID; an ID already used in the same account fails as already existing and makes no second task. | FR02 statement, E01; story BR-03 |
| R9 | An ID used in another account → API answers not found and makes no task. | FR02 E02; NFR-Sec01 |
| R10 | The API returns or changes 0 tasks of another account. | NFR-Sec01 |
| R11 | Every API answer is a JSON body; every error carries a stable error code. | NFR-I01 |
| R12 | The app shows the new task before the API confirms it, within 200 ms ± 50 ms p95. | NFR-P01; FR03 rationale |
| R13 | An add with no reply or a network error is re-sent with the same task ID up to 2 times, 2 s apart; a re-send answered "already exists" counts as saved. | FR03 E01 |
| R14 | With no save after the last re-send (or any other failed save), the task leaves the list and the message "Couldn't save. Check your connection." shows beside the list. | FR03 statement, output, E01; story BR-04, S6 |
| R15 | After a failed add, a later re-add by the User is a new task (new ID). | FR03 E01 |
| R16 | Canonical nouns: Task (never "todo"/"item"), Account, Today list. Files `kebab-case.ts`; types/components `PascalCase`; vars/functions `camelCase`; table `tasks`, columns `snake_case`; path `/tasks`; JSON `camelCase`. | tech_stack#naming |
| R17 | Tokens are CSS custom properties `--tidy-<group>-<name>`; 0 raw color, spacing, or type values. | tech_stack#naming; NFR-DS02 |
| R18 | No GraphQL, no third-party UI kit, no runtime CSS-in-JS. | tech_stack#avoid |
| R19 | "Add" is a Primary Button with `icon plus` (`icon-plus`, inline SVG in `currentColor`); Enter and Space activate it; its label is its accessible name. | button#examples, #keyboard, #accessibility; icon#icon_set |
| R20 | A new task shows as a Task row: title, due date label ("Today" when due today; empty with no due date), Checkbox, Delete Button. | task_row#anatomy, #props, #examples |
| R21 | Accessibility bar: 44×44 CSS px targets, visible 2px focus ring offset 2px, every action by keyboard, no meaning by color alone, contrast floors, no motion under `prefers-reduced-motion`; WCAG 2.2 AA in light and dark. | accessibility#accessibility_bar; NFR-DS01 |
| R22 | Works in the latest 2 majors of Chrome, Safari, Firefox, Edge; 320–1920 px with 0 px horizontal scroll. | NFR-E01; NFR-E02 |
| R23 | All requests over HTTPS, TLS 1.2+ (deploy concern; dev uses the Vite proxy). | NFR-Sec03 |
| R24 | Line coverage ≥ 80 %. | NFR-M01 |

Out of scope here (`today_tasks#out_of_scope` and other stories): reordering, notes/tags, stale-version checks,
editing, marking done, deleting, the Task row `editing`/`deleted` states.

## Files to create

```
pnpm-workspace.yaml
package.json
tsconfig.base.json
vitest.workspace.ts
playwright.config.ts
apps/api/package.json
apps/api/drizzle.config.ts
apps/api/src/db/schema.ts
apps/api/src/db/client.ts
apps/api/drizzle/0001_create_tasks.sql                (generated by drizzle-kit)
apps/api/src/tasks/task-contract.ts                   (Zod schema + types, exported as @tidy/api/task-contract)
apps/api/src/tasks/task-contract.test.ts
apps/api/src/tasks/create-task.ts                     (service)
apps/api/src/tasks/create-task.test.ts                (integration, real PostgreSQL)
apps/api/src/tasks/task-routes.ts                     (POST /tasks)
apps/api/src/tasks/task-routes.test.ts                (contract tests via fastify.inject)
apps/api/src/http/api-error.ts                        (stable error codes, JSON error body)
apps/api/src/app.ts
packages/design-system/package.json
packages/design-system/src/tokens.css
packages/design-system/src/icons/icon-plus.tsx
packages/design-system/src/button.tsx
packages/design-system/src/button.css
packages/design-system/src/button.test.tsx
packages/design-system/src/checkbox.tsx
packages/design-system/src/checkbox.css
packages/design-system/src/checkbox.test.tsx
packages/design-system/src/task-row.tsx               (default state only)
packages/design-system/src/task-row.css
packages/design-system/src/task-row.test.tsx
packages/design-system/src/index.ts
apps/web/package.json
apps/web/vite.config.ts
apps/web/src/tasks/local-date.ts
apps/web/src/tasks/local-date.test.ts
apps/web/src/tasks/task-api.ts                        (createTask with timeout + re-send)
apps/web/src/tasks/task-api.test.ts
apps/web/src/tasks/use-add-task.ts                    (optimistic add, rollback, save-failure message)
apps/web/src/tasks/use-add-task.test.ts
apps/web/src/tasks/add-task-field.tsx
apps/web/src/tasks/add-task-field.test.tsx
apps/web/src/tasks/save-failure-message.tsx
apps/web/src/today-list/today-list-page.tsx           (mount add field; shell if missing)
apps/web/src/all-tasks/all-tasks-page.tsx             (mount add field; shell if missing)
e2e/add-task.spec.ts
```

## Tasks (each: test first, watch it fail, then code)

### Task 1 — Workspace scaffold
- Create the pnpm workspace, `tsconfig.base.json` (strict), `vitest.workspace.ts` with a coverage threshold of 80 % lines
  (R24), and `playwright.config.ts` with Chromium, WebKit, Firefox, and Edge projects at 320 and 1920 px (R22).
- Check: `pnpm -r test` and `pnpm exec playwright test --list` both run clean.

### Task 2 — `tasks` table
- **Test first** (`create-task.test.ts` setup): migrating an empty PostgreSQL 18 database yields table `tasks` with
  `id uuid primary key`, `account_id` (FK to the account table, not null), `title varchar(200) not null`,
  `due_date date null`, `done boolean not null default false`, `created_at timestamptz not null default now()`.
- Code: `apps/api/src/db/schema.ts` (Drizzle), generated migration. Names per R16. The global `id` key is what
  makes R8 and R9 decidable in one insert.

### Task 3 — Task contract
- **Test first** (`task-contract.test.ts`): `createTaskBody` accepts `{ id: uuid, title: " Buy milk ", dueDate:
  "2026-11-29" }` and yields title `"Buy milk"`; accepts `dueDate: null` and a missing `dueDate`; rejects
  `"   "` (R3), a 201-character trimmed title (R4), a non-UUID `id`, and `dueDate: "29/11/2026"`.
- Code: Zod 4 schema: `id: z.uuid()`, `title: z.string().trim().min(1).max(200)`,
  `dueDate: z.iso.date().nullable().optional()`; export `CreateTaskBody`, `Task`, and the error-code union.
- Note: "characters" are counted as JavaScript string length on both sides, matching the browser `maxLength`
  (Task 9); PostgreSQL `varchar(200)` counts code points, so any title the API passes fits.

### Task 4 — `createTask` service (FR02)
- **Test first** (`create-task.test.ts`, integration, real database):
  1. A new ID creates 1 task for the account and returns it.
  2. The same ID sent again for the same account → result `already_exists`, still 1 row (R8, S5).
  3. The same ID sent by a second account → result `not_found`, 0 new rows, first account's task unchanged (R9, R10).
  4. Two concurrent creates with one ID → exactly 1 row.
- Code: `INSERT … ON CONFLICT (id) DO NOTHING RETURNING *`; on no row, read the owner of that ID: same account →
  `already_exists`, other account → `not_found`. No read of the other account's task leaves the function.

### Task 5 — `POST /tasks` route (FR01 API side, FR02, NFR-I01)
- **Test first** (`task-routes.test.ts`, `fastify.inject`):
  - 201 + JSON task on success; stored title is trimmed.
  - 400 `{ error: { code: "title_required" } }` for a blank title; 400 `title_too_long` for 201 characters;
    400 `invalid_request` for a bad `id` or `dueDate` (R3, R4, R11).
  - 409 `{ error: { code: "task_already_exists" } }` on a repeated ID in the same account (R8).
  - 404 `{ error: { code: "task_not_found" } }` on another account's ID; 0 rows changed (R9, R10).
  - 401 `{ error: { code: "not_signed_in" } }` without a session.
  - Every response has `content-type: application/json` (R11).
- Code: `task-routes.ts`, `api-error.ts` (one error body shape, stable code union), wire in `app.ts` behind
  `requireAccount` (prerequisite 1).

### Task 6 — Tokens, `icon-plus`, Button
- **Test first** (`button.test.tsx`): renders the label as accessible name; `variant="primary" icon="plus"` renders
  an inline SVG using `currentColor`; Enter and Space call `onTap`; `disabled` blocks both; the hit area is at least
  44×44 px (R19, R21).
- Code: `tokens.css` (`--tidy-color-*`, `--tidy-space-*`, `--tidy-font-*`, light and dark via
  `prefers-color-scheme`), `icon-plus.tsx`, `button.tsx`/`.css` with a 2px focus ring offset 2px using tokens only
  (R17, R21). Add a style lint rule that fails on raw color, spacing, or font values (NFR-DS02).

### Task 7 — Checkbox and Task row (default state)
- **Test first**: Checkbox — label is the accessible name even when visually hidden; Space toggles; `checked`
  shows `icon-check`. Task row — renders title, `dueLabel` "Today", an empty label for no due date, a Checkbox
  labeled with the title, and a Danger Delete Button with `icon-trash` (R20).
- Code: `checkbox.tsx`, `task-row.tsx` default state only; the `done`, `overdue`, `editing`, `deleted` states land
  with their own stories.

### Task 8 — Local "today" (R2)
- **Test first** (`local-date.test.ts`): with the clock at 23:30 local on 2026-11-29 in `Asia/Bangkok`,
  `todayLocalIsoDate()` returns `"2026-11-29"` (not the UTC date); same at 00:10 local.
- Code: build `YYYY-MM-DD` from `getFullYear/getMonth/getDate`, never `toISOString()`.

### Task 9 — Task API client with re-send (FR03 E01)
- **Test first** (`task-api.test.ts`, fake timers, stubbed `fetch`):
  1. 201 → `saved` with the task.
  2. Network error, then 201 → `saved`; second call sent 2 s after the first with the same `id` (R7, R13).
  3. Timeout (`ADD_REPLY_TIMEOUT_MS`), timeout, then 409 `task_already_exists` → `saved` (R13).
  4. Three network errors → `failed` after exactly 3 sends (1 + 2 re-sends), all with one `id` (R13).
  5. 400 or 5xx → `failed` with no re-send (FR03 E01 re-sends only on no reply or network error).
  6. 1,000 calls to `newTaskId()` hold no repeat (FR02 verification).
- Code: `newTaskId = () => crypto.randomUUID()`; `createTask(body)` with `AbortSignal.timeout(ADD_REPLY_TIMEOUT_MS)`,
  `credentials: "include"`, retries `[2000, 2000]`.

### Task 10 — Optimistic add state (`useAddTask`)
- **Test first** (`use-add-task.test.ts`):
  1. `add("Buy milk", "2026-11-29")` puts the task at once in the list state, before the request settles (R12).
  2. On `saved`, the task stays and takes the server's fields.
  3. On `failed`, the task leaves the list and `saveFailure` is `"Couldn't save. Check your connection."` (R14).
  4. After a failure, adding the same title again uses a new ID (R15).
  5. A blank title calls nothing and changes nothing (R3).
- Code: hook holding the list state and `saveFailure`; it calls `newTaskId()` once per add.

### Task 11 — Add field (FR01 UI)
- **Test first** (`add-task-field.test.tsx`):
  1. Typing "Buy milk" + Enter calls `onAdd("Buy milk")`; clicking "Add" does the same (R5).
  2. After an add the field is empty and still focused (R6, S1).
  3. "   " + Enter calls nothing (R3, S3).
  4. Typing a 201st character leaves the value at 200 characters (`maxLength={200}`) (R4, S4).
  5. The field has an accessible name; Tab reaches the "Add" Button (R21).
- Code: `add-task-field.tsx` (native input styled with tokens + Primary Button "Add" with `icon plus`),
  `save-failure-message.tsx` (`role="status"`, shown beside the list).

### Task 12 — Mount on both lists (BR-01)
- **Test first** (page tests): the Today list's add field sends `dueDate` = `todayLocalIsoDate()`; the All tasks
  list's sends `dueDate: null`; the new row shows "Today" or an empty label (R1, R20).
- Code: put `AddTaskField` at the top of `today-list-page.tsx` and `all-tasks-page.tsx` with a `defaultDueDate`
  prop; create minimal shells if the screens are missing (prerequisite 2).

### Task 13 — End to end (FR01 and FR03 level: end to end)
- `e2e/add-task.spec.ts`, every browser project in Task 1:
  - S1: on the Today list add "Buy milk" → row due "Today"; the field is focused and empty; typing goes in at once.
  - S2: on the All tasks list add "Plan trip" → row with no due label.
  - S3: "   " + Enter → no row, no `POST /tasks` sent.
  - S4: a 200-character title takes no 201st character.
  - S5: route the first `POST /tasks` reply to abort after the server saves it → app re-sends, gets 409, keeps 1 row;
    reload shows 1 task.
  - S6: `context.setOffline(true)`, add a task → it shows, then leaves after the 2 re-sends; the message
    "Couldn't save. Check your connection." shows beside the list.
  - NFR-P01: the new row appears within 250 ms of Enter at p95 over 100 scripted adds on a mid-range phone profile.
  - NFR-E02: no horizontal scroll at 320 and 1920 px.

## Done when

- Every test above passes; coverage ≥ 80 % (R24).
- S1–S6 pass end to end in each browser project.
- Then run `specstone-sync-sdd` so the spec docs' code paths catch up with the new files.
