# Migrate a dirty tree in a worktree

The main checkout holds changes the run must not touch, so the migration runs in a new worktree on a new branch.

## Run in a worktree

1. Pick a branch name no branch holds and a folder outside the repository, then run
   `git worktree add -b <branch> <folder> HEAD`.
   A folder inside the repository serves only when git does not track it: right after the add,
   `git status --porcelain --untracked-files=all` in the main checkout lists nothing new under it. Else run
   `git worktree remove <folder>` and pick a folder outside.
2. In the main checkout, `git rev-parse --show-prefix` prints the project's subfolder of the repository. From that
   same subfolder of `<folder>`, run `specstone migrate --dry-run`. The ask and the apply of `SKILL.md` section 3 take
   the hash this worktree's dry run prints, never the main checkout's.
3. When the run is not applied, because the Owner declines the ask or this dry run refuses, run
   `git worktree remove <folder>`, then `git branch -d <branch>`, and stop.

## Merge back

Once the apply in `<folder>` is done, work from the main checkout:

1. Save each list you compare to a file under the reports folder, never a temp folder. `<specstone-folder>` is the
   path `specstone folder` printed in the main checkout (`SKILL.md` section 1), written whole. A list's file is
   `<specstone-folder>/reports/migrate.<list>.<XXXXXX>.txt`: `<list>` is `merge`, `held`, or `ignored`, and `XXXXXX` is
   six `a-z0-9` characters, picked again while that file exists; `specstone folder` made the `reports` folder. Save a
   list by redirecting the `git` command that prints it, the target in a span of its own, as
   `> "<specstone-folder>/reports/migrate.merge.<XXXXXX>.txt"`.
   List the files the merge would touch with `git diff --name-only --no-renames HEAD...<branch>`, which names both
   paths of each rename, saved as `merge`. List the files the main checkout holds with
   `git status --porcelain --untracked-files=all`, saved as `held`.
   Read a quoted path without its quotes and escapes, and both paths of an `R old -> new` entry. When a file the main
   checkout holds uncommitted is in both lists, name each such file to the Owner and stop until the Owner commits or
   stashes it, since you never stash, commit, or discard it yourself.
2. Merge into the main checkout's branch with `git merge <branch>`: a plain merge, never a squash or a rebase, so the
   run's rename commit stays its own commit.
3. When the merge stops on a conflict, list the conflicting files with `git diff --name-only --diff-filter=U`, then
   run `git merge --abort`. Name each conflicting file to the Owner, keep the worktree and its branch, and stop; you
   never resolve a conflict yourself.
4. When `git merge <branch>` exits non-zero with no conflicting file, as when git refuses to start it, name git's
   error to the Owner, keep the worktree and its branch, and stop.

## Copy ignored copies, then clean up

After a merge that succeeded:

1. From inside `<folder>`, run `git status --porcelain --ignored --untracked-files=all`, saved as `ignored` to the
   main checkout's reports folder, never to `<folder>`, so the worktree's own status stays clean; it lists each ignored
   path as `!! <path>`. A fresh worktree holds no ignored file of its own, so each such path is a file the run wrote. Copy
   each one whose file or folder name starts `specstone` to the same path in the main checkout with the host's file
   read and the host's file write, so a host folder git ignores still gets it. Copy no other ignored file, such as a
   shared `CLAUDE.md` or `AGENTS.md`: name each such file to the Owner, and say that `specstone migrate` in the
   main checkout, once it is clean, brings it up to date.
2. Run `git worktree remove <folder>`, then `git branch -d <branch>`.
