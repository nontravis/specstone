# Write the plan in main

Read this at step 2, before any dispatch. The main session writes the plan itself only when all three conditions of
section 1 hold; section 2 gives the dispatch for every other case. A host with no subagent skips the test, as step 2 of
`SKILL.md` gives.

## 1. The test

Each condition is a fact read from this session's history or from CLI output, never from a doc file.

1. This session ran a `specstone context … --out` call naming every target (each story of an approved drafts list),
   or, for a Build-first change sent with no targets, its condition 2 Ground call names every doc the change note's
   `## Reach` lists (a feature through its stories, an FR through its story), and this session has run no `set`, `new`, `move`, `rename`, or writer dispatch since.
2. The Ground call, `specstone context … --for implement --out --groups`, you run as the agent file's Ground source 1
   and Workflow step 2 give, exits 0 and prints no `==> group` line.
3. The bundle names no code path in any target's record entry or `covers:` entry, or it prints at least one
   `==> change shape:` block whose shape fits. A shape fits only when the change's decisions (a Build-first note's
   decided lines, or the targets' statements) are of the kind its `name` states, and a printed shape that does not fit
   counts as not printed.

Check the conditions in order, except for a Build-first change sent with no targets: its condition 2 call runs first,
and condition 1 reads it. Otherwise condition 2's call runs only when condition 1 holds, and condition 3 reads that
call's bundle. A failing condition 1 runs no `context` call. Your condition 2 call stands as the agent file's Ground
source 1 call, so a passing test runs no second one.

A non-zero exit fails condition 2.

When all three hold, follow `../../../agents/specstone-plan-engineer.md` under the same inputs and `report:` path a
dispatch would get, writing its one plan file and its report. When following it would open a code file, stop and
dispatch as section 2 gives.

## 2. A failed condition

When a condition fails, dispatch `specstone-plan-engineer` as step 2 of `SKILL.md` gives, and let it run its own Ground
call.

While a dispatch can run, read no more of the bundle you saved than its `==> ` headers and its implementation lines.

## 3. Answer rounds

When you wrote the plan, the relay, the answer rounds, and the run question go as for a dispatched plan, and the plan
takes the fresh check of `fresh-read.md` before the Owner sees it.

The agent that answered the last round takes the next one.

A round needs a code read when an answer names a code path, or when that round's Ground call fails condition 2 or 3.

When an answer round needs no code read, you answer it, unless the agent that
answered the last round is live.

You follow the agent file again under step 2's inputs plus `answers:` and `plan path:` as step 3 item 2 gives, then
relay its report as step 3 item 3 gives.

When an answer round needs a code read, a fresh `specstone-plan-engineer` takes it by the same send.

## 4. Write from change shapes

When condition 3 held on a fitting change shape, the plan skips the agent file's Ground source 2 and opens no
`implements` path. Write each shape's `touches` entry as one step of the plan, naming its `path` and `do`. A `path` so
named counts as a file known without opening, and no code file is opened.

When the plan needs a file that no fitting shape's `touches` names, stop and dispatch `specstone-plan-engineer` as
section 2 gives.

The plan then takes the fresh check of `fresh-read.md`.

## 5. A Change shape block

When a plan reply holds a `Change shape:` block, show it to the Owner word for word, inside the relay, and ask the
Owner once per block for the ok, in the round of the questions of step 3 item 2.

When the Owner gives an ok, write the block under the file's shapes key in `.specstone/change_shapes.yaml` with the host's
file write, creating the file when absent: the block joins the file's list of shapes, an amendment replaces the entry
with the same `name`, and every other shape stays. Write the block in the file's existing list indentation and add the
`shapes:` key when the file lacks it. Then run
`specstone check --out "<folder>/reports/check.plan.<XXXXXX>.txt"` with no doc target, `<folder>` from
`specstone folder`, and fix any `change_shape_invalid` it reports before going on. With no ok, write nothing.

When the Owner okays an addition or amendment from the plan's last-task list, write it to
`.specstone/change_shapes.yaml` the same way, and write nothing else to that file.
