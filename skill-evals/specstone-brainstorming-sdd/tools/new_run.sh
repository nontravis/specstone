#!/usr/bin/env bash
# Make a fresh run copy of a fixture: runs/<eval>/<side>-<n>/project, a git repo at its baseline commit, side refs in.
# Rerunning the same <eval> <side> <n> deletes that run dir first, so a reset is the same command.
# Usage: tools/new_run.sh <eval> <old|new|old2|new2|old3|new3> <n>
set -euo pipefail

eval_name="${1:-}"
side="${2:-}"
n="${3:-}"
evals_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fixture="$evals_dir/fixtures/$eval_name/project"
case "$side" in
  old|new|old2|new2|old3|new3) ;;
  *) side="" ;;
esac
# Checked before any folder is deleted or made, so a bad call writes nothing.
if [[ -z "$side" || -z "$n" || ! -d "$fixture" ]]; then
  echo "usage: new_run.sh <eval: a folder of fixtures/> <old|new|old2|new2|old3|new3> <n>" >&2
  exit 64
fi

run_dir="$evals_dir/runs/$eval_name/$side-$n"
rm -rf "$run_dir"
mkdir -p "$run_dir"
cp -R "$fixture" "$run_dir/project"
project="$run_dir/project"
# The workspace .gitignore drops .claude/skills/; .agents/skills/ holds the same files, so restore from it.
mkdir -p "$project/.claude/skills"
cp -R "$project/.agents/skills/." "$project/.claude/skills/"
"$evals_dir/tools/install_refs.sh" "$side" "$project"
git -C "$project" init -q
git -C "$project" add -A
git -C "$project" -c user.name=eval -c user.email=eval@localhost commit -q -m baseline
echo "$project"
