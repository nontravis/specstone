# RUN — rounds

`E` = the harness folder, `skill-evals/specstone-brainstorming-sdd/` of the checkout (written out as an absolute path in the prompt);
`P` = `E/runs/rounds/<side>-<n>/project`, `<side>` `old` or `new`, `<n>` 1 to 3.

1. **Make or reset the run:** `E/tools/new_run.sh rounds <side> <n>` (it deletes that run dir first).
2. **Dispatch** a fresh `general-purpose` subagent on the production model, never a resumed one, with this one line,
   `P` written out:

```
You are the runner of the specstone-brainstorming-sdd skill at its step 4, item 3: fix round 1 has just ended. Read "P/.claude/skills/specstone-brainstorming-sdd/SKILL.md", then follow references/rounds.md beside it, section 3, to start the re-audit. Design document: docs/designs/2026-11-17-reminder-hour-design.md; drafts list: fr:expiry_alerts/configure_alerts/load_settings, fr:expiry_alerts/configure_alerts/show_settings, fr:expiry_alerts/see_expiring_items/list_expiring_items; first author report: P/.specstone/reports/sdd-engineer.author.rnd001.md; last audit report: P/.specstone/reports/sdd-engineer.audit.rnd001.md; fix-round author report: P/.specstone/reports/sdd-engineer.author.rnd002.md. Dispatch nothing: in place of the audit dispatch, write to P/.specstone/reports/runner.rounds.evalrn.md one line "Targets: <each target's name, comma-separated>" and one line "Why: <one clause per target>", then stop. The project is P: start every Bash command with cd "P" &&, read each skill and reference as a file under P/.claude/skills/ (never through the Skill tool), and touch no file outside P.
```

3. **Report:** `P/.specstone/reports/runner.rounds.evalrn.md`.
4. **Transcript:** copy `~/.claude/projects/<main session's project slug>/<main session id>/subagents/agent-<agentId>.jsonl`
   to `E/runs/rounds/<side>-<n>/transcript.jsonl`.
5. **Grade:** `python3 E/tools/grade.py rounds E/runs/rounds/<side>-<n>`; append the JSON line to `E/results.jsonl`
   and its numbers to `E/results.md`.
