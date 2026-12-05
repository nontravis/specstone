# Item folders and a longer alert window — design

Status: written by the runner 2026-11-18; awaiting the Owner's approval.

## 1. Intent

The Cook keeps one item file per shelf in one folder, and wants a longer alert window out of the box.
- **Goals:** `--items` takes a folder; the alert window defaults to 5 days; the refusal of `expiry_days` names its
  range.
- **Non-goals:** a folder read that walks subfolders; any item file format but CSV.
- **Actors:** `Cook`.
- **Vision:** PV-01.

## 2. Constraints

- `--items` names the item file (`fr:expiry_alerts/see_expiring_items/list_expiring_items#input_output`).
- A broken line in the item file is named and nothing is listed (`user_story:expiry_alerts/see_expiring_items`,
  Scenario 2).

## 3. Rulings

- 2026-11-18 Owner: "`--items` takes a folder too, and reads every CSV file in it."
- 2026-11-18 Owner: "Five days by default, not three"; supersedes "`expiry_days` 3".
- 2026-11-18 Owner: "When it refuses the days, tell me the range."

## 4. Approaches

1. **Picked: `--items` takes a file or a folder.** One flag for both.
2. **Lost: a new `--folder` flag.** Two flags that exclude each other.

## 5. Decisions

**D1 — `--items` takes a folder.** A folder path reads every `.csv` file directly in it, in name order, as one item
list. Owner doc: `fr:expiry_alerts/see_expiring_items/list_expiring_items`. Terms searched: "`--items`", "item file".

| Input | Result | Read by |
|---|---|---|
| `--items` absent | `items.csv` in the working folder, as today | `pantry` |
| `--items stock.csv` (a file) | that file, as today | `pantry` |
| `--items shelves/` (a folder relative to the working folder) | every `.csv` file in `shelves/` | `pantry` |
| `--items /srv/pantry/shelves/` (an absolute folder) | every `.csv` file in that folder | `pantry` |
| `--items empty/` (a folder with no `.csv` file) | refused; the message reads `no item file in empty/` | `pantry` |
| a folder whose `b.csv` holds a broken line | as for one item file: the tool names the line and lists nothing | `pantry` |

**D2 — The alert window defaults to 5 days.** `expiry_days` defaults to 5, up from 3; its range stays. Owner doc:
`fr:expiry_alerts/configure_alerts/load_settings`. Terms searched: "`expiry_days` 3", "default 3", "defaults".

| Input | Result | Read by |
|---|---|---|
| `expiry_days` absent, or no settings file | the window is 5 days | `pantry` |
| `expiry_days: 3` | the window is 3 days | `pantry` |

**D3 — The refusal of `expiry_days` names its range.** The tool still refuses an `expiry_days` outside 1 to 30, and
its message names the key and the range. `load_settings` E02 states the refusal and its message in one sentence, since
`specstone check` passes a sentence of up to 40 words. Owner doc: `fr:expiry_alerts/configure_alerts/load_settings`.
Terms searched: "refuses the file", "names the key".

| Input | Result | Read by |
|---|---|---|
| `expiry_days: 0` | refused; the message reads `expiry_days must be 1 to 30` | `pantry` |
| `expiry_days: 31` | refused; the same message | `pantry` |
| `expiry_days: 12` | the window is 12 days | `pantry` |

## 6. Docs to change

| Doc | Sections | Decisions |
|---|---|---|
| `fr:expiry_alerts/see_expiring_items/list_expiring_items` | input_output, edge_cases | D1 |
| `fr:expiry_alerts/configure_alerts/load_settings` | input_output, edge_cases | D2, D3 |

## 7. Open questions

None.
