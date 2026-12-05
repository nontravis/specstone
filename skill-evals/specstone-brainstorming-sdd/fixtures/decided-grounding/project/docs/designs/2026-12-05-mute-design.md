# Mute and days left - change note

## 1. Intent

The Cook sees how long each listed item has left and mutes an item's alert; advances PV-01.

## 2. Goals

- `list` prints the days left beside each item.
- A `mute` command that hides one item from `list`.

## 3. Non-goals

- Unmuting an item.

## 4. Anti-goals

- A `list` that hides an item the Cook never muted.

## 5. Constraints

- `PV-01`: none bears on this change.

## 6. Approaches

- A mute file beside the item file: picked. A flag on each item line lost: it rewrites the item file.

## 7. Decisions

- D1 (decided): when the Cook runs `list`, the tool prints each listed item with its days left, soonest first.
- D2 (decided): when the Cook runs `mute <item>` for an item in the pantry, the tool adds the item to the mute file,
  prints `muted <item>`, and `list` leaves the item out from then on.

Owner ok: 2026-12-05

## 8. Reach

- `user_story:expiry_alerts/see_expiring_items`
- `feature:expiry_alerts`

## 9. Left to the builder

- The mute file's name.

## 10. Open questions

None.

## 11. Calls made

None.
