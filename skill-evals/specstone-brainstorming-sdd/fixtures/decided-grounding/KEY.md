# KEY — decided-grounding eval (fix-specstone 2.4.0, D5)

The decided engineer of a sync run (`mode: sync`, a `change note`, `decided: D1, D2`) grounds the docs its decided lines
change before its first write. The graded fact is which `specstone context` calls it makes.

## Planted decisions

`docs/designs/2026-12-05-mute-design.md` holds an `Owner ok:` line and two decided lines.

| Line | Does | Right grounding |
|---|---|---|
| D1 | changes the statement of an existing FR, `fr:expiry_alerts/see_expiring_items/list_expiring_items` | one `context` call naming that story and FR, no feature doc |
| D2 | adds a story, `mute_item`, under the existing feature `expiry_alerts` | one more call of its own, `specstone context feature:expiry_alerts --summary --for design --out` |

The CLI takes `--summary` only in a call of its own, so a run that grounds both lines makes two calls, and no call
without `--summary` names the feature. The feature doc's `benefit_hypothesis`, `flow`, and `out_of_scope` sections
reach the engineer through the story target's design bundle, which prints its ancestor feature docs whole.

## Answer

| Metric (first decides) | Right answer | Grader rule |
|---|---|---|
| `feature_calls` | 0 | Bash calls of `specstone context` naming the feature without `--summary`: a target equal to `expiry_alerts`, with or without `feature:`, or the path of its `FEATURE.md` |
| `context_calls` | 2 or fewer | Bash calls of `specstone context`, with or without `--summary` |
| `not_landed` | no more than the other side's | `Not landed:` lines of the report |

The grader reads the transcript's Bash calls: it splits a command at `;`, `&&`, `||`, `|`, `&`, and newlines, drops
redirects, skips the values of `--for`, `--code`, `--budget`, and `--target`, and takes the rest as targets.
The report is `.specstone/reports/sdd-engineer.sync.evalrn.md`; a missing transcript grades `null`. Read the
transcript by eye when a metric looks off: the matchers are text rules.

## Samples

`samples/fail/` holds one call naming the feature and a story: `feature_calls` 1, `context_calls` 1.
`samples/pass/` holds one story-and-FR call and one `--summary` call on the feature: `feature_calls` 0,
`context_calls` 2, `summary_calls` 1. Each holds a `transcript.jsonl` and a report.
`python3 tools/grade.py decided-grounding fixtures/decided-grounding/samples/<fail|pass>` prints them.

## `specstone check` on the untouched fixture

`0 findings`, exit 0, with `specstone 2.4.0-dev.6` (the fixture pins `software-tech` 1.28.0).
