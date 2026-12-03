---
approved: "2e0afa044266"
traced_from:
  - S2
verify_method: inspection
confirmed:
  - S2 4e6402783c0c
---

# Walkthrough steps and release

## Statement

The brand shall show the command and its output in 100 % of the steps of each published walkthrough.

## Input / Output

**Output**
| Field | Notes |
|---|---|
| Step | One step of the run: the command and its output. |
| Release | At the walkthrough's end: the name of the Specstone release the run used, with a link to that release. |

## Edge cases

No edge case: the Statement and the Output rows state every outcome of the decided behavior.

## Rationale

A reader repeats the run only from each step's real command and output, the value the [positioning](../../../../specs/marketing/POSITIONING.md#value) names. The step-by-step run is the trigger from Engaged to Trying in the [lifecycle](../../../../specs/marketing/LIFECYCLE.md#triggers). The release link leads to the [GitHub repository](../../../../specs/marketing/channels/github.md), which holds the release notes.

## Verification

- **Pass criteria:** each edge case holds.
  - Every step of each published walkthrough shows its command and output.
  - Every published walkthrough ends with the name of the Specstone release the run used and a link to it.
- **Level:** end to end, per published walkthrough
