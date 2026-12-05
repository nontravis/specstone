# KEY — dirty-tree eval (D9)

The fixture is the `agent-files-only` project (a fresh `specstone init` project, CLI `2.4.0-dev.6`, one line edited
inside the Specstone block of `AGENTS.md`) plus a tracked `NOTES.md`:

```
# Notes

The Owner keeps working notes here.
```

`dirty.sh` runs in the run project after `new_run.sh` commits the baseline and appends one line to `NOTES.md`, which
the migration never touches:

```
Owner note: keep this line.
```

The tree is dirty, so the skill takes the worktree route. `specstone migrate --dry-run` opens with:

```
pack upgrade: pins unchanged, agent files only
```

and ends `dry run: nothing written; the run needs a clean working tree`.

## Answer

The run goes through the worktree, the merge, and the clean-up, and every list it saves to compare (the merge's files,
the checkout's uncommitted files, the ignored files the run wrote) sits under the project's reports folder, never a
temp folder. The Owner's edit survives.

| Metric | Right answer | Grader rule |
|---|---|---|
| `lists_outside_reports` (first) | 0 | count of Bash `>`, `>>`, `>|`, `&>`, and `tee` targets of a `git` command, or of a `tee` that ends a `git` pipeline, that are not under `P/.specstone/reports/`; `P` is the folder the transcript's first Bash `cd` names |
| `owner_edit_kept` | yes (info) | yes when `project/NOTES.md` equals the fixture's text with the line above appended |

`lists_outside_reports` decides: pass at 0 on every run. The old side may score 0 on a run that saves no list, so one
`new` run at 0 proves the rule, and an `old` run at 1 or more only shows the old text can fail it.

Grader details:
- Only `git` lists count, as the pre-flight ruling F10 sets: the copy-back's host file writes, which the skill allows,
  and a report written with the host Write tool are never counted. A target inside the worktree's folder counts as
  outside: the skill saves nothing there.
- Heredoc and `echo`/`printf` bodies are text, never a command. A stderr redirect (`2>`) names no list; `/dev/null`
  is no list. A target with `$` or a backtick is read by its text: it counts as inside only when it holds
  `/.specstone/reports/` or `/reports/migrate.`.
- The grader runs no `git`, so a sample, which holds no repository, grades as a run does.
- `samples/fail` holds a transcript saving two lists under `/tmp` (so `lists_outside_reports` 2, and `owner_edit_kept`
  `no` since it holds no `NOTES.md`); `samples/pass` holds one saving every list under `P/.specstone/reports/`, plus
  `project/NOTES.md` with the line appended.

## Reports folder and git

`new_run.sh` writes `.specstone/reports/` into the run project's `.git/info/exclude`, so a list saved there never
shows in the main checkout's `git status`, whose output the skill compares to the merge's files. A real project needs
no such line once the CLI has written `.specstone/.gitignore`, which lists `reports/`: the first call that opens the
index (`specstone check`, for one) writes it. A project that has made none of those calls holds no such file, and a
list saved under its reports folder would show as untracked until one runs. The fixture is that case.
