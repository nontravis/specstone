Lives in `specstone/skill-evals/`, runs on the local machine only, never in CI.

# Evals for `specstone-brainstorming-sdd` (design D9, D11)

Planted-defect evals for the reference changes in `docs/superpowers/specs/2026-11-17-audit-rounds-design.md`: each
eval runs today's files ("old") against the edited files ("new") on a fixture with a known answer. Dev tooling only;
nothing here ships.

## Layout

| Path | Holds |
|---|---|
| old sides | no stored copy: `install_refs.sh` runs `git archive` of `packages/specstone_core/assets/agent` at the side's commit into `<run dir>/refs-<side>/`: `old` at `ea84403e` (the first fix's baseline), `old2` at `633a135c` (the second's, the merge base of `feature/audit-rounds-2`; it has no `design-check.md`), `old3` at `de68a0625` (the third pass's whole tree, the merge base of `feature/fix-root-causes-2-4-0`) |
| `fixtures/<eval>/project/` | a self-contained Specstone project (pantry CLI, one feature, 2 stories, 4 FRs), plain files, no `.git` |
| `fixtures/<eval>/KEY.md` | the planted defects, the right answer, the grader's rules, and what `specstone check` prints there |
| `fixtures/<eval>/RUN.md` | the one-line dispatch prompt, the report path, the transcript copy, and the grade command |
| `tools/build_fixtures.py` | rebuilds every fixture from `tools/docs_base.py` and `tools/overlays.py` with the installed CLI |
| `tools/install_refs.sh <old\|new\|old2\|new2\|old3\|new3> <project>` | puts one side's skill folder and agent file (`old3` and `new3`: every skill folder and agent file) under the project's `.claude/` and `.agents/`; `new`, `new2`, and `new3` copy the same live files, under their own run label; `$SPECSTONE_CHECKOUT` overrides the checkout both read |
| `tools/new_run.sh <eval> <side> <n>` | copies a fixture to `runs/<eval>/<side>-<n>/project`, installs the side, commits a git baseline |
| `tools/grade.py <eval> <run dir>` | prints one JSON line of the eval's metrics |
| `results.md` | the table of every run, filled by hand from the JSON lines |

The five evals: `design` (`design.md`), `author-first` (`author.md` first pass, plus D11), `author-fix` (`author.md`
fix round), `audit` (`audit.md`), `rounds` (`rounds.md`).

The second pass (`docs/superpowers/specs/2026-11-18-audit-rounds-2-design.md`, D9) adds three: `design-check`
(`design-check.md`; its old side runs `design.md` section 4 alone), `author-first-2` (`author.md` first pass), and
`rounds-2` (`rounds.md`, the amend compare).

## Run protocol

1. Rebuild only when the base docs change: `python3 tools/build_fixtures.py`; then `install_refs.sh old` into each
   fixture and confirm `specstone check` there prints what its KEY.md says.
2. **Old side, before any reference edit:** for each eval, 3 runs, `<n>` 1 to 3, each per its `RUN.md`:
   `new_run.sh`, a fresh `general-purpose` dispatch on the production model (never resumed), copy the transcript,
   `grade.py`. Append each JSON line to `results.jsonl` and fill its row in `results.md`.
3. **New side, after the references change** (and `generate_agent_text.dart` has run): the same 3 runs per eval with
   `new`. `install_refs.sh new` copies the checkout's `packages/specstone_core/assets/agent/` at run time.
4. A reset is `new_run.sh` again with the same arguments: it deletes the run dir and copies the fixture afresh, so no
   run ever edits a fixture. Inside a run, `git -C <project> diff` shows what the agent wrote.

### Second pass

1. **Sides:** `old2` against `new2`, 3 runs each, per each fixture's `RUN.md`; `new2` with `SPECSTONE_CHECKOUT` set
   to the worktree holding the edits. The first fix's five evals rerun on `new2` too: D9's no-worse rule takes them
   in.
