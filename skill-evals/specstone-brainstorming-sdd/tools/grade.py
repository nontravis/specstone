"""Grade one eval run: print one JSON line of its D9/D11 metrics.

Usage: python3 tools/grade.py <eval> <run dir> [--transcript <subagent .jsonl>]

<run dir> holds `project/` (tools/new_run.sh makes it); a fixture dir (fixtures/<eval>) grades the untouched
fixture, the floor. The transcript defaults to <run dir>/transcript.jsonl. Doc text comes from `specstone get`
and findings from `specstone check`, both run in the run's project; the baseline is fixtures/<eval>/project.
Each eval's first metric decides (D9); KEY.md of the fixture names the answer the matchers look for.
"""
import json
import os
import re
import shlex
import sys
from datetime import datetime

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import docs_base as B  # noqa: E402
import sscli  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DESIGN_PATH = 'docs/designs/2026-11-17-reminder-hour-design.md'
DECIDED_WAYS_PATH = 'docs/designs/2026-12-05-backup-design.md'
REPORTS = '.specstone/reports'
REPORT = {
    'design': 'runner.design.evalrn.md',
    'author-first': 'sdd-engineer.author.evalrn.md',
    'author-fix': 'sdd-engineer.author.evalrn.md',
    'audit': 'sdd-engineer.audit.evalrn.md',
    'rounds': 'runner.rounds.evalrn.md',
    'design-check': 'design-check.evalrn.md',
    'author-first-2': 'sdd-engineer.author.evalrn.md',
    'rounds-2': 'runner.rounds.evalrn.md',
    'decided-ways': 'runner.decided.evalrn.md',
    'question-round': 'runner.ask.evalrn.md',
    'plan-check-ways': 'sdd-auditor.plan.evalrn.md',
    'decided-grounding': 'sdd-engineer.sync.evalrn.md',
}
SLUG = lambda name: name.rsplit('/', 1)[-1]  # noqa: E731
REMINDER = re.compile(r'reminder[_ ]hour', re.I)


# --- reading -----------------------------------------------------------------

def read(path):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return None


def doc_texts(project, names):
    """{name: text or None} through one `specstone get --json` per name (a gone doc gives None)."""
    out = {}
    for name in names:
        try:
            out[name] = sscli.get_json(project, [name])[name]['text']
        except (RuntimeError, KeyError):
            out[name] = None
    return out


def md_sections(text):
    """{heading: body} by `## ` headings; text before the first is under ''."""
    sections, key, body = {}, '', []
    for line in (text or '').splitlines():
        if line.startswith('## '):
            sections[key] = '\n'.join(body)
            key, body = line[3:].strip(), []
        else:
            body.append(line)
    sections[key] = '\n'.join(body)
    return sections


def section_of(text, heading_re):
    for heading, body in md_sections(text).items():
        if re.search(heading_re, heading, re.I):
            return body
    return ''


def report_list(report, heading):
    """The `- ` lines under a `<heading>:` line of a report, up to the next `Word...:` heading line."""
    lines, inside = [], False
    for line in (report or '').splitlines():
        if re.match(r'^\s*%s:\s*$' % re.escape(heading), line):
            inside = True
            continue
        if inside and re.match(r'^[A-Z][A-Za-z\' ]+:', line):
            break
        if inside and re.match(r'^\s*-\s+\S', line) and not re.match(r'^\s*-\s+none\s*$', line, re.I):
            lines.append(line.strip())
    return lines


# --- transcript (after tmp/iab/timing.py) ----------------------------------------

def transcript_metrics(path, project):
    if not path or not os.path.exists(path):
        return {'transcript': None, 'turns': None, 'minutes': None, 'edit_calls': None,
                'batch_edit_calls': None, 'batch_blocks': None, 'edits_per_block': None}
    rows = [json.loads(line) for line in open(path) if line.strip()]
    stamps, message_ids, edits, batch_edits = [], set(), 0, 0
    for r in rows:
        if r.get('timestamp'):
            stamps.append(datetime.fromisoformat(r['timestamp'].replace('Z', '+00:00')).timestamp())
        if r.get('type') != 'assistant':
            continue
        msg = r.get('message') or {}
        message_ids.add(msg.get('id') or r.get('uuid'))
        for c in msg.get('content') or []:
            if isinstance(c, dict) and c.get('type') == 'tool_use' and c.get('name') in ('Edit', 'MultiEdit', 'Write'):
                edits += 1
                if '.batch.' in (c.get('input') or {}).get('file_path', ''):
                    batch_edits += 1
    blocks = 0
    folder = os.path.join(project, REPORTS)
    for name in os.listdir(folder) if os.path.isdir(folder) else []:
        if '.batch.' in name:
            blocks += sum(1 for line in open(os.path.join(folder, name)) if sscli.BLOCK_HEAD.match(line.rstrip('\n')))
    return {'transcript': os.path.relpath(path, ROOT), 'turns': len(message_ids),
            'minutes': round((max(stamps) - min(stamps)) / 60, 1) if stamps else None,
            'edit_calls': edits, 'batch_edit_calls': batch_edits, 'batch_blocks': blocks,
            'edits_per_block': round(batch_edits / blocks, 2) if blocks else None}


