Lives in `specstone/skill-evals/`, runs on the local machine only, never in CI.

# Evals for `specstone-migrate`

Planted-condition evals for the migrate skill: each eval runs today's skill tree ("old") against the edited tree
("new") on a fixture with a known answer. Dev tooling only; nothing here ships. The brainstorm harness
(`../specstone-brainstorming-sdd/`) is the model; this folder keeps its own copy of the two short scripts, so a migrate
run's git repo, worktrees, and CLI writes stay apart from that harness's fixtures.

## Layout

| Path | Holds |
|---|---|
| old side | no stored copy: `install_refs.sh` runs `git archive` of `packages/specstone_core/assets/agent` at `de68a0625`, the merge base of `feature/fix-root-causes-2-4-0` and `develop`, into `<run dir>/refs-old/` |
| `fixtures/<eval>/project/` | a self-contained Specstone project, plain files, no `.git` |
| `fixtures/<eval>/KEY.md` | the planted condition, the right answer, the grader's rules, and the dry run's first line |
| `fixtures/<eval>/RUN.md` | the one-line dispatch prompt, the report path, the transcript copy, and the grade command |
| `fixtures/<eval>/samples/{fail,pass}/` | a report each, for `grade.py` to read as red and green |
| `fixtures/<eval>/dirty.sh` | optional; `new_run.sh` runs it in the project after the baseline commit |
| `tools/build_fixtures.py [<eval>]` | rebuilds a fixture from `specstone init` with the installed CLI |
| `tools/install_refs.sh <old\|new> <project>` | puts one side's whole skill tree and agent files under the project's `.claude/` and `.agents/`; `new` copies the live tree of `$SPECSTONE_CHECKOUT` (a worktree holding the edits), else of the checkout holding this harness |
| `tools/new_run.sh <eval> <side> <n>` | copies a fixture to `runs/<eval>/<side>-<n>/project`, installs the side, commits a git baseline |
| `tools/grade.py <eval> <run dir>` | prints one JSON line of the eval's metrics; reads `<dir>/project/` and `<dir>/transcript.jsonl` |
| `results.md`, `results.jsonl` | the table of every run, filled by hand from the JSON lines, and the raw lines |

The evals: `agent-files-only` (the skill's section 4, D8 of
`docs/superpowers/specs/2026-12-05-fix-specstone-2-4-0-root-causes-design.md`): a plan opening with `pack upgrade: pins
unchanged, agent files only` makes the skill follow neither bootstrap skill and still end with the reload line.
`dirty-tree` (D9 of the same note): a dirty checkout makes the skill take the worktree route, and every list it saves to compare
sits under the project's reports folder, never a temp folder.

## Run protocol

Same as the brainstorm harness's `### Third pass`:

1. **Who runs what:** the implementer builds the fixture and runs `grade.py` on its two samples
   (`samples/fail` gives `bootstrap_followed` yes, `samples/pass` no). The main session dispatches each live run, a
   fresh subagent per `RUN.md`, since a run needs a fresh dispatch; it grades the run and appends the line to
   `results.jsonl` and `results.md`.
2. **Runs:** in the plan, one run per side; before a release, three per side.
3. **CLI:** `build_fixtures.py` and `grade.py` call `specstone` on PATH. The fixture pins `prd-core` 1.35.0 and
   `software-tech` 1.28.0 (built with `2.4.0-dev.6`); rebuild it with a CLI that pins others.
4. **Reset:** `new_run.sh` again with the same arguments deletes the run dir and copies the fixture afresh. A run
   whose transcript shows a `specstone` call outside its project is void: rerun it.

Judge the runs by the brainstorm harness's `## Pass and fail (D9)` (`../specstone-brainstorming-sdd/README.md`).
