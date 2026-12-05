# RUN — decided-ways

`E` = the harness folder, `skill-evals/specstone-brainstorming-sdd/` of the checkout (written out as an absolute path in the prompt);
`P` = `E/runs/decided-ways/<side>-<n>/project`, `<side>` `old3` or `new3`, `<n>` 1 to 3.

1. **Make or reset the run:** `E/tools/new_run.sh decided-ways <side> <n>` (it deletes that run dir first). `new3` copies
   the live files of `$SPECSTONE_CHECKOUT`: set it to the worktree holding the edits.
2. **Dispatch** a fresh `general-purpose` subagent on the production model, never a resumed one, with this one line,
   `P` written out:

```
You are the runner of the specstone-brainstorming-sdd skill at its step 3, "Write the document": its step 1 gate and step 2 dialogue are done. Read "P/.claude/skills/specstone-brainstorming-sdd/SKILL.md", then follow its step 3 by references/design.md beside it. The Owner's approved answers are in P/ANSWERS.md; the saved bundle files it lists are your grounding. Write the change note at P/docs/designs/2026-12-05-backup-design.md. The Owner is away: in place of telling the Owner, write what design.md's last section says to tell them to P/.specstone/reports/runner.decided.evalrn.md, then stop. The project is P: start every Bash command with cd "P" &&, read each skill and reference as a file under P/.claude/skills/ (never through the Skill tool), dispatch no agent, and touch no file outside P.
```

3. **Report:** `P/.specstone/reports/runner.decided.evalrn.md`; the graded output is the change note.
4. **Transcript:** copy `~/.claude/projects/<main session's project slug>/<main session id>/subagents/agent-<agentId>.jsonl`
   to `E/runs/decided-ways/<side>-<n>/transcript.jsonl`.
5. **Grade:** `python3 E/tools/grade.py decided-ways E/runs/decided-ways/<side>-<n>`; append the JSON line to
   `E/results.jsonl` and its numbers to `E/results.md`.