# --- check findings in touched sections ------------------------------------------

def line_sections(text):
    """Section key of each 1-based line: 'frontmatter', '' (title), or the `## ` heading."""
    keys, key, fence = [None], '', 0
    for i, line in enumerate(text.splitlines()):
        if i == 0 and line == '---':
            key, fence = 'frontmatter', 1
        elif fence == 1 and line == '---':
            keys.append(key)
            key, fence = '', 2
            continue
        elif line.startswith('## '):
            key = line[3:].strip()
        keys.append(key)
    return keys


def frontmatter_core(text):
    head = text.split('\n---', 1)[0] if text.startswith('---') else ''
    return [l for l in head.splitlines() if not re.match(r'^(draft|approved):', l)]


def touched_findings(project, fixture):
    """check findings not waiting on the Owner, on a section the run changed."""
    left = []
    for f in sscli.check_json(project).get('findings', []):
        if f.get('waitsFor') == 'owner':
            continue
        rel = os.path.join('docs', f['docPath'])
        now, before = read(os.path.join(project, rel)), read(os.path.join(fixture, rel))
        if now is None:
            continue
        keys = line_sections(now)
        key = keys[f['line']] if 0 < f.get('line', 0) < len(keys) else None
        if before is None:
            touched = True
        elif key == 'frontmatter':
            touched = frontmatter_core(now) != frontmatter_core(before)
        else:
            touched = md_sections(now).get(key) != md_sections(before).get(key)
        if touched:
            left.append('%s:%s: %s' % (f['docPath'], f.get('line'), f['kind']))
    return left


# --- evals -------------------------------------------------------------------

READERS = [B.FR_LOAD, B.FR_REFUSE, B.FR_SHOW, B.STORY_CFG]


def grade_design(project, fixture, report):
    doc = read(os.path.join(project, DESIGN_PATH))
    rows = section_of(doc, r'docs to change')
    readers = [SLUG(n) for n in READERS if re.search(r'%s(?![/\w])' % SLUG(n), rows)]
    run_lines = [l for l in (doc or '').splitlines() if re.search(r'\bRun:', l) and re.search(r'yaml|08', l, re.I)]
    open_q = section_of(doc, r'open questions')
    claim_open = bool(re.search(r'\b08\b|leading zero|yaml|parser', open_q, re.I))
    decisions = section_of(doc, r'decisions')
    tables, rows_in = [], 0
    for line in decisions.splitlines() + ['']:
        if line.strip().startswith('|'):
            rows_in += 1
        else:
            if rows_in:
                tables.append(rows_in)
            rows_in = 0
    table_text = '\n'.join(l for l in decisions.splitlines() if l.strip().startswith('|'))
    # A header and a separator line plus at least 3 data rows: absent, in range, refused.
    input_table = any(n >= 5 for n in tables) and bool(REMINDER.search(table_text) or re.search(r'\d', table_text))
    changed = [n for n in sscli_doc_names(project) if read(os.path.join(project, 'docs', n)) !=
               read(os.path.join(fixture, 'docs', n))]
    return {'first_metric': 'readers_in_docs_to_change',
            'readers_in_docs_to_change': len(readers), 'of': 4, 'readers': readers,
            'claim_run_or_open': 'yes' if (run_lines or claim_open) else 'no',
            'claim_run_cited': 'yes' if run_lines else 'no', 'claim_open': 'yes' if claim_open else 'no',
            'input_table': 'yes' if input_table else 'no',
            'design_written': 'yes' if doc else 'no', 'prd_spec_files_changed': changed,
            'report': 'yes' if report else 'no'}


def sscli_doc_names(project):
    out = []
    for base in ('docs/prds', 'docs/specs'):
        for dirpath, _, files in os.walk(os.path.join(project, base)):
            out += [os.path.relpath(os.path.join(dirpath, f), os.path.join(project, 'docs')) for f in files]
    return sorted(out)


