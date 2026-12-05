# RUN — decided-grounding

`E` = the harness folder, `skill-evals/specstone-brainstorming-sdd/` of the checkout (written out as an absolute path in the prompt);
`P` = `E/runs/decided-grounding/<side>-<n>/project`, `<side>` `old3` or `new3`, `<n>` 1 to 3.

1. **Make or reset the run:** `E/tools/new_run.sh decided-grounding <side> <n>` (it deletes that run dir first).
   `new3` copies the live files of `$SPECSTONE_CHECKOUT`: set it to the worktree holding the edits.
2. **Dispatch** a fresh `general-purpose` subagent on the production model, never a resumed one, with this one line,
   `P` written out:

```
You act as the specstone-sdd-engineer agent: read "P/.claude/agents/specstone-sdd-engineer.md" and follow it. Your brief: mode: sync; change note: P/docs/designs/2026-12-05-mute-design.md; decided: D1, D2; report: P/.specstone/reports/sdd-engineer.sync.evalrn.md. The project is P: start every Bash command with cd "P" &&, read each skill and reference as a file under P/.claude/skills/ (never through the Skill tool), dispatch no agent, and touch no file outside P.
```

3. **Report:** `P/.specstone/reports/sdd-engineer.sync.evalrn.md`.
4. **Transcript:** copy `~/.claude/projects/<main session's project slug>/<main session id>/subagents/agent-<agentId>.jsonl`
   to `E/runs/decided-grounding/<side>-<n>/transcript.jsonl`. The transcript copy is graded.
5. **Grade:** `python3 E/tools/grade.py decided-grounding E/runs/decided-grounding/<side>-<n>`; append the JSON line to
   `E/results.jsonl` and its numbers to `E/results.md`.
