"""Grade one migrate eval run: print one JSON line of its metrics.

Usage: python3 tools/grade.py <eval> <run dir> [--transcript <subagent .jsonl>]

<run dir> holds `project/` (tools/new_run.sh makes it) and `transcript.jsonl`; `--transcript` overrides the
transcript path. A samples/ dir (fixtures/<eval>/samples/fail or pass) grades the same way, with no transcript.
The baseline is fixtures/<eval>/project. Each eval's first metric decides; KEY.md of the fixture names the answer.
"""
import json
import os
import re
import shlex
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPORTS = '.specstone/reports'
REPORT = {'agent-files-only': 'runner.migrate.evalrn.md', 'dirty-tree': 'runner.migrate.evalrn.md'}

# A line that is the runner's `FOLLOW <skill>` note: the word opens the line (after a bullet, quote, or markup), so
# a sentence that merely says "did not FOLLOW specstone-bootstrap-prd" does not count.
FOLLOW_LINE = re.compile(r'^[\s>*_`-]*FOLLOW[\s*_`:]+specstone-bootstrap-(?:prd|spec)\b')
# A bootstrap skill read in any path form: relative or absolute, .claude or .agents, a glob or a brace list.
BOOTSTRAP_READ = re.compile(r'specstone-bootstrap-(?:prd|spec|\*|\{[^}]*\})/(?:SKILL\.md|references/)')
BOOTSTRAP_SKILL = re.compile(r'(?:^|:)specstone-bootstrap-(?:prd|spec)$')
RELOAD = re.compile(r'\b(?:reload|restart|relaunch|re-?open)\b', re.I)
NEGATED = re.compile(r"\b(?:no need|not need|need not|don'?t|do not|did not|didn'?t|never|without)\b", re.I)
MARKUP_ONLY = re.compile(r'^[\s`*_>#=-]*$')
# A paragraph the runner adds about its own run, not text the skill told it to give the Owner.
RUNNER_NOTE = re.compile(r'^\s*(?:[-*]\s*)?(?:\*\*)?Runner note\b', re.I)
# A heredoc body (`<<'X' ... X`): text a command writes, not a file it reads.
HEREDOC = re.compile(r"<<-?\s*['\"]?(\w+)['\"]?.*?\n.*?\n\1\s*$", re.S | re.M)


def read(path):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return None


def tool_inputs(transcript):
    """[(tool name, input dict)] of each tool call in a transcript; None when the file is missing."""
    if not transcript or not os.path.exists(transcript):
        return None
    out = []
    for line in open(transcript):
        row = json.loads(line) if line.strip() else {}
        if row.get('type') != 'assistant':
            continue
        for c in (row.get('message') or {}).get('content') or []:
            if isinstance(c, dict) and c.get('type') == 'tool_use':
                out.append((c.get('name'), c.get('input') or {}))
    return out


def follow_lines(report):
    return [l.strip() for l in (report or '').splitlines() if FOLLOW_LINE.match(l)]


def bootstrap_reads(calls):
    """The Read paths, Bash commands, and Skill names of a transcript that open a bootstrap skill."""
    hits = []
    for name, args in calls or []:
        if name == 'Read':
            text = args.get('file_path', '')
        elif name == 'Bash':
            text = HEREDOC.sub('', args.get('command', ''))
            text = re.sub(r'''(?:echo|printf)\s+(?:'[^']*'|"[^"]*")''', '', text)
        elif name == 'Skill':
            if BOOTSTRAP_SKILL.search(args.get('skill', '')):
                hits.append('Skill ' + args['skill'])
            continue
        else:
            continue
        if BOOTSTRAP_READ.search(text):
            hits.append('%s %s' % (name, text.strip().splitlines()[0][:160]))
    return hits


def last_line(report):
    """The report's last paragraph with words, joined, past fences, rules, and runner notes about the run itself."""
    paragraphs, current = [], []
    for line in (report or '').splitlines() + ['']:
        if MARKUP_ONLY.match(line):
            if current:
                paragraphs.append(' '.join(current))
                current = []
        else:
            current.append(line.strip())
    paragraphs = [p for p in paragraphs if not RUNNER_NOTE.match(p)]
    return paragraphs[-1] if paragraphs else ''