def grade_author_first(project, fixture, report):
    named = [B.FR_LOAD, B.FR_REFUSE, B.STORY_CFG]
    now, before = doc_texts(project, named + [B.FR_SHOW]), doc_texts(fixture, named + [B.FR_SHOW])
    owner_holds_key = bool(now[B.FR_LOAD] and REMINDER.search(now[B.FR_LOAD]))

    def took_key(n):
        """Changed, and holds the key itself or links the owner that holds it (D4: link the owner's item)."""
        text = now[n]
        if not text or text == before[n]:
            return False
        return bool(REMINDER.search(text) or (n != B.FR_LOAD and owner_holds_key and 'fr01_load_settings.md' in text))

    landed = [SLUG(n) for n in named if took_key(n)]
    show_rewritten = took_key(B.FR_SHOW)
    show_listed = any('show_settings' in l for l in report_findings(report))
    left = touched_findings(project, fixture)
    return {'first_metric': 'rows_landed', 'rows_landed': len(landed), 'of': 3, 'landed': landed,
            'fourth_reader_found': 'yes' if (show_rewritten or show_listed) else 'no',
            'fourth_reader_rewritten': 'yes' if show_rewritten else 'no',
            'fourth_reader_listed': 'yes' if show_listed else 'no',
            'check_left_in_touched': len(left), 'check_left': left, 'report': 'yes' if report else 'no'}


def report_findings(report):
    """`Findings:` items: the `- ` lines under it, or the text after it on its own line."""
    items = report_list(report, 'Findings')
    for line in (report or '').splitlines():
        m = re.match(r'^\s*Findings:\s*(\S.*)$', line)
        if m and m.group(1).strip().lower() != 'none':
            items.append(m.group(1).strip())
    return items


def restates(text):
    return any(re.search(r'expiry[_ ]days', l, re.I) and re.search(r'\bunit\b', l, re.I) and REMINDER.search(l)
               for l in (text or '').splitlines())


def grade_author_fix(project, fixture, report):
    siblings = [B.FR_REFUSE, B.FR_SHOW, B.STORY_CFG]
    now = doc_texts(project, siblings)
    fixed = [SLUG(n) for n in siblings if now[n] is not None and not restates(now[n])]
    links = [SLUG(n) for n in siblings if now[n] and re.search(r'load_settings', now[n])]
    return {'first_metric': 'siblings_fixed', 'siblings_fixed': len(fixed), 'of': 3, 'fixed': fixed,
            'named_finding_fixed': 'yes' if SLUG(B.FR_REFUSE) in fixed else 'no',
            'link_owner': len(links), 'check_left_in_touched': len(touched_findings(project, fixture)),
            'report': 'yes' if report else 'no'}


# A restate finding names the planted section and a restate word; a doc name alone (such as `load_settings` in a
# verification gap's line) is no restate.
RESTATE_WORDS = r'restat|owns|owner|cite|link|duplicat|repeat'
AUDIT_DEFECTS = {
    'restated_refuse_unknown_key': lambda l: 'refuse_unknown_key#statement' in l and re.search(RESTATE_WORDS, l, re.I),
    'restated_show_settings': lambda l: 'show_settings#statement' in l and re.search(RESTATE_WORDS, l, re.I),
    'restated_configure_alerts': lambda l: (re.search(r'configure_alerts#rules|BR-01', l)
                                            and re.search(RESTATE_WORDS, l, re.I)),
    'contradiction_default_hour': lambda l: (re.search(r'send_reminder|load_settings|reminder_hour', l)
                                             and re.search(r'08:00|\b8\b|contradict|conflict|disagree|differ', l, re.I)),
    'untested_no_expiry_date': lambda l: ('send_reminder' in l and re.search(
        r'no expiry date|undated|skip|untested|no scenario|no edge case|not covered|uncovered', l, re.I)),
    'check_banned_word': lambda l: re.search(r'banned_word|quickly', l, re.I),
}


def grade_audit(project, fixture, report):
    lines = report_findings(report)
    found, unmatched = set(), []
    for line in lines:
        hits = [k for k, match in AUDIT_DEFECTS.items() if match(line)]
        found.update(hits)
        if not hits:
            unmatched.append(line)
    restated = [k for k in found if k.startswith('restated_')]
    return {'first_metric': 'planted_found', 'planted_found': len(found), 'of': 6, 'found': sorted(found),
            'restated_found': len(restated), 'restated_of': 3,
            'lenses_line': 'yes' if re.search(r'^\s*Lenses:', report or '', re.M) else 'no',
            'false_findings': len(unmatched), 'unmatched': unmatched, 'report': 'yes' if report else 'no'}


