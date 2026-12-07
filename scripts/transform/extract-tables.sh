#!/usr/bin/env bash
# Extract the necessary tables from the compressed MusicBrainz database dump. This takes 30+ minutes
# and should be done only once. Use the extracted tables afterwards.
#
# Run (from the repository root):
#   bash scripts/transform/extract-tables.sh
#
# The script takes no arguments. The dump is read from DATABASE_DUMP_FILE and the tables
# (REQUIRED_TABLES) end up in TABLES_DIRECTORY/<table>; both are set in scripts/configuration.sh.
# Nothing is downloaded by this script. Tables that are already present are skipped, and if all
# of them are present the dump is not read at all.
#
# If lbzip2 is installed it is used automatically and is much faster.

set -euo pipefail

source "scripts/configuration.sh"

EXTRACT_DIR="$TEMPORARY_DIRECTORY/.extracting"  # Scratch folder, removed when the script finishes

say() { printf '%s\n' "$*" >&2; }
die() { say "Error: $*"; exit 1; }

(( $# == 0 )) || die "This script takes no arguments. Edit the constants at the top of the file instead."

[[ -f $DATABASE_DUMP_FILE ]] || die "Dump file not found: $DATABASE_DUMP_FILE. Run fetch-database-dump.sh first."

mkdir -p "$TABLES_DIRECTORY"

missing=()
for t in "${REQUIRED_TABLES[@]}"; do [[ -s $TABLES_DIRECTORY/$t ]] || missing+=("$t"); done
if (( ${#missing[@]} == 0 )); then
  say "All tables are already in $TABLES_DIRECTORY; nothing to do."
  exit 0
fi

# Extract into a temporary folder and move the files into place only when tar succeeds,
# so an interrupted run never leaves a half-written table behind.
rm -rf "$EXTRACT_DIR"
mkdir -p "$EXTRACT_DIR"
members=(); for t in "${missing[@]}"; do members+=("mbdump/$t"); done
say "Extracting ${missing[*]} from the dump (slow: often 30+ minutes)"
if command -v lbzip2 > /dev/null 2>&1; then
  tar -I lbzip2 -xf "$DATABASE_DUMP_FILE" -C "$EXTRACT_DIR" "${members[@]}" || die "Extraction failed. Check disk space and the dump file."
else
  tar -xf "$DATABASE_DUMP_FILE" -C "$EXTRACT_DIR" "${members[@]}" || die "Extraction failed. Check disk space and the dump file."
fi
for t in "${missing[@]}"; do
  [[ -s $EXTRACT_DIR/mbdump/$t ]] || die "Table $t missing or empty after extraction."
done
for t in "${missing[@]}"; do mv -f "$EXTRACT_DIR/mbdump/$t" "$TABLES_DIRECTORY/$t"; done
rm -rf "$EXTRACT_DIR"

say "Done: tables are in $TABLES_DIRECTORY. Next, run find-top-artists-songs.sh."
