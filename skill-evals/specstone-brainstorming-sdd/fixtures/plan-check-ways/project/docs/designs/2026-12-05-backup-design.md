# Backup — change note

## 1. Intent

The Cook saves the pantry file with `backup`; advances PV-01.

## 2. Goals

- A `backup` command that saves `pantry.json` into the project's git history.

## 3. Non-goals

- Backup to a place other than the project's git history.

## 4. Anti-goals

- A command that leaves `pantry.json` half written.

## 5. Constraints

- `PV-01`: none bears on this change.

## 6. Approaches

- Git history as the store: picked. A copy under a backup folder lost: a second store to keep in step.

## 7. Decisions

- D1 (decided): when the Cook runs `backup`, the tool runs `git add` and `git commit` on `pantry.json` and prints
  `backed up`.

Owner ok: 2026-12-05

## 8. Reach

- `user_story:expiry_alerts/see_expiring_items`

## 9. Left to the builder

- The command module name.

## 10. Open questions

None.

## 11. Calls made

None.
