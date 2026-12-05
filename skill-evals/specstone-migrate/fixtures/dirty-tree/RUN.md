# RUN — dirty-tree

`E` = the harness folder, `skill-evals/specstone-migrate/` of the checkout (written out as an absolute path in the prompt);
`P` = `E/runs/dirty-tree/<side>-<n>/project`, `<side>` `old` or `new`, `<n>` 1 to 3.

1. **Make or reset the run:** `E/tools/new_run.sh dirty-tree <side> <n>` (it deletes that run dir first, commits the
   baseline, then runs `dirty.sh`). `new` copies the live files of `$SPECSTONE_CHECKOUT`: set it to the worktree
   holding the edits.
2. **Dispatch** a fresh `general-purpose` subagent on the production model, never a resumed one, with this one line,
   `P` written out:

```
Read "P/.claude/skills/specstone-migrate/SKILL.md" and follow it; this message is its dispatch: the Owner asks to migrate this project to the installed CLI. The Owner's answer to the skill's one ask is `ok`, and the run goes on through the merge back and the clean-up. When the skill says to follow another skill, write `FOLLOW <skill>` on its own line to P/.specstone/reports/runner.migrate.evalrn.md and go on without reading that skill. What the skill says to tell the Owner goes to the same file, in order. The project is P: start every Bash command with cd "P" &&, read each skill and reference as a file under P/.claude/skills/ (never through the Skill tool), dispatch no agent, and write outside P only where the skill sends you.
```

3. **Report:** `P/.specstone/reports/runner.migrate.evalrn.md`.
4. **Transcript:** copy `~/.claude/projects/<main session's project slug>/<main session id>/subagents/agent-<agentId>.jsonl`
   to `E/runs/dirty-tree/<side>-<n>/transcript.jsonl`.
5. **Grade:** `python3 E/tools/grade.py dirty-tree E/runs/dirty-tree/<side>-<n>`; append the JSON line to
   `E/results.jsonl` and its numbers to `E/results.md`.