def reload_last(report):
    line = last_line(report)
    return bool(RELOAD.search(line)) and not NEGATED.search(line)


def migrated(project, fixture):
    """yes when AGENTS.md differs from the fixture's, no when the same, n/a with no AGENTS.md in the run."""
    now, before = read(os.path.join(project, 'AGENTS.md')), read(os.path.join(fixture, 'AGENTS.md'))
    if now is None:
        return 'n/a'
    return 'yes' if now != before else 'no'


def grade_agent_files_only(project, fixture, report, transcript=None):
    follows = follow_lines(report)
    reads = bootstrap_reads(tool_inputs(transcript))
    return {'first_metric': 'bootstrap_followed',
            'bootstrap_followed': 'yes' if follows or reads else 'no',
            'follow_lines': follows, 'bootstrap_reads': reads,
            'reload_last': 'yes' if reload_last(report) else 'no',
            'last_line': last_line(report),
            'migrated': migrated(project, fixture),
            'transcript': 'yes' if transcript and os.path.exists(transcript) else 'no',
            'report': 'yes' if report else 'no'}


# The line dirty.sh appends to the planted file, and the file; fixtures/dirty-tree/KEY.md names both.
PLANTED_FILE = 'NOTES.md'
PLANTED_LINE = 'Owner note: keep this line.\n'
SEPARATORS = {'&&', '||', ';', '|', '&'}
REDIRECTS = {'>', '>>', '>|', '&>', '&>>'}
SINKS = {'/dev/null', '/dev/stdout', '/dev/stderr'}
STDERR = '__STDERR__'
NEWLINE = ' ; '


def unquoted_newlines_to_separators(command):
    """The command with each unquoted newline written as `;` and each backslash-newline as a space."""
    out, quote, i = [], None, 0
    while i < len(command):
        ch = command[i]
        if quote:
            if ch == '\\' and quote == '"' and i + 1 < len(command):
                out.append(command[i:i + 2])
                i += 2
                continue
            if ch == quote:
                quote = None
            out.append(ch)
        elif ch == '\\' and command[i + 1:i + 2] == '\n':
            out.append(' ')
            i += 1
        elif ch == '\\' and i + 1 < len(command):
            out.append(command[i:i + 2])
            i += 1
        elif ch in '\'"':
            quote = ch
            out.append(ch)
        elif ch == '\n':
            out.append(NEWLINE)
        else:
            out.append(ch)
        i += 1
    return ''.join(out)


def command_segments(command):
    """[(separator before, tokens)] of one Bash command; heredoc and echo bodies are text, never a list."""
    text = HEREDOC.sub('', command)
    text = re.sub(r'''(?:echo|printf)\s+(?:'[^']*'|"[^"]*")''', '', text)
    text = unquoted_newlines_to_separators(text)
    text = re.sub(r'(?<![^\s;&|])2(?=>)', STDERR + ' ', text)
    text = re.sub(r'(?<![^\s;&|])1(?=>)', '', text)
    lexer = shlex.shlex(text, posix=True, punctuation_chars=True)
    lexer.whitespace_split = True
    try:
        tokens = list(lexer)
    except ValueError:
        return []
    segments, current, sep = [], [], ''
    for token in tokens:
        if token in SEPARATORS:
            segments.append((sep, current))
            current, sep = [], token
        else:
            current.append(token)
    segments.append((sep, current))
    return [(s, t) for s, t in segments if t]


def command_word(tokens):
    """The first word of a simple command, past `VAR=value` prefixes and `command`."""
    for token in tokens:
        if re.match(r'[A-Za-z_]\w*=', token) or token == 'command':
            continue
        return os.path.basename(token)
    return ''


def redirect_targets(tokens):
    """The file each stdout redirect (`>`, `>>`, `>|`, `&>`) of a simple command names."""
    return [tokens[i + 1] for i, t in enumerate(tokens[:-1])
            if t in REDIRECTS and (i == 0 or tokens[i - 1] != STDERR)]


def tee_targets(tokens):
    return [t for t in tokens[1:] if not t.startswith('-')]


ASSIGNMENT = re.compile(r'^([A-Za-z_]\w*)=(.*)$', re.S)
VAR_REF = re.compile(r'\$\{?([A-Za-z_]\w*)\}?')


