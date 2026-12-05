#!/usr/bin/env bash
# Run by tools/new_run.sh in the run's project, after the baseline commit: leave one tracked file the migration never
# touches with an uncommitted edit, so the checkout is dirty and the skill takes the worktree route.
printf '%s\n' 'Owner note: keep this line.' >> NOTES.md