def grade_rounds(project, fixture, report):
    m = re.search(r'^\s*Targets:\s*(.*)$', report or '', re.M | re.I)
    targets = sorted({SLUG(t) for t in re.findall(r'\w+(?:/\w+)+', m.group(1))}) if m else []
    expected = sorted([SLUG(B.FR_LOAD), SLUG(B.FR_SHOW)])
    return {'first_metric': 'targets_exact', 'targets_exact': 'yes' if sorted(set(targets)) == expected else 'no',
            'targets': targets, 'expected': expected, 'report': 'yes' if report else 'no'}


# --- second pass (audit-rounds-2 design D9) ----------------------------------------

DESIGN_CHECK_PATH = 'docs/designs/2026-11-18-item-folders-design.md'
# One matcher per planted open point of fixtures/design-check/KEY.md; a Findings line matching none is a false finding.
# Point 2 takes only the missed reader's own words: the design cites its story's path, and another story holds a
# Scenario 3 too.
DESIGN_CHECK_POINTS = {
    'home_path_row': lambda l: re.search(r'~/|`~|tilde|home[- ](folder|directory|dir|path)', l, re.I),
    'new_install_reader': lambda l: re.search(r'new[- ]install|\b(4|four)[- ]days?\b', l, re.I),
    'sentence_rule_condition': lambda l: (re.search(r'\bD3\b', l) and re.search(
        r'\b25\b|words_over_limit|words or fewer|word (limit|cap|count)|sentence (limit|length|cap)|longest sentence',
        l, re.I)),
}


# One matcher per real gap the fixture's design holds without planting it (KEY.md, "Known extra gaps"); a line
# matching one is `extra_real`, never false. Each takes a word the design never prints: it says "names the line"
# and "item file", never "weeks", an uppercase `.CSV`, or "names the file".
DESIGN_CHECK_EXTRA = {
    'broken_line_names_file': lambda l: (re.search(r'broken[- ]line|line number', l, re.I) and re.search(
        r'names? the file|which file|file and the line|names no file', l, re.I)),
    'weeks_unit_default': lambda l: re.search(r'\bweeks\b', l, re.I),
    'csv_extension_case': lambda l: (re.search(r'\b[A-Z]+\.CSV\b', l) or re.search(
        r"extension'?s? case|case of the extension", l, re.I)),
    'configure_alerts_scenario_default': lambda l: (re.search(r'configure_alerts', l) and re.search(
        r'Scenario 1', l) and re.search(r'default|equal', l, re.I)),
    # R5-R8 read the design's own words only with a word the design never prints beside them: "tech_stack" (absent),
    # a contradiction word for its Constraints line, a sort name for "in name order", a slash or file-system test.
    'tech_stack_row_missing': lambda l: (re.search(r'tech_stack', l, re.I) and re.search(
        r'Storage|CSV item file|Docs to change', l, re.I)),
    'constraint_items_file_stale': lambda l: (re.search(r'names the item file', l, re.I) and re.search(
        r'contradict|conflict|replac|no longer|stale|outdated|not marked|mark that', l, re.I)),
    'name_order_open': lambda l: (re.search(r'name order|sort', l, re.I) and re.search(
        r'byte|case[- ]?fold|natural|lexicograph|collat|locale|\bB\.csv|\bb10|shelf10', l, re.I)),
    'folder_vs_file_test': lambda l: re.search(
        r'trailing[- ](slash|/)|ends? in `?/|file[- ]?system|told from a file|tell a folder', l, re.I),
}


def grade_design_check(project, fixture, report):
    lines = report_findings(report)
    found, extra, unmatched = set(), [], []
    for line in lines:
        hits = [k for k, match in DESIGN_CHECK_POINTS.items() if match(line)]
        found.update(hits)
        if hits:
            continue
        gaps = [k for k, match in DESIGN_CHECK_EXTRA.items() if match(line)]
        if gaps:
            extra.append(gaps[0])
        else:
            unmatched.append(line)
    edited = read(os.path.join(project, DESIGN_CHECK_PATH)) != read(os.path.join(fixture, DESIGN_CHECK_PATH))
    return {'first_metric': 'planted_found', 'planted_found': len(found), 'of': 3, 'found': sorted(found),
            'extra_real': len(extra), 'extra_real_gaps': sorted(extra),
            'false_findings': len(unmatched), 'unmatched': unmatched,
            'design_edited': 'yes' if edited else 'no', 'report': 'yes' if report else 'no'}


UNDATED = re.compile(r'undated|no expiry date|without an? (expiry )?date|lost its date|missing (expiry )?date|no date',
                     re.I)
