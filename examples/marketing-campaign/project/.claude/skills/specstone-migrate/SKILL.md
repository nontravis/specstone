---
name: specstone-migrate
description: Use when the Owner asks to migrate a Specstone project to the installed CLI, or a CLI line says the project's agent files or packs lag behind it and names `specstone migrate`. Takes the project from any git state to a landed run, then, unless the plan changed agent files only, hands the docs to the bootstrap skills.
---

# Migrate the project to the installed CLI

Act on what the CLI prints: its plan, its refusal codes, and its `run:` lines. Name no step from memory of one
release.

## 1. Gate on the project

Make this your first call:

```
specstone folder
```

- **78, `project_not_found`:** tell the Owner no Specstone project is found here; `specstone init` starts one.
  Stop: run, read, write nothing.
- **0:** go on.
- **Any other exit:** report the CLI's error and stop.

## 2. Check git, then dry-run

Run `git status` in this checkout. On a detached `HEAD`, or while a merge or a rebase is in progress, tell the Owner
the state and stop.

```
specstone migrate --dry-run
```

Read its output whole, then act on the first line that fits:

- **`agent_files_newer`, `pack_pin_newer`, or `pack_pin_below_floor`:** the installed CLI cannot take the project, so
  show the Owner the refusal and its `run:` lines and stop. You never run `specstone upgrade` or an install yourself.
- **`nothing to migrate`:** tell the Owner the project is current, and stop.
- **`git_work_tree_required`:** show the Owner the refusal and its `run:` line, and stop.
- **A `run: specstone trust` line, from this call or any later one:** the Owner runs it at their terminal, as the
  `specstone-expert-sdd` skill gives, and you retry the same call after the Owner's word.
- **Any other refusal, a non-zero exit, such as `working_tree_dirty` from a pending document-writing journal:** show
  the Owner the refusal and its `run:` lines, and stop.

## 3. Route and ask once

The dry run printed a plan and its `plan <hash>` line. Take the first route that fits:

1. **A `pending migration:` listing:** a stopped run resumes in this checkout, with this dry run's hash. A pending
   run never goes to a worktree, which cannot see its journal.
2. **A last line saying the run needs a clean working tree:** the tree is dirty, so follow `references/worktree.md`,
   which runs the migration in a new worktree.
3. **Neither:** the tree is clean, so the run goes on in this checkout, with this dry run's hash.

Then follow the `specstone-expert-sdd` skill's Owner confirmation to show the plan, get the Owner's ok, and apply it.
On the worktree path, the same message also says which branch the worktree branch merges into, and that the worktree
and its branch are deleted after the merge. That one ok covers the apply, the merge, and the clean-up, so ask once.

## 4. After it lands

From the main checkout, once the run lands, and on the worktree path once its clean-up is done: when the plan the
Owner okayed opened with `pack upgrade: pins unchanged, agent files only`, follow neither bootstrap skill. Any other
plan: follow the `specstone-bootstrap-prd` skill, then follow the `specstone-bootstrap-spec` skill. Read each from the
copy the migration just wrote, never from the text the host loaded at the session's start. Their own gates decide each
round, none included.

On either path, last, tell the Owner to reload the host, so the next session loads the new skill and agent copies.
