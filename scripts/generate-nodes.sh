#!/usr/bin/env bash
# Generate nodes.csv as an exact copy of the top artists CSV.
#
#   ./make_nodes.sh --in=data/raw/top-artists.csv --out=data/nodes.csv
#
#   --in   Path of the top artists CSV to copy.
#   --out  Path of the file to write (its folder is created if needed; an existing
#          file is overwritten).

set -euo pipefail

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
usage() { die "Usage: $0 --in=<top artists csv> --out=<nodes csv>"; }

in="" out=""
for a in "$@"; do
  case "$a" in
    --in=*) in="${a#*=}" ;;
    --out=*) out="${a#*=}" ;;
    *) printf 'Unknown option: %s\n' "$a" >&2; usage ;;
  esac
done
[[ -n $in && -n $out ]] || usage
[[ -f $in ]] || die "Input file not found: $in"
[[ ! $in -ef $out ]] || die "Input and output are the same file."

mkdir -p "$(dirname "$out")"
cp -f -- "$in" "$out"
printf 'Wrote %s (%s lines)\n' "$out" "$(wc -l < "$out")" >&2