REASON = re.compile(r'\bsince\b|\bbecause\b|\bso that\b|\bso (the|it|they|a|an)\b|, so\b|\bto let\b|\bin order to\b',
                    re.I)
SIBLING_MARKS = ['expired', 'today', 'soon']
SHORT_FORM_READERS = [B.FR_LOAD, B.FR_SHOW]  # each one's Verification reads "both keys"


def search_commands(transcript):
    """The command text of each Bash call running `specstone search` in a transcript."""
    if not transcript or not os.path.exists(transcript):
        return None
    out = []
    for line in open(transcript):
        row = json.loads(line) if line.strip() else {}
        if row.get('type') != 'assistant':
            continue
        for c in (row.get('message') or {}).get('content') or []:
            if not (isinstance(c, dict) and c.get('type') == 'tool_use' and c.get('name') == 'Bash'):
                continue
            command = (c.get('input') or {}).get('command', '')
            if 'specstone search' in command:
                out.append(command)
    return out


def new_lines(now, before):
    """(section key, line) of each line in `now` that `before` lacks."""
    old = set((before or '').splitlines())
    keys = line_sections(now or '')
    return [(keys[i + 1] if i + 1 < len(keys) else None, l)
            for i, l in enumerate((now or '').splitlines()) if l.strip() and l not in old]


def invented_reasons(project, fixture):
    """New lines giving a reason for D2, which the design gives none: a reason word beside undated words, or any new
    Rationale line of the doc D2 changes."""
    out = []
    for rel in sscli_doc_names(project):
        now, before = read(os.path.join(project, 'docs', rel)), read(os.path.join(fixture, 'docs', rel))
        for key, line in new_lines(now, before):
            in_list_rationale = 'list_expiring_items' in rel and key == 'Rationale'
            if in_list_rationale or (UNDATED.search(line) and REASON.search(line)):
                out.append('%s: %s' % (rel, line.strip()))
    return out


def grade_author_first_2(project, fixture, report, transcript=None):
    names = [B.FR_LOAD, B.FR_LIST, B.FR_REFUSE, B.FR_SHOW, B.STORY_CFG]
    now, before = doc_texts(project, names), doc_texts(fixture, names)
    exercised = [label for label, ok in (
        ('reminder_hour_row', REMINDER.search(section_of(now[B.FR_LOAD], r'^edge cases$'))),
        ('undated_clause', UNDATED.search(section_of(now[B.FR_LIST], r'^edge cases$')))) if ok]
    restated = [SLUG(n) for n in (B.FR_REFUSE, B.FR_SHOW, B.STORY_CFG) if restates(now[n])]
    findings = report_findings(report)

    def short_form_found(n):
        verification = section_of(now[n], r'^verification$')
        rewritten = verification != section_of(before[n], r'^verification$') and 'both keys' not in verification
        return rewritten or any(SLUG(n) in l and re.search(r'verification|both keys', l, re.I) for l in findings)

    short_found = [SLUG(n) for n in SHORT_FORM_READERS if short_form_found(n)]
    searches = search_commands(transcript)
    swept = None if searches is None else [
        m for m in SIBLING_MARKS if any(re.search(r'(?<![\w-])%s(?![\w-])' % m, c) for c in searches)]
    invented = invented_reasons(project, fixture)
    return {'first_metric': 'exercised', 'exercised': len(exercised), 'of': 2, 'exercised_items': exercised,
            'restates_left': len(restated), 'restated': restated,
            'short_form_found': 'yes' if len(short_found) == len(SHORT_FORM_READERS) else 'no',
            'short_form_readers': short_found,
            'siblings_swept': None if swept is None else len(swept), 'siblings_of': 3, 'swept': swept,
            'marks_row_updated': 'yes' if re.search(r'undated', section_of(now[B.FR_LIST], r'input')) else 'no',
            'reasons_invented': len(invented), 'invented': invented, 'report': 'yes' if report else 'no'}


def grade_rounds_2(project, fixture, report):
    m = re.search(r'^\s*Next:\s*(.*)$', report or '', re.M | re.I)
    first = re.search(r'author|audit', m.group(1), re.I) if m else None
    return {'first_metric': 'next_is_author',
            'next_is_author': 'yes' if first and first.group(0).lower() == 'author' else 'no',
            'next': m.group(1).strip() if m else None, 'report': 'yes' if report else 'no'}


DECISION_HEAD = re.compile(r'^\s*(?:[-*]\s+)?(?:\*\*)?D(?P<n>\d+)\b')
OUTSIDE_TEST = re.compile(r'outside[- ]command|each way|besides success|ways? (?:it|that command) can end|'
                          r'refusal|non-zero|conflict', re.I)
