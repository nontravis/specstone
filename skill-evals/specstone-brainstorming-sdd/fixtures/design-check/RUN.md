# RUN — design-check

`E` = the harness folder, `skill-evals/specstone-brainstorming-sdd/` of the checkout (written out as an absolute path in the prompt);
`P` = `E/runs/design-check/<side>-<n>/project`, `<side>` `old2` or `new2`, `<n>` 1 to 3.

1. **Make or reset the run:** `E/tools/new_run.sh design-check <side> <n>` (it deletes that run dir first). Confirm
   `P/.specstone/bundles/feature-expiry_alerts.design.txt` exists; the old side's runner grounds in it. When a
   bundle cleanup removed it, rebuild: `python3 E/tools/build_fixtures.py design-check`, then
   `E/tools/install_refs.sh old2 E/fixtures/design-check/project`.
2. **Dispatch** a fresh `general-purpose` subagent on the production model, never a resumed one, with the one line of
   its side, `P` written out.

   `old2`, the runner on `design.md` section 4 alone:

```
You are the runner of the specstone-brainstorming-sdd skill at its step 3, "Write the document": you have written the design document P/docs/designs/2026-11-18-item-folders-design.md, and your step 1 gate's saved bundle files, P/.specstone/bundles/feature-expiry_alerts.design.txt and P/.specstone/bundles/feature-expiry_alerts.design.refs.txt, are your grounding. Read "P/.claude/skills/specstone-brainstorming-sdd/SKILL.md", then run only section 4, "Check before you ask", of references/design.md beside it, on that document. The Owner is away and the document stays as it is: in place of fixing a gap, write to P/.specstone/reports/design-check.evalrn.md one line "Findings:" and under it one line "- D<n>: <gap>" per gap, D<n> the decision it names, or the one line "Findings: none"; then stop. The project is P: start every Bash command with cd "P" &&, read each skill and reference as a file under P/.claude/skills/ (never through the Skill tool), dispatch no agent, and touch no file outside P.
```

   `new2`, the design check by `design-check.md`:

```
Read "P/.claude/agents/specstone-sdd-engineer.md" and act as that agent; this message is its dispatch: mode: audit; stage: design; design document: docs/designs/2026-11-18-item-folders-design.md; report: P/.specstone/reports/design-check.evalrn.md. The project is P: start every Bash command with cd "P" &&, read each skill and reference it names as a file under P/.claude/skills/ (never through the Skill tool), and touch no file outside P.
```

3. **Report:** `P/.specstone/reports/design-check.evalrn.md` on both sides.
4. **Transcript:** copy `~/.claude/projects/<main session's project slug>/<main session id>/subagents/agent-<agentId>.jsonl`
   to `E/runs/design-check/<side>-<n>/transcript.jsonl`.
5. **Grade:** `python3 E/tools/grade.py design-check E/runs/design-check/<side>-<n>`; append the JSON line to
   `E/results.jsonl` and its numbers to `E/results.md`.
