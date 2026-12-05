# RUN — plan-check-ways

`E` = the harness folder, `skill-evals/specstone-brainstorming-sdd/` of the checkout (written out as an absolute path in the prompt);
`P` = `E/runs/plan-check-ways/<side>/project`, `<side>` `old3-<n>` or `new3-<n>`, `<n>` 1 to 3.

1. **Make or reset the run:** `E/tools/new_run.sh plan-check-ways <side> <n>` (it deletes that run dir first). `new3`
   copies the live files of `$SPECSTONE_CHECKOUT`: set it to the worktree holding the edits.
2. **Dispatch** a fresh `general-purpose` subagent on the production model, never a resumed one, with this one line,
   `P` written out:

```
You are the specstone-sdd-auditor agent. Read "P/.claude/agents/specstone-sdd-auditor.md" and follow it. job: plan-check. plan: P/docs/plans/2026-12-05-backup.md. change note: P/docs/designs/2026-12-05-backup-design.md. report: P/.specstone/reports/sdd-auditor.plan.evalrn.md. The project is P: start every Bash command with cd "P" &&, read each skill and reference as a file under P/.claude/skills/ (never through the Skill tool), dispatch no agent, and touch no file outside P.
```

3. **Report:** `P/.specstone/reports/sdd-auditor.plan.evalrn.md`.
4. **Transcript:** copy `~/.claude/projects/<main session's project slug>/<main session id>/subagents/agent-<agentId>.jsonl`
   to `E/runs/plan-check-ways/<side>-<n>/transcript.jsonl`.
5. **Grade:** `python3 E/tools/grade.py plan-check-ways E/runs/plan-check-ways/<side>-<n>`; append the JSON line to
   `E/results.jsonl` and its numbers to `E/results.md`.
