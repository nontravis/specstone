#!/usr/bin/env bash
# Runs `specstone check` in the project/ folder of every examples/*/ and fails when any finding is left.
# The README and saved outputs sit beside project/, where check never reads them as code.
# Usage: tool/check_examples.sh <path to the specstone binary>; needs jq.
set -euo pipefail
command -v jq >/dev/null || { echo "tool/check_examples.sh needs jq"; exit 1; }

specstone="$1"
root="$(cd "$(dirname "$0")/.." && pwd)"
status=0
shopt -s nullglob
dirs=("$root"/examples/*/)
if (( ${#dirs[@]} == 0 )); then
  echo "no example folder under examples/"
  exit 1
fi

for dir in "${dirs[@]}"; do
  name="$(basename "$dir")"
  if [[ ! -f "$dir/project/.specstone/config.yaml" ]]; then
    echo "examples/$name: no project/.specstone/config.yaml"
    status=1
    continue
  fi
  rc=0
  report="$(cd "$dir/project" && "$specstone" check --json)" || rc=$?
  if ! jq -e '.findings' >/dev/null 2>&1 <<<"$report"; then
    echo "examples/$name: check failed (exit $rc) without a findings report; run it in examples/$name/project"
    status=1
    continue
  fi
  # WORKAROUND: config cannot decline agent file groups, and examples ship no agent files, so each example
  # reports one "agent files are not offered yet" finding per group; remove this filter when roadmap phase
  # agent-group-opt-out ships a config opt-out.
  left="$(jq '[.findings[] | select(.kind != "agent_block_stale" or (.message | contains("not offered yet") | not))]' <<<"$report")"
  count="$(jq length <<<"$left")"
  if [[ "$count" != 0 ]]; then
    echo "examples/$name: $count finding(s)"
    jq -r '.[] | "  \(.path):\(.line): \(.kind): \(.message)"' <<<"$left"
    status=1
  else
    echo "examples/$name: ok"
  fi
done

exit "$status"