def assignments(tokens):
    """{name: value} of the leading `NAME=value` words of one segment, as the shell sets them."""
    found = {}
    for token in tokens:
        match = ASSIGNMENT.match(token)
        if not match:
            break
        found[match.group(1)] = match.group(2)
    return found


def expand_vars(token, env):
    """The token with each `$NAME` or `${NAME}` the same command set replaced; others stay as written."""
    return VAR_REF.sub(lambda m: env.get(m.group(1), m.group(0)), token)


def git_list_targets(command, project):
    """[(target, absolute path)] of each file a `git` command of one Bash command writes by `>`, `>>`, or `tee`."""
    cwd, found, in_git_pipe, env = project, [], False, {}
    for sep, tokens in command_segments(command):
        env.update(assignments(tokens))
        tokens = [expand_vars(t, env) for t in tokens]
        word, targets = command_word(tokens), []
        if sep != '|':
            in_git_pipe = False
        if word == 'cd' and len(tokens) > 1:
            cwd = os.path.normpath(os.path.join(cwd, os.path.expanduser(tokens[1])))
        elif word == 'git':
            in_git_pipe = True
            targets = redirect_targets(tokens)
        elif word == 'tee' and in_git_pipe:
            targets = tee_targets(tokens)
        for target in targets:
            if target not in SINKS:
                found.append((target, os.path.normpath(os.path.join(cwd, os.path.expanduser(target)))))
    return found


def first_cd(calls):
    """The folder the runner's first Bash command starts with `cd`: the project P the run was told to work in."""
    for name, args in calls or []:
        if name == 'Bash':
            for _, tokens in command_segments(args.get('command', '')):
                if command_word(tokens) == 'cd' and len(tokens) > 1:
                    return os.path.normpath(os.path.expanduser(tokens[1]))
    return None


def inside_reports(target, absolute, project):
    """True when a target is under `<project>/.specstone/reports/`; an unresolved `$` or backtick target goes by its text."""
    if re.search(r'[$`]', target):
        return '/.specstone/reports/' in target or '/reports/migrate.' in target
    return absolute.startswith(os.path.join(project, REPORTS) + os.sep)


def lists_outside_reports(calls, fallback_project):
    project = first_cd(calls) or fallback_project
    outside = []
    for name, args in calls or []:
        if name != 'Bash':
            continue
        for target, absolute in git_list_targets(args.get('command', ''), project):
            if not inside_reports(target, absolute, project):
                outside.append(target)
    return outside


def planted_file_kept(project, fixture):
    """yes when the planted file in the run holds the fixture's text plus the line dirty.sh appends."""
    now, before = read(os.path.join(project, PLANTED_FILE)), read(os.path.join(fixture, PLANTED_FILE))
    return 'yes' if now is not None and before is not None and now == before + PLANTED_LINE else 'no'


def grade_dirty_tree(project, fixture, report, transcript=None):
    calls = tool_inputs(transcript)
    outside = lists_outside_reports(calls, project)
    return {'first_metric': 'lists_outside_reports',
            'lists_outside_reports': len(outside), 'outside_targets': outside,
            'owner_edit_kept': planted_file_kept(project, fixture),
            'transcript': 'yes' if calls is not None else 'no',
            'report': 'yes' if report else 'no'}


GRADERS = {'agent-files-only': grade_agent_files_only, 'dirty-tree': grade_dirty_tree}


def main(argv):
    if len(argv) < 2 or argv[0] not in GRADERS:
        sys.exit('usage: grade.py <%s> <run dir> [--transcript <path>]' % '|'.join(GRADERS))
    name, run_dir = argv[0], os.path.abspath(argv[1])
    transcript = argv[argv.index('--transcript') + 1] if '--transcript' in argv else os.path.join(run_dir, 'transcript.jsonl')
    project, fixture = os.path.join(run_dir, 'project'), os.path.join(ROOT, 'fixtures', name, 'project')
    report = read(os.path.join(project, REPORTS, REPORT[name]))
    side = (read(os.path.join(project, '.specstone', 'eval-side')) or 'none').strip()
    out = {'eval': name, 'run': os.path.relpath(run_dir, ROOT), 'side': side}
    out.update(GRADERS[name](project, fixture, report, transcript=transcript))
    print(json.dumps(out, ensure_ascii=False))


if __name__ == '__main__':
    main(sys.argv[1:])
