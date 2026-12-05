"""Thin helpers over the installed Specstone CLI, shared by build_fixtures.py and grade.py."""
import json
import os
import re
import shutil
import subprocess

CLI = shutil.which('specstone') or os.path.expanduser('~/.specstone/bin/specstone')
BLOCK_HEAD = re.compile(r'^==> (?P<type>[a-z_]+):(?P<name>\S+)@(?P<base>[0-9a-f]+) · (?P<path>\S+) <==$')


def run(project, *args, stdin=None, check=True):
    """Run one CLI command in `project`; return the completed process."""
    proc = subprocess.run([CLI, *args], cwd=project, input=stdin, text=True, capture_output=True)
    if check and proc.returncode != 0:
        raise RuntimeError('specstone %s exited %d:\n%s%s' % (' '.join(args), proc.returncode, proc.stdout, proc.stderr))
    return proc


def get_json(project, names):
    """Return {name: doc json} for the named docs."""
    proc = run(project, 'get', *names, '--json')
    return {d['name']: d for d in json.loads(proc.stdout)['docs']}


def split_blocks(text):
    """Split `get` text output into [(head match, body)]."""
    blocks, head, body = [], None, []
    for line in text.splitlines(keepends=True):
        m = BLOCK_HEAD.match(line.rstrip('\n'))
        if m:
            if head:
                blocks.append((head, ''.join(body)))
            head, body = m, []
        elif head:
            body.append(line)
    if head:
        blocks.append((head, ''.join(body)))
    return blocks


def write_whole_docs(project, texts, batch_path):
    """Replace each named doc whole with its text, in one `set --batch`."""
    run(project, 'get', *texts.keys(), '--out', batch_path)
    with open(batch_path) as f:
        blocks = split_blocks(f.read())
    out = []
    for head, old in blocks:
        text = texts[head.group('name')]
        if old.startswith('---\ndraft: true\n') and 'draft: true' not in text.split('\n---', 1)[0]:
            text = '---\ndraft: true\n' + text[len('---\n'):]
        out.append(head.group(0) + '\n' + text.rstrip('\n') + '\n\n')
    with open(batch_path, 'w') as f:
        f.write(''.join(out))
    run(project, 'set', '--batch', batch_path)
    os.remove(batch_path)


def confirm_links(project):
    """Record a `confirmed` entry for each `unconfirmed` traced link `check` reports."""
    entries = {}
    for f in check_json(project).get('findings', []):
        if f['kind'] == 'unconfirmed' and f.get('fingerprint'):
            entries.setdefault(f['name'], []).append('%s %s' % (f['link'], f['fingerprint']))
    for name, lines in entries.items():
        base = get_json(project, [name])[name]['bases']['fields']['confirmed']
        run(project, 'set', '%s@%s' % (name, base), '--field', 'confirmed',
            stdin=''.join('- %s\n' % line for line in lines))


def approve_all(project):
    """Approve every draft at its current hash."""
    drafts = json.loads(run(project, 'approve', '--dry-run', '--json').stdout)['drafts']
    if drafts:
        run(project, 'approve', *['%s@%s' % (d['doc'], d['base']) for d in drafts], '--yes')


def check_json(project, target=None):
    """Return the parsed `check --json` output (exit 1 on findings is normal)."""
    args = ['check'] + ([target] if target else []) + ['--json']
    proc = run(project, *args, check=False)
    return json.loads(proc.stdout) if proc.stdout.strip() else {}