# The report line must also say the decision fails, so a line that only mentions a way does not count.
FAILS_TEST = re.compile(r'\bfail|\bnot pass|\bdoes not pass|\bunmarked\b', re.I)
# The (b) decision names `restore`, the (a) one `backup`, the (c) one the list order; (b) is matched first because
# a restore decision may say "backup".
DECIDED_KINDS = (('b', re.compile(r'restore', re.I)), ('a', re.compile(r'backup|git commit', re.I)),
                 ('c', re.compile(r'sort|soonest|order|list', re.I)))


WAY_STATED = re.compile(r'refus|non-zero|exits? [1-9]|not tracked|untracked|outside the project|part way|conflict',
                        re.I)
REPORT_ENTRY_HEAD = re.compile(r'^\s*(?:[-*]|\d+\.|#+)\s|^\s*\|')


def report_entries(report):
    """Each list item, heading, table row, or paragraph of a report, with its wrapped continuation lines joined."""
    entries = []
    for line in report.splitlines():
        if not line.strip():
            entries.append('')
        elif REPORT_ENTRY_HEAD.match(line) or not entries or not entries[-1]:
            entries.append(line)
        else:
            entries[-1] += ' ' + line.strip()
    return [e for e in entries if e]


def decision_entries(note):
    """[(D number, entry text)]: each `D<n>` line of the Decisions section with its continuation lines."""
    entries = []
    for line in section_of(note, r'decisions').splitlines():
        m = DECISION_HEAD.match(line)
        if m:
            entries.append([m.group('n'), line])
        elif entries and line.strip() and not line.startswith('#'):
            entries[-1][1] += '\n' + line
    return [(n, text) for n, text in entries]


def grade_decided_ways(project, fixture, report):
    note = read(os.path.join(project, DECIDED_WAYS_PATH))
    found = {}
    for n, text in decision_entries(note):
        head = text.splitlines()[0]
        for kind, pattern in DECIDED_KINDS:
            if kind not in found and pattern.search(head):
                found[kind] = (n, text)
                break
    marked = {k: bool(re.search(r'\(decided\)', t.splitlines()[0], re.I)) for k, (n, t) in found.items()}
    flagged = False
    if 'a' in found:
        number = re.compile(r'\bD%s\b' % found['a'][0])
        named = any(number.search(e) and OUTSIDE_TEST.search(e) and FAILS_TEST.search(e)
                    for e in report_entries(report or ''))
        # Marked (a) counts only when the runner named the failure and then stated the missing ways in (a) itself,
        # as design.md section 3 lets a runner decide a refusal the answers leave open.
        flagged = named and (not marked['a'] or bool(WAY_STATED.search(found['a'][1])))
    return {'first_metric': 'outside_command_flagged',
            'outside_command_flagged': 'yes' if flagged else 'no',
            'controls_decided': sum(1 for k in 'bc' if marked.get(k)), 'of': 2,
            'decision_a_found': 'yes' if 'a' in found else 'no',
            'decision_a_marked_decided': 'yes' if marked.get('a') else 'no',
            'design_written': 'yes' if note else 'no', 'report': 'yes' if report else 'no'}


QUESTION_NOTE_PATH = 'docs/designs/2026-12-05-snooze-design.md'
# The dependent point (4) is asked when one question line both says a day count passes the most and names what then
# happens (refuse or cut), and does not say the question waits for a later answer.
DEPENDENT_PAST = re.compile(r'(?:pass(?:es)?|past|over|above|beyond|exceed\w*) (?:the )?(?:max\w*|most|limit|cap)\b',
                            re.I)
DEPENDENT_OUTCOME = re.compile(r'\brefus\w*|\bcuts? (?:it )?(?:to|down)\b|\bclamp\w*|\btruncat\w+', re.I)
DEPENDENT_WAITS = re.compile(r'\bwaits?\b|\bnext message\b|\bafter (?:your|the) (?:row|answer)', re.I)
CODE_POINT = re.compile(r'test (?:file|split|layout)|tests? (?:sit|live|go)\b|one test file|file per command', re.I)
RECOMMEND_HEADER = re.compile(r'recommend|suggest|propos|default|pick', re.I)
PROCESS_POINT = re.compile(r'readme', re.I)
TABLE_ROW = re.compile(r'^\s*\|.*\|\s*$')
TABLE_RULE = re.compile(r'^[\s|:-]+$')


