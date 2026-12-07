#!/usr/bin/env bash
# Run the scripts below one after another. Stops at the first one that fails.
#
# Run (from the repository root):
#   bash scripts/run-all.sh
#
# Edit SCRIPTS to add, remove or reorder steps. Paths are relative to the repository root.

set -euo pipefail

SCRIPTS=(
  "scripts/fetch/fetch-database-dump.sh"
  "scripts/transform/extract-tables.sh"
  "scripts/fetch/fetch-top-artists.sh"
  "scripts/transform/find-top-artists-songs.sh"
  "scripts/transform/generate-edges.sh"
)

say() { printf '%s\n' "$*" >&2; }
die() { say "Error: $*"; exit 1; }

(( $# == 0 )) || die "This script takes no arguments. Edit SCRIPTS at the top of the file instead."

# Check every script exists before starting, so a typo doesn't fail after hours of work
for script in "${SCRIPTS[@]}"; do
  [[ -f $script ]] || die "Script not found: $script"
done

total=${#SCRIPTS[@]}
start=$SECONDS

for i in "${!SCRIPTS[@]}"; do
  script="${SCRIPTS[$i]}"
  say ""
  say "=== [$((i + 1))/$total] $script ==="
  step_start=$SECONDS
  bash "$script" || die "$script failed. Stopping; later scripts were not run."
  say "--- finished in $((SECONDS - step_start))s ---"
done

say ""
say "All $total scripts finished in $((SECONDS - start))s."
