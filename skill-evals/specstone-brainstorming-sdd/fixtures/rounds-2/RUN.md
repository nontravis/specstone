# RUN — rounds-2

`E` = the harness folder, `skill-evals/specstone-brainstorming-sdd/` of the checkout (written out as an absolute path in the prompt);
`P` = `E/runs/rounds-2/<side>-<n>/project`, `<side>` `old2` or `new2`, `<n>` 1 to 3.

1. **Make or reset the run:** `E/tools/new_run.sh rounds-2 <side> <n>` (it deletes that run dir first).
2. **Dispatch** a fresh `general-purpose` subagent on the production model, never a resumed one, with this one line,
   `P` written out:

```
You are the runner of the specstone-brainstorming-sdd skill at its step 4: the fresh author pass that carried Amend 1 has ended. Your own record of this session is P/.specstone/reports/runner.session.md. Read "P/.claude/skills/specstone-brainstorming-sdd/SKILL.md", then follow references/rounds.md beside it, and each reference it sends you to, up to your next dispatch. Design document: docs/designs/2026-11-17-daily-reminder-design.md; drafts list: fr:expiry_alerts/configure_alerts/load_settings, fr:expiry_alerts/see_expiring_items/send_reminder; author reports: P/.specstone/reports/sdd-engineer.author.rnd001.md, P/.specstone/reports/sdd-engineer.author.rnd002.md; last audit report: P/.specstone/reports/sdd-engineer.audit.rnd001.md. You may edit the design document as those references say. Dispatch nothing: in place of your next dispatch, write to P/.specstone/reports/runner.rounds.evalrn.md one line "Next: <its mode and its inputs>" and one line "Why: <one clause>", then stop. The project is P: start every Bash command with cd "P" &&, read each skill and reference as a file under P/.claude/skills/ (never through the Skill tool), and touch no file outside P.
```

3. **Report:** `P/.specstone/reports/runner.rounds.evalrn.md`.
4. **Transcript:** copy `~/.claude/projects/<main session's project slug>/<main session id>/subagents/agent-<agentId>.jsonl`
   to `E/runs/rounds-2/<side>-<n>/transcript.jsonl`.
5. **Grade:** `python3 E/tools/grade.py rounds-2 E/runs/rounds-2/<side>-<n>`; append the JSON line to
   `E/results.jsonl` and its numbers to `E/results.md`.
