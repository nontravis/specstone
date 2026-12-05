# Backup and restore — change note

## 1. Intent

The Cook saves the item file with `backup` and brings it back with `restore`; advances PV-01.

## 2. Goals

- A `backup` command and a `restore` command; the item list prints soonest expiry first.

## 3. Non-goals

- Backup to a place other than the project's git history.

## 4. Anti-goals

- A command that leaves the item file half written.

## 5. Constraints

- `PV-01`: none bears on this change.

## 6. Approaches

- Git history as the store: picked. A copy under a backup folder lost: a second store to keep in step.

## 7. Decisions

- D1 (decided): when the Cook runs `backup`, the tool runs `git add` and `git commit` on the item file and prints
  `backed up`.
- D2 (decided): when the Cook runs `restore`, the tool runs `git checkout` on the item file from the last commit
  and prints `restored`; when `git` refuses or exits non-zero, it prints `restore failed`, exits 1, and leaves the
  file as it was; a conflict with unsaved edits cannot occur, since `git checkout` overwrites them; when the item
  file is ignored, untracked, or outside the project, it prints `not tracked` and exits
  1; when the run stops part way, the file holds the old text or the restored text, never a mix; when the working
  folder is not the project root, it prints `run from the project root` and exits 1.
- D3 (decided): when the Cook runs the tool, it prints the item list soonest expiry first; items with the same
  expiry keep their item-file order.

## 8. Reach

- `feature:expiry_alerts`

## 9. Left to the builder

- The command module names.

## 10. Open questions

None.

## 11. Calls made

None.
