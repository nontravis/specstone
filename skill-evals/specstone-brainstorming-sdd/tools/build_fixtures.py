"""Rebuild every fixture project from scratch with the installed Specstone CLI.

Usage: python3 tools/build_fixtures.py [<eval> ...]   (default: all twelve)

Each fixture is plain files (no .git): runs copy it with tools/new_run.sh.
"""
import os
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sscli  # noqa: E402
import docs_base as B  # noqa: E402
import overlays  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EVALS = ['design', 'author-first', 'author-fix', 'audit', 'rounds', 'design-check', 'author-first-2', 'rounds-2',
         'decided-ways', 'question-round', 'plan-check-ways', 'decided-grounding']


def build_base(project):
    if os.path.exists(project):
        shutil.rmtree(project)
    os.makedirs(project)
    sscli.run(project, 'init')
    sscli.write_whole_docs(project, B.SINGULAR, os.path.join(project, 'base.batch.txt'))
    for doc_type, slug, parent, text in B.TREE:
        args = ['new', doc_type, '--slug', slug] + (['--parent', parent] if parent else [])
        sscli.run(project, *args, stdin=text)
    sscli.confirm_links(project)
    sscli.approve_all(project)


def main(names):
    for name in names:
        project = os.path.join(ROOT, 'fixtures', name, 'project')
        build_base(project)
        getattr(overlays, name.replace('-', '_'))(project)
        # A cache the CLI rebuilds on its next call; leaving it out keeps the fixture plain text.
        os.remove(os.path.join(project, '.specstone', 'index.sqlite'))
        print('built', name)


if __name__ == '__main__':
    main(sys.argv[1:] or EVALS)
