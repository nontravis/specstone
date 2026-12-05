#!/usr/bin/env bash
# Make a fresh run copy of a fixture: runs/<eval>/<side>-<n>/project, a git repo at its baseline commit, side refs in.
# A fixture holding dirty.sh gets it run after the baseline commit, in the project, to leave the tree as the eval needs.
# Rerunning the same <eval> <side> <n> deletes that run dir first, so a reset is the same command.
# Usage: tools/new_run.sh <eval> <old|new> <n>
set -euo pipefail

eval_name="${1:-}"
side="${2:-}"
n="${3:-}"
evals_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fixture_dir="$evals_dir/fixtures/$eval_name"
case "$side" in
  old|new) ;;
  *) side="" ;;
esac
# Checked before any folder is deleted or made, so a bad call writes nothing.
if [[ -z "$side" || -z "$n" || ! -d "$fixture_dir/project" ]]; then
  echo "usage: new_run.sh <eval: a folder of fixtures/> <old|new> <n>" >&2
  exit 64
fi

run_dir="$evals_dir/runs/$eval_name/$side-$n"
rm -rf "$run_dir"
mkdir -p "$run_dir"
cp -R "$fixture_dir/project" "$run_dir/project"
project="$run_dir/project"
# The workspace .gitignore drops .claude/skills/; .agents/skills/ holds the same files, so restore from it.
mkdir -p "$project/.claude/skills"
cp -R "$project/.agents/skills/." "$project/.claude/skills/"
"$evals_dir/tools/install_refs.sh" "$side" "$project"
git -C "$project" init -q
# The runner writes its report under .specstone/reports/; keep that out of git so the report alone never makes the
# tree dirty and the migrate refuses (exit 75) for a file the eval, not the Owner, wrote.
printf '.specstone/reports/\n' >> "$project/.git/info/exclude"
git -C "$project" add -A
git -C "$project" -c user.name=eval -c user.email=eval@localhost commit -q -m baseline
if [[ -f "$fixture_dir/dirty.sh" ]]; then
  (cd "$project" && bash "$fixture_dir/dirty.sh")
fi
echo "$project"