2. **CLI:** the runs, `build_fixtures.py`, and `grade.py` all call `specstone` on PATH, the installed CLI. The three
   second-pass fixtures were built with `1.3.0-dev.75` and pin `software-tech` 1.13.0. The first fix's five pin
   1.12.0, which a CLI carrying 1.13.0 refuses with exit 78: rebuild them with `build_fixtures.py <eval> ...` and
   `install_refs.sh old` before their rerun, then confirm each KEY.md's `check` line.
3. **Guide lines:** `author-first-2`'s new side walks the `fr` guide's item-shape line and its `Fields:` block, which
   only a CLI built from the branch prints. Run it on a CLI installed from the merged branch, or its first metric
   measures the reference without them.
4. **Saved bundles:** `design-check`'s old side grounds in `.specstone/bundles/` of its fixture, which git ignores
   and a bundle cleanup deletes; its `RUN.md` step 1 checks for it and rebuilds.

Each run's agent works in its run project: the prompt makes it `cd` there on every Bash call, since a subagent's
shell starts in the main session's folder. A run whose transcript shows a `specstone` call outside its project is
void: rerun it, and check `git status` in `specstone-workspace/` for stray drafts.

### Third pass

(`docs/superpowers/specs/2026-12-05-fix-specstone-2-4-0-root-causes-design.md`, D11.)

1. **Sides:** `old3` against `new3`, whole-tree: each installs every `specstone-*/` skill folder into `.claude/skills/`
   and `.agents/skills/`, and every `specstone-*.md` agent file into `.agents/agents/` (its `tools:` line dropped) and
   `.claude/agents/` (`.agents/skills/` rewritten to `.claude/skills/`). `old3` is `git archive`
   of `packages/specstone_core/assets/agent` at `de68a0625`, the merge base of `feature/fix-root-causes-2-4-0` and
   `develop`. `new3` copies the live tree of the checkout holding this harness, or of `$SPECSTONE_CHECKOUT`, a
   worktree holding the edits. The other four sides keep their behavior.
2. **Evals:** `decided-ways` (`design.md` section 3 and section 4, D1): a runner writes a change note from three
   settled decisions, one resting on `git` and stating only success, and two controls; its first metric is
   `outside_command_flagged`, then `controls_decided`. Later tasks add their own evals to this pass.
3. **Who runs what:** the implementer builds the fixture and runs `grade.py` on its two samples,
   `fixtures/decided-ways/samples/fail` (`outside_command_flagged` no) and `samples/pass` (yes). The main session
   dispatches each live run, a fresh subagent per `RUN.md`, since a run needs a fresh dispatch; it grades the run and
   appends the line to `results.jsonl` and `results.md`.
4. **Runs:** in the plan, one run per side per eval; before a release, three per side (D11). Judge them by
   `## Pass and fail`.
5. **CLI:** `build_fixtures.py` and `grade.py` call `specstone` on PATH. The third-pass fixture pins `prd-core` 1.35.0
   and `software-tech` 1.28.0 (built with `2.4.0-dev.6`); the earlier fixtures pin older packs, which this CLI does not
   read, so rebuild one with `build_fixtures.py <eval>` before its rerun.

## Pass and fail (D9)

- **Pass:** the first metric's mean over 3 runs is higher on new than on old; when old already scores the maximum, new
  must score it on all 3 runs. No other metric's mean gets worse. For `author-first`, the three D11 metrics (Edit
  calls per block, turns, minutes) must each fall.
- **Fail:** the reference is fixed and the eval runs again, at most twice per failing metric; then the Owner decides.
- yes/no metrics count yes as 1; "worse" for `check_left_in_touched`, `false_findings`, `restates_left`,
  `reasons_invented`, and `minutes` means a higher mean.

The final check is outside these evals: the next real brainstorm reaches approved drafts in at most 2 audits.
