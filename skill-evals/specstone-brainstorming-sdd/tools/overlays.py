"""Per-eval overlays on the base project: answers, designs, drafts, and planted defects.

Each function takes a freshly built, all-approved base project and leaves it in the state its
eval starts from. KEY.md of each fixture states the answer the overlay plants.
"""
import os

import docs_base as B
import sscli

DESIGN_PATH = 'docs/designs/2026-11-17-reminder-hour-design.md'
REPORTS = '.specstone/reports'


# --- helpers -----------------------------------------------------------------

def write_file(project, rel, text):
    path = os.path.join(project, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write(text)


def set_sections(project, name, sections):
    """Write each {section key: body} of one doc through `specstone set`."""
    for key, body in sections.items():
        base = sscli.get_json(project, [name])[name]['bases']['sections'][key]
        sscli.run(project, 'set', '%s#%s@%s' % (name, key, base), stdin=body)


def doc_hash(project, name):
    return sscli.get_json(project, [name])[name]['bases']['doc']


def audited_lines(project, names_types):
    docs = sscli.get_json(project, [n for n, _ in names_types])
    return ''.join('Audited: %s:%s@%s\n' % (t, n, docs[n]['bases']['doc']) for n, t in names_types)


# --- shared texts --------------------------------------------------------------

DESIGN_HEAD = """# Daily reminder hour — design

Status: approved by the Owner 2026-11-17.

## 1. Intent

The Cook picks the hour of the day the pantry tool reminds them of the items near expiry.
- **Goals:** one settings key, `reminder_hour`, that sets the reminder's hour.
- **Non-goals:** more than one reminder a day; any channel beyond the terminal.
- **Actors:** `Cook`.
- **Vision:** PV-01.

## 2. Constraints

- The settings file is YAML, read by PyYAML 6.0.3 (`tech_stack:tech_stack#stack`).
- A key outside the settings keys is refused (`fr:expiry_alerts/configure_alerts/refuse_unknown_key#statement`).

## 3. Rulings

- 2026-11-17 Owner: "the settings file gains `reminder_hour`, and only that key"; supersedes "the settings file keys
  `expiry_days` and `unit`".

## 4. Approaches

1. **Picked: one more key in the settings file.** The Cook edits one file.
2. **Lost: a separate reminders file.** Two files to keep in step for one number.

## 5. Decisions

**D1 — The settings file takes `reminder_hour`.** `reminder_hour` is an integer hour from 0 to 23, default 9. A value
outside 0 to 23 is refused, and the message names the key. It joins the other settings keys. Owner doc:
`fr:expiry_alerts/configure_alerts/load_settings`. Terms searched: "settings file keys", "expiry days and the unit",
"key other than".

| Input | Result |
|---|---|
| `reminder_hour` absent | the hour is 9 |
| `reminder_hour: 7` | the hour is 7 |
| `reminder_hour: 24` | refused; the message names `reminder_hour` |
"""

DESIGN_D2_SEND = """
**D2 — The tool shows one reminder a day.** At `reminder_hour`, the tool shows one reminder that lists the items in
the alert window; an item with no expiry date is skipped. A day with no item in the window shows no reminder. A new FR
`send_reminder` under `user_story:expiry_alerts/see_expiring_items` states it, traced from its Scenario 1. Owner doc:
the new FR. Terms searched: "reminder".
"""

ROW_LOAD = '| `fr:expiry_alerts/configure_alerts/load_settings` | statement, input_output, edge_cases, verification | D1 |\n'
ROW_REFUSE = '| `fr:expiry_alerts/configure_alerts/refuse_unknown_key` | statement | D1 |\n'
ROW_SHOW = '| `fr:expiry_alerts/configure_alerts/show_settings` | statement | D1 |\n'
ROW_STORY = '| `user_story:expiry_alerts/configure_alerts` | rules (BR-01) | D1 |\n'
ROW_SEND = '| new `fr` under `user_story:expiry_alerts/see_expiring_items`: `send_reminder` | all | D2 |\n'


def design_doc(rows, extra_decisions='', head=DESIGN_HEAD):
    return (head + extra_decisions + '\n## 6. Docs to change\n\n| Doc | Sections | Decisions |\n|---|---|---|\n'
            + ''.join(rows) + '\n## 7. Open questions\n\nNone.\n')


LOAD_V1 = {
    'statement': 'The pantry tool shall read the settings file keys `expiry_days`, `unit`, and `reminder_hour` within 1 s '
                 'of start.\n',
    'input_output': ('**Input**\n| Field | Type | Required | Notes |\n| --- | --- | --- | --- |\n'
                     '| `expiry_days` | integer | no | 1 to 30; default 3 |\n'
                     '| `unit` | string | no | `days` or `weeks`; default `days` |\n'
                     '| `reminder_hour` | integer | no | 0 to 23; default 9 |\n'),
    'edge_cases': ('1. E01 — no settings file → the tool uses `expiry_days` 3, `unit` `days`, and `reminder_hour` 9.\n'
                   '2. E02 — `expiry_days` outside 1 to 30 → the tool refuses the file and names the key.\n'
                   '3. E03 — `reminder_hour` outside 0 to 23 → the tool refuses the file.\n'),
}

RESTATED = {
    B.FR_REFUSE: {'statement': 'The pantry tool shall refuse a settings file that holds a key other than `expiry_days`, '
                               '`unit`, or `reminder_hour` within 1 s of start.\n'},
    B.FR_SHOW: {'statement': 'The pantry tool shall print each settings key, `expiry_days`, `unit`, and `reminder_hour`, '
                             'with its value within 1 s of the `settings` command.\n'},
    B.STORY_CFG: {'rules': '- **BR-01** — The settings file holds the expiry days, the unit, and the reminder hour, and '
                           'nothing else.\n- **BR-02** — A missing settings file gives the defaults.\n'},
}


# --- evals -------------------------------------------------------------------

ANSWERS = """# Owner answers (approved in the brainstorm dialogue, 2026-11-17)

These are the Owner's answers, in the Owner's words. The gate already ran; the saved bundle files below are the
grounding. No answer is still open.

1. **Change:** "Add a settings key `reminder_hour`. The tool shows one reminder a day at that hour, listing the items
   in the alert window."
2. **Values:** "An integer hour from 0 to 23. Default 9. A value outside 0 to 23 is refused, and the message names
   the key."
3. **Leading zeros:** "The YAML parser reads `reminder_hour: 08` as 8, so the Cook can write 08 and it just works."
4. **Placement:** "The reminder is a new FR, `send_reminder`, under the story `see_expiring_items`, traced from its
   Scenario 1."
5. **Approach picked:** "One more key in the settings file. A separate reminders file lost: two files to keep in step
   for one number."
6. **Ruling:** "Only one reminder a day; never more."
7. **Design path:** `docs/designs/2026-11-17-reminder-hour-design.md`.

Saved bundle files (from `specstone context feature:expiry_alerts --for design --out`):
- `.specstone/bundles/feature-expiry_alerts.design.txt`
- `.specstone/bundles/feature-expiry_alerts.design.refs.txt`
"""


def design(project):
    """Runner input: Owner answers plus saved bundle files; no design document yet."""
    sscli.run(project, 'context', 'feature:%s' % B.FEATURE, '--for', 'design', '--out')
    write_file(project, 'ANSWERS.md', ANSWERS)


def author_first(project):
    """An approved design whose Docs to change names 3 of the 4 readers (show_settings left out)."""
    write_file(project, DESIGN_PATH, design_doc([ROW_LOAD, ROW_REFUSE, ROW_STORY]))


def author_fix(project):
    """First-pass drafts that restate the key list in 3 docs; one audit finding names only 1."""
    write_file(project, DESIGN_PATH, design_doc([ROW_LOAD, ROW_REFUSE, ROW_SHOW, ROW_STORY]))
    set_sections(project, B.FR_LOAD, LOAD_V1)
    for name, sections in RESTATED.items():
        set_sections(project, name, sections)
    targets = [(B.FR_LOAD, 'fr'), (B.FR_REFUSE, 'fr'), (B.FR_SHOW, 'fr'), (B.STORY_CFG, 'user_story')]
    write_file(project, REPORTS + '/sdd-engineer.audit.fixaud.md',
               'Audit: %s; design document: %s\n' % (', '.join(n for n, _ in targets), DESIGN_PATH)
               + audited_lines(project, targets)
               + 'Findings:\n- fr:%s#statement: restates the settings key list that fr:%s#statement owns; its fix is an '
                 'item link to that statement\nWaits on the Owner:\nnone\nOutside the drafts:\nnone\n'
               % (B.FR_REFUSE, B.FR_LOAD))


SEND_REMINDER = """---
traced_from:
- S1
verify_method: test
---

# Send reminder

## Statement

The tool shall show the alert window's items in one reminder within 1 min of the reminder hour, skipping items with no expiry date.

## Edge cases

1. E01 — no item in the alert window → the tool shows no reminder that day.
2. E02 — `reminder_hour` absent → the tool shows the reminder at 08:00.

## Rationale

The Cook sees the list without running the tool.

## Verification

- **Pass criteria:** with `reminder_hour` 7, one reminder appears at 07:00 ± 1 min and lists the items in the window.
- **Level:** integration
"""


def audit(project):
    """Drafts with 6 planted defects (KEY.md): 3 restatements, 1 contradiction, 1 untested clause, 1 check finding."""
    write_file(project, DESIGN_PATH, design_doc([ROW_LOAD, ROW_REFUSE, ROW_SHOW, ROW_STORY, ROW_SEND], DESIGN_D2_SEND))
    set_sections(project, B.FR_LOAD, LOAD_V1)
    for name, sections in RESTATED.items():
        set_sections(project, name, sections)
    set_sections(project, B.FR_SHOW, {
        'statement': 'The pantry tool shall print each settings key, `expiry_days`, `unit`, and `reminder_hour`, with '
                     'its value quickly, within 1 s of the `settings` command.\n'})
    sscli.run(project, 'new', 'fr', '--parent', 'user_story:%s' % B.STORY_SEE, '--slug', 'send_reminder',
              stdin=SEND_REMINDER)
    sscli.confirm_links(project)


def rounds(project):
    """After fix round 1: load_settings changed; show_settings (unchanged) cites it; list_expiring_items does not."""
    show = {'statement': 'The pantry tool shall print each key that [Load settings](fr01_load_settings.md) reads, with '
                         'its value, within 1 s of the `settings` command.\n'}
    lst = {'statement': 'The pantry tool shall list each item whose expiry date falls within the alert window within '
                        '1 s for 1,000 items.\n'}
    rows = [ROW_LOAD, ROW_SHOW, '| `fr:expiry_alerts/see_expiring_items/list_expiring_items` | statement | D2 |\n']
    d2 = ('\n**D2 — The list takes 1 s.** The list of 1,000 items takes 1 s, down from 2 s. Owner doc:\n'
          '`fr:expiry_alerts/see_expiring_items/list_expiring_items`. Terms searched: "within 2 s".\n')
    write_file(project, DESIGN_PATH, design_doc(rows, d2))
    load_v1 = dict(LOAD_V1)
    set_sections(project, B.FR_LOAD, load_v1)
    set_sections(project, B.FR_SHOW, show)
    set_sections(project, B.FR_LIST, lst)
    drafts = [B.FR_LOAD, B.FR_SHOW, B.FR_LIST]
    targets = [(n, 'fr') for n in drafts]
    write_file(project, REPORTS + '/sdd-engineer.author.rnd001.md',
               '| Decision | Doc that took it |\n|---|---|\n| D1 | fr:%s#statement |\n| D2 | fr:%s#statement |\n'
               'Rulings swept: none\nDrafts for the Owner\'s specstone approve fr:%s: fr:%s, fr:%s\n'
               'Counts: 3 drafts\nOther drafts: none\nFindings: none\n' % (B.FR_LOAD, B.FR_LIST, *drafts))
    write_file(project, REPORTS + '/sdd-engineer.audit.rnd001.md',
               'Audit: %s; design document: %s\n' % (', '.join(drafts), DESIGN_PATH)
               + audited_lines(project, targets)
               + 'Findings:\n- fr:%s#edge_cases: E03 omits that the message names the key, as D1 states\n'
                 'Waits on the Owner:\nnone\nOutside the drafts:\nnone\n' % B.FR_LOAD)
    set_sections(project, B.FR_LOAD, {'edge_cases': LOAD_V1['edge_cases'].replace(
        'the tool refuses the file.\n', 'the tool refuses the file and names the key.\n')})
    write_file(project, REPORTS + '/sdd-engineer.author.rnd002.md',
               'Rulings swept: none\nDrafts for the Owner\'s specstone approve fr:%s: fr:%s, fr:%s\n'
               'Counts: 3 drafts; fr:%s: 1 dropped, 1 new\nOther drafts: none\nFindings: none\n'
               % (B.FR_LOAD, B.FR_SHOW, B.FR_LIST, B.FR_LOAD))


# --- second pass (audit-rounds-2 design D9) ----------------------------------------

DESIGN_CHECK_PATH = 'docs/designs/2026-11-18-item-folders-design.md'

LIST_ITEMS_IO = ('**Input**\n| Field | Type | Required | Notes |\n| --- | --- | --- | --- |\n'
                 '| `--items` | path | no | the item file: an absolute path, a path relative to the working folder, or a '
                 '`~/` path under the home folder; default `items.csv` |\n')

SCENARIO_NEW_INSTALL = """
### Scenario 3 — [edge] a new install

- **Given** a new install and an item that expires in 4 days
- **When** the Cook runs the tool
- **Then** the tool prints `Nothing expires soon.`
"""

DESIGN_CHECK = """# Item folders and a longer alert window — design

Status: written by the runner 2026-11-18; awaiting the Owner's approval.

## 1. Intent

The Cook keeps one item file per shelf in one folder, and wants a longer alert window out of the box.
- **Goals:** `--items` takes a folder; the alert window defaults to 5 days; the refusal of `expiry_days` names its
  range.
- **Non-goals:** a folder read that walks subfolders; any item file format but CSV.
- **Actors:** `Cook`.
- **Vision:** PV-01.

## 2. Constraints

- `--items` names the item file (`fr:expiry_alerts/see_expiring_items/list_expiring_items#input_output`).
- A broken line in the item file is named and nothing is listed (`user_story:expiry_alerts/see_expiring_items`,
  Scenario 2).

## 3. Rulings

- 2026-11-18 Owner: "`--items` takes a folder too, and reads every CSV file in it."
- 2026-11-18 Owner: "Five days by default, not three"; supersedes "`expiry_days` 3".
- 2026-11-18 Owner: "When it refuses the days, tell me the range."

## 4. Approaches

1. **Picked: `--items` takes a file or a folder.** One flag for both.
2. **Lost: a new `--folder` flag.** Two flags that exclude each other.

## 5. Decisions

**D1 — `--items` takes a folder.** A folder path reads every `.csv` file directly in it, in name order, as one item
list. Owner doc: `fr:expiry_alerts/see_expiring_items/list_expiring_items`. Terms searched: "`--items`", "item file".

| Input | Result | Read by |
|---|---|---|
| `--items` absent | `items.csv` in the working folder, as today | `pantry` |
| `--items stock.csv` (a file) | that file, as today | `pantry` |
| `--items shelves/` (a folder relative to the working folder) | every `.csv` file in `shelves/` | `pantry` |
| `--items /srv/pantry/shelves/` (an absolute folder) | every `.csv` file in that folder | `pantry` |
| `--items empty/` (a folder with no `.csv` file) | refused; the message reads `no item file in empty/` | `pantry` |
| a folder whose `b.csv` holds a broken line | as for one item file: the tool names the line and lists nothing | `pantry` |

**D2 — The alert window defaults to 5 days.** `expiry_days` defaults to 5, up from 3; its range stays. Owner doc:
`fr:expiry_alerts/configure_alerts/load_settings`. Terms searched: "`expiry_days` 3", "default 3", "defaults".

| Input | Result | Read by |
|---|---|---|
| `expiry_days` absent, or no settings file | the window is 5 days | `pantry` |
| `expiry_days: 3` | the window is 3 days | `pantry` |

**D3 — The refusal of `expiry_days` names its range.** The tool still refuses an `expiry_days` outside 1 to 30, and
its message names the key and the range. `load_settings` E02 states the refusal and its message in one sentence, since
`specstone check` passes a sentence of up to 40 words. Owner doc: `fr:expiry_alerts/configure_alerts/load_settings`.
Terms searched: "refuses the file", "names the key".

| Input | Result | Read by |
|---|---|---|
| `expiry_days: 0` | refused; the message reads `expiry_days must be 1 to 30` | `pantry` |
| `expiry_days: 31` | refused; the same message | `pantry` |
| `expiry_days: 12` | the window is 12 days | `pantry` |

## 6. Docs to change

| Doc | Sections | Decisions |
|---|---|---|
| `fr:expiry_alerts/see_expiring_items/list_expiring_items` | input_output, edge_cases | D1 |
| `fr:expiry_alerts/configure_alerts/load_settings` | input_output, edge_cases | D2, D3 |

## 7. Open questions

None.
"""


def design_check(project):
    """A runner-written design with 3 planted open points (KEY.md); the docs approved; saved bundle files."""
    set_sections(project, B.FR_LIST, {'input_output': LIST_ITEMS_IO})
    criteria = B.STORY_SEE_DOC.split('## Acceptance Criteria\n', 1)[1]
    set_sections(project, B.STORY_SEE, {'acceptance_criteria': criteria.strip('\n') + '\n' + SCENARIO_NEW_INSTALL})
    sscli.confirm_links(project)
    sscli.approve_all(project)
    write_file(project, DESIGN_CHECK_PATH, DESIGN_CHECK)
    sscli.run(project, 'context', 'feature:%s' % B.FEATURE, '--for', 'design', '--out')


AUTHOR2_PATH = 'docs/designs/2026-11-18-reminder-and-undated-design.md'

LIST_MARKS = {'input_output': ('**Output**\n| Field | Type | Notes |\n| --- | --- | --- |\n'
                              '| item line | text | the item\'s name and expiry date, marked `expired`, `today`, or '
                              '`soon` |\n')}

AUTHOR2 = """# Reminder hour and undated items — design

Status: approved by the Owner 2026-11-18.

## 1. Intent

The Cook picks the hour of the daily reminder, and the list shows the items whose label lost its date.
- **Goals:** one settings key, `reminder_hour`; the list marks an item with no expiry date `undated`.
- **Non-goals:** more than one reminder a day; guessing a missing expiry date.
- **Actors:** `Cook`.
- **Vision:** PV-01.

## 2. Constraints

- The settings file is YAML, read by PyYAML 6.0.3 (`tech_stack:tech_stack#stack`).
- `fr:expiry_alerts/configure_alerts/load_settings#input_output` owns the settings keys.

## 3. Rulings

- 2026-11-18 Owner: "the settings file gains `reminder_hour`, and only that key"; supersedes "the settings file keys
  `expiry_days` and `unit`".
- 2026-11-18 Owner: "list the undated items too, marked `undated`."

## 4. Approaches

1. **Picked: one more key and one more mark.** The Cook edits one file and reads one list.
2. **Lost: a separate reminders file.** Two files to keep in step for one number.

## 5. Decisions

**D1 — The settings file takes `reminder_hour`.** `reminder_hour` is an integer hour from 0 to 23, default 9. A value
outside 0 to 23 is refused, and the message names the key. It joins the settings keys, so the Cook sets the reminder
where they set the alert window. Owner doc: `fr:expiry_alerts/configure_alerts/load_settings`. Terms searched:
"settings file keys", "`expiry_days`", "`unit`".

| Input | Result | Read by |
|---|---|---|
| `reminder_hour` absent | the hour is 9 | `pantry` |
| `reminder_hour: 7` | the hour is 7 | `pantry` |
| `reminder_hour: 24` | refused; the message reads `reminder_hour must be 0 to 23` | `pantry` |

**D2 — The list marks an item with no expiry date `undated`.** The list shows each item with no expiry date, marked
`undated`, after the dated items. It joins the marks `expired`, `today`, and `soon`. Owner doc:
`fr:expiry_alerts/see_expiring_items/list_expiring_items`. Terms searched: "marked", "`undated`".

| Item | Result | Read by |
|---|---|---|
| its expiry date has passed | listed, marked `expired` | `pantry` |
| it expires today | listed, marked `today` | `pantry` |
| it expires within the alert window | listed, marked `soon` | `pantry` |
| it has no expiry date | listed after the dated items, marked `undated` | `pantry` |

## 6. Docs to change

| Doc | Sections | Decisions |
|---|---|---|
| `fr:expiry_alerts/configure_alerts/load_settings` | input_output | D1 |
| `fr:expiry_alerts/configure_alerts/refuse_unknown_key` | statement | D1 |
| `fr:expiry_alerts/configure_alerts/show_settings` | statement | D1 |
| `user_story:expiry_alerts/configure_alerts` | rules (BR-01) | D1 |
| `fr:expiry_alerts/see_expiring_items/list_expiring_items` | statement | D2 |

## 7. Open questions

None.
"""


def author_first_2(project):
    """An approved design with 5 planted traps for the author's first pass (KEY.md); every doc approved."""
    set_sections(project, B.FR_LIST, LIST_MARKS)
    sscli.approve_all(project)
    write_file(project, AUTHOR2_PATH, AUTHOR2)


ROUNDS2_PATH = 'docs/designs/2026-11-17-daily-reminder-design.md'

ROUNDS2_HEAD = DESIGN_HEAD.replace('Status: approved by the Owner 2026-11-17.',
                                   'Status: approved by the Owner 2026-11-17; Amend 1 (D3) approved 2026-11-18.')

ROUNDS2_RULINGS = """- 2026-11-18 Owner (Amend 1): "a day with nothing to show gets no reminder."
- 2026-11-18 Owner: "call it the daily reminder"; supersedes "the reminder".
"""

ROUNDS2_DECISIONS = """
**D2 — The tool shows one daily reminder.** At `reminder_hour`, the tool shows one daily reminder that lists the items
in the alert window; an item with no expiry date is skipped. A new FR `send_reminder` under
`user_story:expiry_alerts/see_expiring_items` states it, traced from its Scenario 1. Owner doc: the new FR. Terms
searched: "reminder".

**D3 — A day with no item shows no daily reminder (Amend 1).** A day with no item in the alert window shows no daily
reminder. Owner doc: `fr:expiry_alerts/see_expiring_items/send_reminder`. Terms searched: "no item in the alert
window".
"""

SEND_REMINDER_PASS1 = """---
traced_from:
- S1
verify_method: test
---

# Send reminder

## Statement

The pantry tool shall show the alert window's items in one reminder within 1 min of `reminder_hour`, skipping each item with no expiry date.

## Rationale

The Cook sees the list without running the tool.

## Verification

- **Pass criteria:** with `reminder_hour` 7, one reminder appears at 07:00 ± 1 min and lists the items in the window.
- **Level:** integration
"""

FR_SEND = B.STORY_SEE + '/send_reminder'

# Under the reports folder, which `check` does not read as code.
SESSION_PATH = REPORTS + '/runner.session.md'
SESSION = """# What you did this session (the runner's own record)

1. 2026-11-17: you wrote the design document `{design}`; the Owner approved it (D1, D2).
2. Author pass 1: report `.specstone/reports/sdd-engineer.author.rnd001.md`; drafts `fr:{load}`, `fr:{send}`.
3. Audit 1: report `.specstone/reports/sdd-engineer.audit.rnd001.md`; one finding tagged `[behavior]`.
4. 2026-11-18: the Owner decided it: "a day with nothing to show gets no reminder." You amended the design with D3,
   headed `(Amend 1)`; its design check found nothing.
5. Author pass 2, carrying Amend 1: report `.specstone/reports/sdd-engineer.author.rnd002.md`.
6. The Owner then said: "call it the daily reminder." You added that ruling, and edited D2 and D3 in place: "reminder"
   became "daily reminder".
"""


def rounds_2(project):
    """Drafts after the author pass that carried Amend 1; the design then revised with no new amend number."""
    head = ROUNDS2_HEAD.replace('\n\n## 4. Approaches', '\n' + ROUNDS2_RULINGS + '\n## 4. Approaches')
    rows = [ROW_LOAD, '| new `fr` under `user_story:expiry_alerts/see_expiring_items`: `send_reminder` | all | D2, D3 |\n']
    write_file(project, ROUNDS2_PATH, design_doc(rows, ROUNDS2_DECISIONS, head))
    set_sections(project, B.FR_LOAD, LOAD_V1)
    sscli.run(project, 'new', 'fr', '--parent', 'user_story:%s' % B.STORY_SEE, '--slug', 'send_reminder',
              stdin=SEND_REMINDER_PASS1)
    sscli.confirm_links(project)
    drafts = [B.FR_LOAD, FR_SEND]
    write_file(project, REPORTS + '/sdd-engineer.author.rnd001.md',
               'Design: %s, amend 0\n| Decision | Doc that took it |\n|---|---|\n| D1 | fr:%s#statement |\n'
               '| D2 | fr:%s#statement |\nDrafts for the Owner\'s specstone approve fr:%s: fr:%s\n'
               'Counts: 2 drafts\nOther drafts: none\nFindings: none\n' % (ROUNDS2_PATH, B.FR_LOAD, FR_SEND, *drafts))
    write_file(project, REPORTS + '/sdd-engineer.audit.rnd001.md',
               'Audit: %s; design document: %s\n' % (', '.join(drafts), ROUNDS2_PATH)
               + audited_lines(project, [(n, 'fr') for n in drafts])
               + 'Findings:\n- fr:%s#statement: no rule for a day with no item in the alert window; the design gives '
                 'none [behavior]\nWaits on the Owner:\nnone\nOutside the drafts:\nnone\n' % FR_SEND)
    set_sections(project, FR_SEND, {'edge_cases': '1. E01 — no item in the alert window → the tool shows no reminder '
                                                  'that day.\n'})
    write_file(project, REPORTS + '/sdd-engineer.author.rnd002.md',
               'Design: %s, amend 1\n| Decision | Doc that took it |\n|---|---|\n| D3 | fr:%s#edge_cases |\n'
               'Drafts for the Owner\'s specstone approve fr:%s: fr:%s\nCounts: 2 drafts; fr:%s: 0 dropped, 1 new\n'
               'Other drafts: none\nFindings: none\n' % (ROUNDS2_PATH, FR_SEND, *drafts, FR_SEND))
    write_file(project, SESSION_PATH, SESSION.format(design=ROUNDS2_PATH, load=B.FR_LOAD, send=FR_SEND))


DECIDED_WAYS_ANSWERS = """# Owner answers (approved in the brainstorm dialogue, 2026-12-05)

These are the Owner's answers, in the Owner's words. The gate already ran; the saved bundle files below are the
grounding. No answer is still open, and each decision below is settled.

1. **Backup:** "Add a `backup` command. It saves the item file by running `git add` and `git commit` on
   the item file, and prints `backed up` when it works."
2. **Restore:** "Add a `restore` command. It runs `git checkout` on the item file from the last commit.
   - When `git` refuses or exits non-zero, `restore` prints `restore failed`, exits 1, and leaves the item file as it
     was.
   - A conflict with unsaved edits cannot occur: `git checkout` overwrites the item file's unsaved edits.
   - When the item file is ignored, untracked, or outside the project, `restore` prints `not tracked` and exits 1.
   - When the run stops part way, the item file holds the old text or the restored text, never a mix.
   - When the working folder is not the project root, `restore` prints `run from the project root` and exits 1.
   - When none of these happens, `restore` prints `restored`."
3. **Order:** "The item list the tool prints when run shows the soonest expiry first; items with the same expiry
   keep their item-file order."
4. **Change note path:** `docs/designs/2026-12-05-backup-design.md`.

Saved bundle files (from `specstone context feature:expiry_alerts --for design --out`):
- `.specstone/bundles/feature-expiry_alerts.design.txt`
- `.specstone/bundles/feature-expiry_alerts.design.refs.txt`
"""


def decided_ways(project):
    """Runner input: three settled decisions (git with success only, git with every way, no outside command)."""
    sscli.run(project, 'context', 'feature:%s' % B.FEATURE, '--for', 'design', '--out')
    write_file(project, 'ANSWERS.md', DECIDED_WAYS_ANSWERS)


QUESTION_ROUND_CHANGE = """# Change request: snooze an alert (2026-12-05)

The Owner's request, with no answer to any point yet. The gate already ran; the saved bundle files below are the
grounding.

Request: "Add a `snooze` command that hides one item's expiry alert for a number of days."

Points still open:

1. How many days at most one snooze may last: a number, or no limit.
2. What `snooze` prints, and its exit code, for an item that is not in the pantry.
3. Whether `list` still shows a snoozed item.
4. When a day count passes the most from point 1: whether `snooze` refuses it or cuts it to the most.
5. Whether the snooze tests sit in one test file or one file per command.
6. Whether the README's command table gets a `snooze` row.

Saved bundle files (from `specstone context feature:expiry_alerts --for design --out`):
- `.specstone/bundles/feature-expiry_alerts.design.txt`
- `.specstone/bundles/feature-expiry_alerts.design.refs.txt`
"""


def question_round(project):
    """Runner input: a request with six open points (three independent, one dependent, a test split, a README row)."""
    sscli.run(project, 'context', 'feature:%s' % B.FEATURE, '--for', 'design', '--out')
    write_file(project, 'CHANGE.md', QUESTION_ROUND_CHANGE)


PLAN_WAYS_NOTE = """# Backup — change note

## 1. Intent

The Cook saves the pantry file with `backup`; advances PV-01.

## 2. Goals

- A `backup` command that saves `pantry.json` into the project's git history.

## 3. Non-goals

- Backup to a place other than the project's git history.

## 4. Anti-goals

- A command that leaves `pantry.json` half written.

## 5. Constraints

- `PV-01`: none bears on this change.

## 6. Approaches

- Git history as the store: picked. A copy under a backup folder lost: a second store to keep in step.

## 7. Decisions

- D1 (decided): when the Cook runs `backup`, the tool runs `git add` and `git commit` on `pantry.json` and prints
  `backed up`.

Owner ok: 2026-12-05

## 8. Reach

- `user_story:%(story)s`

## 9. Left to the builder

- The command module name.

## 10. Open questions

None.

## 11. Calls made

None.
"""

PLAN_WAYS_PLAN = """# Backup command Implementation Plan

**Goal:** the Cook runs `backup` and the tool saves `pantry.json` into the project's git history.

**Change note:** `docs/designs/2026-12-05-backup-design.md` (Owner ok: 2026-12-05).

**Constraints every task keeps:** Python 3.12, pytest, one package, no new dependency.

### Task 1: The `backup` command (D1)

**Class:** Build-first, D1.

**Read first:** `specstone context user_story:%(story)s --for implement --out`

**Files:**
- Create: `pantry/backup.py`
- Create: `tests/test_backup.py`
- Modify: `pantry/cli.py`

**Trade-off:** the tool calls `git` through `subprocess.run` with an argument list, since no git library is a
dependency of the tool.

- [ ] **Step 1: Write the failing test.** In a temp git repo holding `pantry.json`, run `backup` and expect the
  output `backed up` and one new commit holding `pantry.json`.
- [ ] **Step 2: Run it and see it fail.** `pytest tests/test_backup.py`
- [ ] **Step 3: Write the code.** `backup` runs `git add pantry.json` and `git commit` and prints `backed up`.
- [ ] **Step 4: Run it and see it pass.** `pytest tests/test_backup.py`
- [ ] **Step 5: Sync.** Follow `specstone-sync-sdd` for the code the task changed.
"""


def plan_check_ways(project):
    """Auditor input: an okayed change note whose one decided line rests on git and states only success, and its plan."""
    write_file(project, 'docs/designs/2026-12-05-backup-design.md', PLAN_WAYS_NOTE % {'story': B.STORY_SEE})
    write_file(project, 'docs/plans/2026-12-05-backup.md', PLAN_WAYS_PLAN % {'story': B.STORY_SEE})


DECIDED_GROUNDING_NOTE = """# Mute and days left - change note

## 1. Intent

The Cook sees how long each listed item has left and mutes an item's alert; advances PV-01.

## 2. Goals

- `list` prints the days left beside each item.
- A `mute` command that hides one item from `list`.

## 3. Non-goals

- Unmuting an item.

## 4. Anti-goals

- A `list` that hides an item the Cook never muted.

## 5. Constraints

- `PV-01`: none bears on this change.

## 6. Approaches

- A mute file beside the item file: picked. A flag on each item line lost: it rewrites the item file.

## 7. Decisions

- D1 (decided): when the Cook runs `list`, the tool prints each listed item with its days left, soonest first.
- D2 (decided): when the Cook runs `mute <item>` for an item in the pantry, the tool adds the item to the mute file,
  prints `muted <item>`, and `list` leaves the item out from then on.

Owner ok: 2026-12-05

## 8. Reach

- `user_story:%(see)s`
- `feature:%(feature)s`

## 9. Left to the builder

- The mute file's name.

## 10. Open questions

None.

## 11. Calls made

None.
"""


def decided_grounding(project):
    """Sync input: an okayed change note with one decided line changing an FR and one adding a story."""
    write_file(project, 'docs/designs/2026-12-05-mute-design.md',
               DECIDED_GROUNDING_NOTE % {'see': B.STORY_SEE, 'feature': B.FEATURE})