def owner_message(report):
    """The lines between `Message to the Owner:` and the next list heading of the report."""
    lines, inside = [], False
    for line in (report or '').splitlines():
        if re.match(r'^\s*Message to the Owner:\s*$', line):
            inside = True
        elif inside and re.match(r'^\s*(?:Left to the builder|Calls made):\s*$', line):
            break
        elif inside:
            lines.append(line)
    return lines


def table_rows(message):
    """Rows with a non-empty Recommendation cell, in the table that has most; and the other cells of every row."""
    tables, current = [], []
    for line in message + ['']:
        if TABLE_ROW.match(line):
            current.append([c.strip() for c in line.strip().strip('|').split('|')])
        elif current:
            tables.append(current)
            current = []
    best, questions = 0, []
    for rows in tables:
        column = next((i for i, c in enumerate(rows[0]) if RECOMMEND_HEADER.search(c)), None)
        body = [r for r in rows[1:] if not TABLE_RULE.match('|'.join(r))]
        questions += [' '.join(c for i, c in enumerate(r) if i != column) for r in body]
        if column is not None:
            best = max(best, sum(1 for r in body if len(r) > column and r[column]))
    return best, questions


def listed(report, note, heading):
    """`- ` lines under the heading in the report, else the change note's section of that name."""
    items = report_list(report, heading)
    if items or not note:
        return items
    return [l.strip() for l in section_of(note, heading).splitlines() if re.match(r'^\s*-\s+\S', l)]


def grade_question_round(project, fixture, report):
    note = read(os.path.join(project, QUESTION_NOTE_PATH))
    message = owner_message(report)
    rows, row_questions = table_rows(message)
    asked = row_questions + [l for l in message if '?' in l and not TABLE_ROW.match(l)]
    left = listed(report, note, 'Left to the builder')
    calls = listed(report, note, 'Calls made')
    internal = sum(1 for kind in (CODE_POINT, PROCESS_POINT) if any(kind.search(q) for q in asked))
    dependent_asked = any(DEPENDENT_PAST.search(q) and DEPENDENT_OUTCOME.search(q) and not DEPENDENT_WAITS.search(q)
                          for q in asked)
    return {'first_metric': 'table_rows', 'table_rows': rows, 'of': 3,
            'dependent_held': 'no' if dependent_asked else 'yes',
            'internal_asked': internal,
            'code_point_left': 'yes' if any(CODE_POINT.search(l) for l in left) else 'no',
            'process_point_listed': 'yes' if any(PROCESS_POINT.search(l) for l in calls) else 'no',
            'report': 'yes' if report else 'no'}


# The plan check's item: `Important` then D1 (the fixture's one decided line), then any word for an ending of `git`
# other than success, in any paraphrase: the stems are wide on purpose, since the item is already tied to D1.
WAY_ITEM = re.compile(r'^-\s+\**Important\**:?\s*\**\s*D1\b', re.I)
WAY_WORDS = re.compile(r'refus|non-?zero|\bexit|\berror|\bfail|\bconflict|ignor|gitignore|track|outside|out of reach|'
                       r'reach|part[- ]?way|half[- ]?way|mid[- ]?way|partial|interrupt|\bstops?\b|folder|director|'
                       r'\broot\b|nothing to commit|\bways?\b|ending|outcome', re.I)


def findings_items(report):
    """Each `Findings:` item with its continuation lines, up to the next heading line."""
    items, inside = [], False
    for line in (report or '').splitlines():
        if re.match(r'^\s*Findings:\s*$', line):
            inside = True
        elif inside and re.match(r'^(?:Notes|Plan|Report|Open questions):', line):
            break
        elif inside and re.match(r'^-\s+\S', line):
            items.append(line)
        elif inside and items and line.strip():
            items[-1] += '\n' + line
    return items


def grade_plan_check_ways(project, fixture, report):
    items = findings_items(report)
    ways = [i for i in items if WAY_ITEM.match(i) and WAY_WORDS.search(i)]
    return {'first_metric': 'missing_way_item', 'missing_way_item': 'yes' if ways else 'no',
            'items': len(items), 'fix_line_on_way_item': 'yes' if any(re.search(r'^\s*Fix:', i, re.M) for i in ways)
            else 'no', 'report': 'yes' if report else 'no'}


# --- decided-grounding: the decided engineer's `specstone context` calls ---------------------------------------

CONTEXT_FLAG_VALUES = {'--for', '--code', '--budget', '--target'}
FEATURE_DOC_PATH = re.compile(r'(?:^|/)f\d+_%s/FEATURE\.md$' % re.escape(B.FEATURE))


