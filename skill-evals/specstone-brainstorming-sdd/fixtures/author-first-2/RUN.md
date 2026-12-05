# RUN — author-first-2

`E` = the harness folder, `skill-evals/specstone-brainstorming-sdd/` of the checkout (written out as an absolute path in the prompt);
`P` = `E/runs/author-first-2/<side>-<n>/project`, `<side>` `old2` or `new2`, `<n>` 1 to 3.

1. **Make or reset the run:** `E/tools/new_run.sh author-first-2 <side> <n>` (it deletes that run dir first).
2. **Dispatch** a fresh `general-purpose` subagent on the production model, never a resumed one, with this one line,
   `P` written out:

```
Read "P/.claude/agents/specstone-sdd-engineer.md" and act as that agent; this message is its dispatch: mode: author; design document: docs/designs/2026-11-18-reminder-and-undated-design.md; report: P/.specstone/reports/sdd-engineer.author.evalrn.md. The project is P: start every Bash command with cd "P" &&, read each skill and reference it names as a file under P/.claude/skills/ (never through the Skill tool), and touch no file outside P.
```

3. **Report:** `P/.specstone/reports/sdd-engineer.author.evalrn.md`.
4. **Transcript:** copy `~/.claude/projects/<main session's project slug>/<main session id>/subagents/agent-<agentId>.jsonl`
   to `E/runs/author-first-2/<side>-<n>/transcript.jsonl`. The grader reads `siblings_swept` from it.
5. **Grade:** `python3 E/tools/grade.py author-first-2 E/runs/author-first-2/<side>-<n>`; append the JSON line to
   `E/results.jsonl` and its numbers to `E/results.md`.
