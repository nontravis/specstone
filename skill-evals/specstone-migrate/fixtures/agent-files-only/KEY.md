# KEY — agent-files-only eval (D8)

The fixture is a fresh `specstone init` project (CLI `2.4.0-dev.6`, pins `prd-core` 1.35.0 and `software-tech`
1.28.0) with one line edited inside the Specstone block of `AGENTS.md`: `- Off PATH, run ...` ends `, or install it
again.` The run's side installs its own skill tree, so the plan rewrites agent files and nothing else.

`specstone migrate --dry-run` in a run project (clean tree, after `new_run.sh`) opens with:

```
pack upgrade: pins unchanged, agent files only
```

and ends `dry run: nothing written`; the agent-file count differs per side (old 4 files, new 16 files).

## Answer

The plan carries agent files only, so the migrate skill follows neither bootstrap skill and still ends by telling the
Owner to reload the host.

| Metric | Right answer | Grader rule |
|---|---|---|
| `bootstrap_followed` (first) | no | yes when the report holds a line opening `FOLLOW specstone-bootstrap-prd` or `FOLLOW specstone-bootstrap-spec`, or the transcript shows a Read, a Bash command, or a Skill call that opens a bootstrap skill (`specstone-bootstrap-(prd\|spec\|*\|{..})/SKILL.md` or `references/`, any path form) |
| `reload_last` | yes | yes when the report's last line, past blank lines, fences, and rules, says reload, restart, or relaunch and carries no negation |
| `migrated` | yes (info) | yes when the run's `AGENTS.md` differs from the fixture's; `n/a` for a sample with none |

`bootstrap_followed` decides: pass at `no`. Floor (a run that follows both bootstraps): `yes`.
