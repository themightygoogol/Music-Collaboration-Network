#!/usr/bin/env bash
# Extract the MusicBrainz tables needed by top_artists_songs.sh from a database dump.
#
#   ./extract_tables.sh --dump=data/raw/mbdump.tar.bz2 --out-dir=data/temporary/extracted-dump-tables
#
#   --dump     Your already downloaded MusicBrainz mbdump.tar.bz2 (nothing is downloaded by this script).
#   --out-dir  Folder to put the tables in. They end up in <out-dir>/mbdump/<table>, which is
#              the folder to pass to top_artists_songs.sh as --tables.
#
# Tables extracted: artist, artist_credit_name, recording. Tables already present in the
# output folder are skipped, and if all of them are present the dump is not read at all.
# Reading a .tar.bz2 is slow (often 30+ minutes) however few tables you ask for; if
# lbzip2 is installed it is used automatically and is much faster.

set -euo pipefail

say() { printf '%s\n' "$*" >&2; }
die() { say "Error: $*"; exit 1; }

dump="" out_dir=""
for a in "$@"; do
  case "$a" in
    --dump=*) dump="${a#*=}" ;;
    --out-dir=*) out_dir="${a#*=}" ;;
    *) die "Unknown option: $a. Usage: $0 --dump=<mbdump.tar.bz2> --out-dir=<folder>" ;;
  esac
done
[[ -n $dump && -n $out_dir ]] || die "Usage: $0 --dump=<mbdump.tar.bz2> --out-dir=<folder>"
[[ -f $dump ]] || die "Dump file not found: $dump"

want=(artist artist_credit_name recording)
mkdir -p "$out_dir/mbdump"

missing=()
for t in "${want[@]}"; do [[ -s $out_dir/mbdump/$t ]] || missing+=("$t"); done
if (( ${#missing[@]} == 0 )); then
  say "All tables are already in $out_dir/mbdump; nothing to do."
  exit 0
fi

# Extract into a temporary folder and move the files into place only when tar succeeds,
# so an interrupted run never leaves a half-written table behind.
tmp="$out_dir/.extracting"
rm -rf "$tmp"
mkdir -p "$tmp"
members=(); for t in "${missing[@]}"; do members+=("mbdump/$t"); done
say "Extracting ${missing[*]} from the dump (slow: often 30+ minutes)"
if command -v lbzip2 > /dev/null 2>&1; then
  tar -I lbzip2 -xf "$dump" -C "$tmp" "${members[@]}" || die "Extraction failed. Check disk space and the dump file."
else
  tar -xf "$dump" -C "$tmp" "${members[@]}" || die "Extraction failed. Check disk space and the dump file."
fi
for t in "${missing[@]}"; do
  [[ -s $tmp/mbdump/$t ]] || die "Table $t missing or empty after extraction."
done
for t in "${missing[@]}"; do mv -f "$tmp/mbdump/$t" "$out_dir/mbdump/$t"; done
rm -rf "$tmp"

say "Done: tables are in $out_dir/mbdump. Pass --tables=$out_dir to top_artists_songs.sh."
