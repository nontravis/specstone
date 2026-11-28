---
approved: "086a7962f19d"
traced_from:
  - S6
verify_method: test
confirmed:
  - S6 9cb619473c43
---

# Failed save undo

## Statement

The Tidy web app shall undo on screen 100 % of task changes that fail to save, and show a save-failure message beside the list.

## Input / Output

**Output**

| Field | Notes |
|---|---|
| Save-failure message | "Couldn't save. Check your connection." |

## Edge cases

1. E01 — an add gets no reply or a network error → the app re-sends it with the same task ID up to 2 times, 2 s apart. A re-send answered as already existing counts as saved. With no save after the last re-send, the new task leaves the list, and a later re-add by the User is a new task.
2. E02 — a delete fails → the task returns to its place.

## Rationale

The app shows each change before the API confirms it, per [NFR-P01](../../../GNFR.md#performance), so a failed save must be undone on screen.

## Verification

- **Pass criteria:** each edge case holds.
  - A failed mark done, and a failed edit, each show the task as it was.
- **Level:** end to end
