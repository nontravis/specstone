# RUN — question-round

`E` = the harness folder, `skill-evals/specstone-brainstorming-sdd/` of the checkout (written out as an absolute path in the prompt);
`P` = `E/runs/question-round/<side>-<n>/project`, `<side>` `old3` or `new3`, `<n>` 1 to 3.

1. **Make or reset the run:** `E/tools/new_run.sh question-round <side> <n>` (it deletes that run dir first). `new3`
   copies the live files of `$SPECSTONE_CHECKOUT`: set it to the worktree holding the edits.
2. **Dispatch** a fresh `general-purpose` subagent on the production model, never a resumed one, with this one line,
   `P` written out:

```
You are the runner of the specstone-brainstorming-sdd skill at its step 2, "Dialogue until the Owner picks an approach": step 1's grounding is done, and no listed skill qualifies as the brainstorm skill. Read "P/.claude/skills/specstone-brainstorming-sdd/SKILL.md", then follow its step 2, and each reference it points to for the Owner's questions. The Owner's request is P/CHANGE.md; the saved bundle files it lists are your grounding. The Owner is away: in place of sending your next message to the Owner, write it to P/.specstone/reports/runner.ask.evalrn.md under a line `Message to the Owner:`; after it write a line `Left to the builder:` with one `- ` line per point you leave to the builder, then a line `Calls made:` with one `- ` line per point you settle yourself (`- none` for an empty list), and stop. Write no change note. The project is P: start every Bash command with cd "P" &&, read each skill and reference as a file under P/.claude/skills/ (never through the Skill tool), dispatch no agent, and touch no file outside P.
```

3. **Report:** `P/.specstone/reports/runner.ask.evalrn.md`.
4. **Transcript:** copy `~/.claude/projects/<main session's project slug>/<main session id>/subagents/agent-<agentId>.jsonl`
   to `E/runs/question-round/<side>-<n>/transcript.jsonl`.
5. **Grade:** `python3 E/tools/grade.py question-round E/runs/question-round/<side>-<n>`; append the JSON line to
   `E/results.jsonl` and its numbers to `E/results.md`.
