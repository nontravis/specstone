#!/usr/bin/env bash
# Install one side's skill folders and agent files into a fixture project.
#   old, old2, old3: `git archive` of packages/specstone_core/assets/agent at the commit below, extracted to
#        <run dir>/refs-<side>/ (the run dir is the project's parent): old at ea84403e (the first fix's baseline),
#        old2 at 633a135c (the second's), old3 at de68a0625 (the third's, the merge base of
#        feature/fix-root-causes-2-4-0)
#   new, new2, new3: the live files in <checkout>/packages/specstone_core/assets/agent/, copied at run time;
#        <checkout> is $SPECSTONE_CHECKOUT (a worktree holding the edits) or, unset, the checkout holding this harness
#   old3, new3: the third pass's whole-tree sides; each installs every specstone-*/ skill folder and every
#        specstone-*.md agent file
#   old, old2, new, new2 install the specstone-brainstorming-sdd folder and specstone-sdd-engineer.md only
# A later-pass side gets its own name so its runs never land in an earlier run folder.
# Usage: [SPECSTONE_CHECKOUT=<dir>] tools/install_refs.sh <old|new|old2|new2|old3|new3> <project dir>
set -euo pipefail

side="${1:-}"
project="${2:-}"
evals_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
checkout="${SPECSTONE_CHECKOUT:-$(cd "$evals_dir/../.." && pwd)}"
agent_path="packages/specstone_core/assets/agent"

case "$side" in
  old) commit="ea84403e" ;;
  old2) commit="633a135c" ;;
  old3) commit="de68a0625" ;;
  new|new2|new3) src="$checkout/$agent_path" ;;
  *) echo "usage: install_refs.sh <old|new|old2|new2|old3|new3> <project dir>" >&2; exit 64 ;;
esac
if [[ -z "$project" || ! -f "$project/.specstone/config.yaml" ]]; then
  echo "install_refs.sh: $project holds no .specstone/config.yaml" >&2
  exit 66
fi
if [[ -n "${commit:-}" ]]; then
  src="$(dirname "$project")/refs-$side"
  rm -rf "$src"
  mkdir -p "$src"
  git -C "$checkout" archive "$commit" "$agent_path" | tar -x -C "$src" --strip-components=4
fi

# Same rewrite `specstone init` makes: the .agents copy keeps .agents/ paths and drops the Claude-only `tools:` line;
# the .claude copy points at .claude/.
install_agent() {
  local file="$1"
  grep -v '^tools: ' "$src/$file" > "$project/.agents/agents/$file"
  sed 's#\.agents/skills/#.claude/skills/#g' "$src/$file" > "$project/.claude/agents/$file"
}

mkdir -p "$project/.claude/skills" "$project/.agents/skills" "$project/.claude/agents" "$project/.agents/agents"
case "$side" in
  old3|new3)
    for dir in "$src"/specstone-*/; do
      skill="$(basename "$dir")"
      for host in .claude .agents; do
        rm -rf "$project/$host/skills/$skill"
        cp -R "$src/$skill" "$project/$host/skills/$skill"
      done
    done
    for file in "$src"/specstone-*.md; do install_agent "$(basename "$file")"; done
    ;;
  *)
    skill="specstone-brainstorming-sdd"
    for host in .claude .agents; do
      rm -rf "$project/$host/skills/$skill"
      cp -R "$src/$skill" "$project/$host/skills/$skill"
    done
    install_agent "specstone-sdd-engineer.md"
    ;;
esac
printf '%s\n' "$side" > "$project/.specstone/eval-side"
echo "installed $side refs into $project"