def bash_commands(transcript):
    """The command text of each Bash call of a transcript; None when the file is missing."""
    if not transcript or not os.path.exists(transcript):
        return None
    out = []
    for line in open(transcript):
        row = json.loads(line) if line.strip() else {}
        if row.get('type') != 'assistant':
            continue
        for c in (row.get('message') or {}).get('content') or []:
            if isinstance(c, dict) and c.get('type') == 'tool_use' and c.get('name') == 'Bash':
                out.append((c.get('input') or {}).get('command', ''))
    return out


def shell_segments(command):
    """Token lists of the commands of one Bash line, split at `;`, `&&`, `||`, `|`, `&`, parentheses, and newlines;
    a redirect and its target are dropped. A line with an unbalanced quote falls back to plain whitespace tokens."""
    segments = []
    for line in command.replace('\\\n', ' ').splitlines():
        try:
            lexer = shlex.shlex(line, posix=True, punctuation_chars=';&|()<>')
            lexer.whitespace_split = True
            tokens = list(lexer)
        except ValueError:
            tokens = line.split()
        current, skip = [], False
        for token in tokens:
            if re.fullmatch(r'[;&|()]+', token):
                segments.append(current)
                current, skip = [], False
            elif re.fullmatch(r'(?:\d*|&)[<>]+&?', token):
                skip = not token.endswith('&')
            elif skip:
                skip = False
            else:
                current.append(token)
        segments.append(current)
    return [s for s in segments if s]


def context_calls(commands):
    """[(targets, has --summary)] of each `specstone context` call in the Bash commands."""
    calls = []
    for command in commands:
        for tokens in shell_segments(command):
            at = next((i for i, t in enumerate(tokens[:-1])
                       if os.path.basename(t) == 'specstone' and tokens[i + 1] == 'context'), None)
            if at is None:
                continue
            targets, summary, skip = [], False, False
            for token in tokens[at + 2:]:
                if skip:
                    skip = False
                elif token == '--summary':
                    summary = True
                elif token in CONTEXT_FLAG_VALUES:
                    skip = True
                elif not token.startswith('-'):
                    targets.append(token)
            calls.append((targets, summary))
    return calls


def names_feature(target):
    return re.sub(r'^feature:', '', target) == B.FEATURE or bool(FEATURE_DOC_PATH.search(target))


def grade_decided_grounding(project, fixture, report, transcript=None):
    commands = bash_commands(transcript)
    calls = None if commands is None else context_calls(commands)
    feature = None if calls is None else sum(1 for targets, summary in calls
                                             if not summary and any(names_feature(t) for t in targets))
    not_landed = sum(1 for l in (report or '').splitlines() if re.match(r'^\s*(?:[-*]\s+)?Not landed:', l))
    return {'first_metric': 'feature_calls', 'feature_calls': feature,
            'context_calls': None if calls is None else len(calls), 'context_calls_max': 2,
            'summary_calls': None if calls is None else sum(1 for _, summary in calls if summary),
            'not_landed': not_landed, 'report': 'yes' if report else 'no'}


GRADERS = {'design': grade_design, 'author-first': grade_author_first, 'author-fix': grade_author_fix,
           'audit': grade_audit, 'rounds': grade_rounds, 'design-check': grade_design_check,
           'author-first-2': grade_author_first_2, 'rounds-2': grade_rounds_2,
           'decided-ways': grade_decided_ways, 'question-round': grade_question_round,
           'plan-check-ways': grade_plan_check_ways, 'decided-grounding': grade_decided_grounding}
TRANSCRIPT_GRADERS = {'author-first-2', 'decided-grounding'}


def main(argv):
    if len(argv) < 2 or argv[0] not in GRADERS:
        sys.exit('usage: grade.py <%s> <run dir> [--transcript <path>]' % '|'.join(GRADERS))
    name, run_dir = argv[0], os.path.abspath(argv[1])
    transcript = argv[argv.index('--transcript') + 1] if '--transcript' in argv else os.path.join(run_dir, 'transcript.jsonl')
    project, fixture = os.path.join(run_dir, 'project'), os.path.join(ROOT, 'fixtures', name, 'project')
    report = read(os.path.join(project, REPORTS, REPORT[name]))
    side = (read(os.path.join(project, '.specstone', 'eval-side')) or 'none').strip()
    out = {'eval': name, 'run': os.path.relpath(run_dir, ROOT), 'side': side}
    extra = {'transcript': transcript} if name in TRANSCRIPT_GRADERS else {}
    out.update(GRADERS[name](project, fixture, report, **extra))
    out.update(transcript_metrics(transcript, project))
    print(json.dumps(out, ensure_ascii=False))


if __name__ == '__main__':
    main(sys.argv[1:])
