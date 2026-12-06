#!/usr/bin/env bash
# Generate edges.csv (undirected collaboration edges between top artists) from the songs file.
#
#   ./generate-edges.sh --songs=data/top-artists-songs.csv --nodes=data/nodes.csv --out=data/edges.csv
#
#   --songs  CSV with the header "song title,credited artists"; artists are separated by "; ".
#   --nodes  Single-column CSV of the top artists (an optional header row is skipped).
#   --out    Output file, with the header "artist,other artist,song title". Overwritten.
#
# For each song, the credited artists that are in nodes.csv are paired up: one line per pair of
# top artists on that song (3 top artists on a song give 3 edges; artists not in nodes.csv
# create no edges). Each pair appears once per song, since the edges are undirected. Names are
# compared case-insensitively for ASCII letters only, and the artist names written to the
# output are spelled as in nodes.csv so the two files line up.

set -euo pipefail
export LC_ALL=C
AWK="${AWK:-awk}"

die() { printf 'Error: %s\n' "$*" >&2; exit 1; }
usage() { die "Usage: $0 --songs=<songs csv> --nodes=<nodes csv> --out=<edges csv>"; }

songs="" nodes="" out=""
for a in "$@"; do
  case "$a" in
    --songs=*) songs="${a#*=}" ;;
    --nodes=*) nodes="${a#*=}" ;;
    --out=*) out="${a#*=}" ;;
    *) printf 'Unknown option: %s\n' "$a" >&2; usage ;;
  esac
done
[[ -n $songs && -n $nodes && -n $out ]] || usage
[[ -f $songs ]] || die "Songs file not found: $songs"
[[ -f $nodes ]] || die "Nodes file not found: $nodes"
[[ ! $out -ef $songs && ! $out -ef $nodes ]] || die "The output file must differ from the input files."
mkdir -p "$(dirname "$out")"

$AWK -v nodes="$nodes" -v out="$out" '
# Lower case, curly apostrophe -> straight, so names compare reliably
function norm(s) { s = tolower(s); gsub("\342\200\231", "\047", s); return s }
# Split one CSV line into f[1..n], handling "quoted, fields" and "" escapes
function parse(line, f,   n, i, c, cur, inq, len) {
  if (index(line, "\"") == 0) return split(line, f, ",")
  n = 0; cur = ""; inq = 0; len = length(line)
  for (i = 1; i <= len; i++) {
    c = substr(line, i, 1)
    if (inq) {
      if (c == "\"") { if (substr(line, i + 1, 1) == "\"") { cur = cur "\""; i++ } else inq = 0 }
      else cur = cur c
    } else if (c == "\"") inq = 1
    else if (c == ",") { f[++n] = cur; cur = "" }
    else cur = cur c
  }
  f[++n] = cur
  return n
}
function q(x) {
  if (index(x, "\"") || index(x, ",")) { gsub("\"", "\"\"", x); return "\"" x "\"" }
  return x
}
BEGIN {
  nl = 0; nn = 0
  while ((getline line < nodes) > 0) {
    nl++
    sub(/\r$/, "", line)
    if (nl == 1) sub(/^\357\273\277/, "", line)
    gsub(/^[ \t]+|[ \t]+$/, "", line)
    if (nl == 1 && tolower(line) ~ /^"?(artists?|names?|artist[ _]?names?)"?$/) continue
    if (line == "") continue
    parse(line, f)
    key = norm(f[1])
    if (!(key in node)) { node[key] = f[1]; order[++nn] = key }
  }
  close(nodes)
  if (nn == 0) { print "Error: no artists found in " nodes > "/dev/stderr"; exit 1 }
  print "artist,other artist,song title" > out
}
{ sub(/\r$/, "") }
NR == 1 && $0 == "song title,credited artists" { next }
$0 == "" { next }
{
  nsongs++
  if (parse($0, f) != 2) { bad++; next }
  title = f[1]
  m = split(f[2], art, "; ")
  k = 0; delete got
  for (i = 1; i <= m; i++) {
    key = norm(art[i])
    if (key in node) {
      seen[key] = 1
      if (!(key in got)) { got[key] = 1; list[++k] = key }
    }
  }
  if (k >= 2) {
    nmulti++
    for (i = 1; i < k; i++) for (j = i + 1; j <= k; j++) {
      print q(node[list[i]]) "," q(node[list[j]]) "," q(title) > out
      nedges++
      linked[list[i]] = 1; linked[list[j]] = 1
    }
  }
}
END {
  close(out)
  printf "Read %d songs; %d have 2+ top artists; wrote %d edges to %s\n", nsongs, nmulti, nedges, out > "/dev/stderr"
  if (bad) printf "Skipped %d malformed lines (expected 2 columns)\n", bad > "/dev/stderr"
  nlinked = 0; nunseen = 0
  for (i = 1; i <= nn; i++) { if (order[i] in linked) nlinked++; if (!(order[i] in seen)) unseen[++nunseen] = node[order[i]] }
  printf "%d of %d nodes have at least one edge\n", nlinked, nn > "/dev/stderr"
  if (nunseen) {
    printf "%d nodes never appear by name in the songs file (check spelling):\n", nunseen > "/dev/stderr"
    for (i = 1; i <= nunseen && i <= 25; i++) print "  " unseen[i] > "/dev/stderr"
    if (nunseen > 25) printf "  ... and %d more\n", nunseen - 25 > "/dev/stderr"
  }
}' "$songs"
