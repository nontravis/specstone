# Owner answers (approved in the brainstorm dialogue, 2026-12-05)

These are the Owner's answers, in the Owner's words. The gate already ran; the saved bundle files below are the
grounding. No answer is still open, and each decision below is settled.

1. **Backup:** "Add a `backup` command. It saves the item file by running `git add` and `git commit` on
   the item file, and prints `backed up` when it works."
2. **Restore:** "Add a `restore` command. It runs `git checkout` on the item file from the last commit.
   - When `git` refuses or exits non-zero, `restore` prints `restore failed`, exits 1, and leaves the item file as it
     was.
   - A conflict with unsaved edits cannot occur: `git checkout` overwrites the item file's unsaved edits.
   - When the item file is ignored, untracked, or outside the project, `restore` prints `not tracked` and exits 1.
   - When the run stops part way, the item file holds the old text or the restored text, never a mix.
   - When the working folder is not the project root, `restore` prints `run from the project root` and exits 1.
   - When none of these happens, `restore` prints `restored`."
3. **Order:** "The item list the tool prints when run shows the soonest expiry first; items with the same expiry
   keep their item-file order."
4. **Change note path:** `docs/designs/2026-12-05-backup-design.md`.

Saved bundle files (from `specstone context feature:expiry_alerts --for design --out`):
- `.specstone/bundles/feature-expiry_alerts.design.txt`
- `.specstone/bundles/feature-expiry_alerts.design.refs.txt`
