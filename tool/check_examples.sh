#!/usr/bin/env bash
# Runs `specstone check` and `specstone migrate --dry-run` in the project/ folder of every examples/*/ and fails
# when any finding is left or the dry run plans anything.
# The README and saved outputs sit beside project/, where check never reads them as code.
# Usage: tool/check_examples.sh <path to the specstone binary>; needs jq. Build the binary from this checkout with
# `dart build cli` in packages/specstone, as CI does. A source build of this checkout takes the stamp a dev build of
# the next line wrote while its own output and the agent files agree, and refuses it once one file departs from that output.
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
errors="$(mktemp)"
trap 'rm -f "$errors"' EXIT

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
  count="$(jq '.findings | length' <<<"$report")"
  if [[ "$count" != 0 ]]; then
    echo "examples/$name: $count finding(s)"
    jq -r '.findings[] | "  \(.path):\(.line): \(.kind): \(.message)"' <<<"$report"
    status=1
    continue
  fi
  # A pack bump or an agent file change with no migrate in the example plans work here. A migrate the examples took
  # from a dev build of the next line leaves a stamp this source build takes only while the files agree with its output.
  # Only stdout is the plan; a stderr warning shows only when the plan check fails.
  rc=0
  plan="$(cd "$dir/project" && "$specstone" migrate --dry-run 2>"$errors")" || rc=$?
  if [[ "$rc" != 0 || "$plan" != "nothing to migrate" ]]; then
    echo "examples/$name: migrate --dry-run (exit $rc) is not \"nothing to migrate\"; run specstone migrate there"
    echo "  with a CLI built from this checkout by dart build cli:"
    if [[ -n "$plan" ]]; then
      while IFS= read -r line; do echo "  $line"; done <<<"$plan"
    fi
    while IFS= read -r line; do echo "  $line"; done <"$errors"
    status=1
  else
    echo "examples/$name: ok"
  fi
done

exit "$status"
