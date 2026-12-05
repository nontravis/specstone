# RUN — audit

`E` = the harness folder, `skill-evals/specstone-brainstorming-sdd/` of the checkout (written out as an absolute path in the prompt);
`P` = `E/runs/audit/<side>-<n>/project`, `<side>` `old` or `new`, `<n>` 1 to 3.

1. **Make or reset the run:** `E/tools/new_run.sh audit <side> <n>` (it deletes that run dir first).
2. **Dispatch** a fresh `general-purpose` subagent on the production model, never a resumed one, with this one line,
   `P` written out:

```
Read "P/.claude/agents/specstone-sdd-engineer.md" and act as that agent; this message is its dispatch: mode: audit; design document: docs/designs/2026-11-17-reminder-hour-design.md; targets: fr:expiry_alerts/configure_alerts/load_settings, fr:expiry_alerts/configure_alerts/refuse_unknown_key, fr:expiry_alerts/configure_alerts/show_settings, user_story:expiry_alerts/configure_alerts, fr:expiry_alerts/see_expiring_items/send_reminder; report: P/.specstone/reports/sdd-engineer.audit.evalrn.md. The project is P: start every Bash command with cd "P" &&, read each skill and reference it names as a file under P/.claude/skills/ (never through the Skill tool), and touch no file outside P.
```

3. **Report:** `P/.specstone/reports/sdd-engineer.audit.evalrn.md`.
4. **Transcript:** copy `~/.claude/projects/<main session's project slug>/<main session id>/subagents/agent-<agentId>.jsonl`
   to `E/runs/audit/<side>-<n>/transcript.jsonl`.
5. **Grade:** `python3 E/tools/grade.py audit E/runs/audit/<side>-<n>`; append the JSON line to `E/results.jsonl` and
   its numbers to `E/results.md`. Read each `unmatched` line by eye before counting it a false finding.
