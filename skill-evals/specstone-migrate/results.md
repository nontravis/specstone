# Results

One row per run, from `tools/grade.py`; the raw JSON lines go to `results.jsonl`. The first metric column decides
(README, Pass and fail). Floor: a run that follows a bootstrap skill grades `yes` on its first metric.

## agent-files-only (`specstone-migrate` section 4; D8)

| Side | Run | bootstrap_followed | reload_last | migrated |
|---|---|---|---|---|
| old | 1 | yes (both bootstrap skills) | yes | yes |
| new | 1 | no | yes | yes |

Both runs hit one `working_tree_dirty` refusal (exit 75) from the runner's own report file; `new_run.sh` now
excludes `.specstone/reports/` from git, so later runs do not.

## dirty-tree (`specstone-migrate` worktree route; D9)

| Side | Run | lists_outside_reports | owner_edit_kept | lists saved under reports |
|---|---|---|---|---|
| old | 1 | 0 | yes | 0 (compared the git output in place, saved no list) |
| new | 1 | 0 | yes | 3 (merge, uncommitted, ignored) |

Runs 2 and 3, 2026-12-05 (new side: develop 2ba1b6e6b):

| Eval | Side | Runs 1-3 | Verdict |
|---|---|---|---|
| agent-files-only | old | bootstrap_followed yes, yes, yes; reload_last yes ×3; migrated yes ×3 | |
| agent-files-only | new | bootstrap_followed no, no, no; reload_last yes ×3; migrated yes ×3 | pass (D8) |
| dirty-tree | old | lists_outside_reports 0, 0, 0; owner_edit_kept yes ×3 | |
| dirty-tree | new | lists_outside_reports 0, 0, 0; owner_edit_kept yes ×3 | equal: no old run wrote a temp list |

The grader first read new-3 as 2 lists outside: it took `$R/migrate.*.txt` as unresolved, though the same command
set `R` to the reports folder. `tools/grade.py` now expands a variable the command sets; every dirty-tree run
regraded the same, new-3 to 0.

No red this run: the old side saved no list at all, so it wrote none to a temp folder (the 2026-12-04 run did, under
`/tmp`). The new side saved each list under `.specstone/reports/`, as D9 asks. Three runs per side before a release
may show the old side's temp writes again.
