"""Rebuild a migrate fixture from scratch with the installed Specstone CLI.

Usage: python3 tools/build_fixtures.py [<eval> ...]   (default: all)

Each fixture is plain files (no .git): runs copy it with tools/new_run.sh.
"""
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLI = shutil.which('specstone') or os.path.expanduser('~/.specstone/bin/specstone')
EVALS = ['agent-files-only', 'dirty-tree']
BLOCK_LINE = re.compile(r'^- Off PATH, run `~/\.specstone/bin/specstone`\.$')


def run(project, *args):
    proc = subprocess.run([CLI, *args], cwd=project, text=True, capture_output=True)
    if proc.returncode != 0:
        raise RuntimeError('specstone %s exited %d:\n%s%s' % (' '.join(args), proc.returncode, proc.stdout, proc.stderr))
    return proc.stdout


def agent_files_only(project):
    """Edit one line inside the Specstone block of AGENTS.md, so the plan carries agent files alone."""
    path = os.path.join(project, 'AGENTS.md')
    lines = open(path).read().split('\n')
    at = next(i for i, line in enumerate(lines) if BLOCK_LINE.match(line))
    lines[at] = lines[at][:-1] + ', or install it again.'
    open(path, 'w').write('\n'.join(lines))
    first = run(project, 'migrate', '--dry-run').splitlines()[0]
    if first != 'pack upgrade: pins unchanged, agent files only':
        raise RuntimeError('dry run opens with %r, not the agent-files-only header' % first)


def dirty_tree(project):
    """The agent-files-only build plus NOTES.md, a tracked file no migration touches; dirty.sh edits it after the baseline."""
    agent_files_only(project)
    open(os.path.join(project, 'NOTES.md'), 'w').write('# Notes\n\nThe Owner keeps working notes here.\n')


def main(names):
    for name in names:
        project = os.path.join(ROOT, 'fixtures', name, 'project')
        if os.path.exists(project):
            shutil.rmtree(project)
        os.makedirs(project)
        run(project, 'init')
        getattr(sys.modules[__name__], name.replace('-', '_'))(project)
        # A cache the CLI rebuilds on its next call; leaving it out keeps the fixture plain text.
        index = os.path.join(project, '.specstone', 'index.sqlite')
        if os.path.exists(index):
            os.remove(index)
        print('built', name)


if __name__ == '__main__':
    main(sys.argv[1:] or EVALS)
