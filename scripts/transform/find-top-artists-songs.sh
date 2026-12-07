#!/usr/bin/env bash
# List every MusicBrainz recording (from already-extracted db dump tables) that features at least two artists from a file of artist names, and save: song title, credited artists.
#
# Run (from the repository root):
#   bash scripts/transform/find-top-artists-songs.sh
#
# The script takes no arguments. Change the constants below, or the shared paths in
# scripts/configuration.sh:
#
#   TOP_ARTISTS_FILE        CSV with the artist name in the FIRST column (any further columns, such
#                           as streams_millions, are ignored). Names containing commas or quotes
#                           may be quoted the CSV way ("Tyler, The Creator"). A first line whose
#                           first column is artist, artists, name, names or artist_name is treated
#                           as a header and skipped; blank lines are ignored.
#   TABLES_DIRECTORY        Folder holding the extracted tables artist, artist_credit_name and
#                           recording, either directly in it or in a mbdump/ subfolder.
#   TOP_ARTISTS_SONGS_FILE  Output file, comma separated, fields quoted only when needed.
#                           If it exists, only lines not already in it are appended
#                           (unless OVERWRITE=1 below).
#
# Names are matched case-insensitively for ASCII letters only. A name is used only when exactly one MusicBrainz artist has it; skipped names are listed in the console. Recordings with the same title and credited artists collapse into one line.

set -euo pipefail
export LC_ALL=C

source "scripts/configuration.sh"

AWK="awk"                                                   # Change to gawk if your awk is too old
TAB=$'\t'
MIN_ARTISTS=2                                               # A song needs at least this many of your artists
OVERWRITE=0                                                 # 1 = replace the output file instead of appending
WORK_DIR="$TEMP_DATA_DIR/find-top-artists-songs"      # Scratch files; can be deleted afterwards

say() { printf '%s\n' "$*" >&2; }
die() { say "Error: $*"; exit 1; }

(( $# == 0 )) || die "This script takes no arguments. Edit the constants at the top of the file instead."

[[ $MIN_ARTISTS =~ ^[1-9][0-9]*$ ]] || die "MIN_ARTISTS must be a whole number of at least 1"
[[ -f $TOP_ARTISTS_FILE ]] || die "Artists file not found: $TOP_ARTISTS_FILE. Run fetch-top-artists.sh first."
[[ -d $TABLES_DIRECTORY ]] || die "Tables folder not found: $TABLES_DIRECTORY. Run extract-tables.sh first."
mkdir -p "$WORK_DIR"

# Shared awk helpers. clean() undoes PostgreSQL escaping and keeps values on one line.
# norm() makes a name comparable (lower case, curly apostrophe -> straight).
LIB='
function clean(s,   out, i, c, n, d) {
  if (index(s, "\\") == 0) return s
  out = ""; n = length(s)
  for (i = 1; i <= n; i++) {
    c = substr(s, i, 1)
    if (c == "\\" && i < n) {
      i++; d = substr(s, i, 1)
      if (d == "t" || d == "n" || d == "r") out = out " "; else out = out d
    } else out = out c
  }
  return out
}
function norm(s) { s = tolower(clean(s)); gsub("\342\200\231", "\047", s); return s }
function load(f, arr,   l) { while ((getline l < f) > 0) arr[l] = 1; close(f) }
function q(x) {
  if (index(x, "\"") || index(x, ",")) { gsub("\"", "\"\"", x); return "\"" x "\"" }
  return x
}
# First column of a CSV line. A quoted column may contain commas, and "" means one quote.
function first_field(s,   i, n, c, res) {
  if (substr(s, 1, 1) == "\"") {
    res = ""; n = length(s)
    for (i = 2; i <= n; i++) {
      c = substr(s, i, 1)
      if (c == "\"") {
        if (substr(s, i + 1, 1) == "\"") { res = res "\""; i++ }
        else break
      } else res = res c
    }
    return res
  }
  i = index(s, ",")
  return i ? substr(s, 1, i - 1) : s
}
'

# ---------- read the artists file ----------
names="$WORK_DIR/wanted_names.txt"
clean_in="$WORK_DIR/artists_input.txt"
tr -d '\r' < "$TOP_ARTISTS_FILE" | sed '1s/^\xEF\xBB\xBF//' > "$clean_in"
$AWK "$LIB"'
{ gsub(/^[ \t]+|[ \t]+$/, "") }
$0 == "" { next }
{
  # Only the first column is the artist name (the rest, e.g. streams_millions, is ignored)
  f = first_field($0)
  gsub(/^[ \t]+|[ \t]+$/, "", f)
}
NR == 1 && tolower(f) ~ /^(artists?|names?|artist[ _]?names?)$/ { next }   # header row
f == "" { next }
{ print norm(f) }' "$clean_in" | sort -u > "$names"
[[ -s $names ]] || die "No artist names found in $TOP_ARTISTS_FILE"
say "Artists to look for: $(wc -l < "$names") names"

# ---------- locate the extracted tables ----------
find_table() {
  local c
  for c in "$TABLES_DIRECTORY/$1" "$TABLES_DIRECTORY/mbdump/$1"; do
    if [[ -f $c ]]; then echo "$c"; return 0; fi
  done
  return 1
}
missing=()
for t in "${REQUIRED_TABLES[@]}"; do find_table "$t" > /dev/null || missing+=("$t"); done
(( ${#missing[@]} == 0 )) || die "Tables not found in $TABLES_DIRECTORY: ${missing[*]}. Run extract-tables.sh first."
# One folder of links, so the rest of the script can use a single path per table
T="$WORK_DIR/linked/mbdump"
mkdir -p "$T"
for t in "${REQUIRED_TABLES[@]}"; do ln -sfn "$(realpath "$(find_table "$t")")" "$T/$t"; done

# ---------- find the matching artists ----------
say "Matching artists"
targets="$WORK_DIR/targets.txt"; skipped="$WORK_DIR/skipped_names.txt"
: > "$targets"; : > "$skipped"
$AWK -F'\t' -v nf="$names" -v tf="$targets" -v sf="$skipped" "$LIB"'
BEGIN { load(nf, w) }
{ k = norm($3); if (k in w) { cnt[k]++; nid[k] = $1 } }
END {
  for (k in w) { if (cnt[k] == 1) print nid[k] > tf; else print k "\t" (cnt[k] + 0) > sf }
  close(tf); close(sf)
}' "$T/artist"
if [[ -s $skipped ]]; then
  say "$(wc -l < "$skipped") names skipped (not found, or more than one MusicBrainz artist has that name; count after the tab):"
  head -n 25 "$skipped" | sed 's/^/  /' >&2
fi
[[ -s $targets ]] || die "None of the artists could be matched."
say "Matched $(wc -l < "$targets") MusicBrainz artists"

# ---------- songs credited to them ----------
say "Finding credits with at least $MIN_ARTISTS of your artists"
credits="$WORK_DIR/credits.txt"
# A credit qualifies once it lists $MIN_ARTISTS distinct artists from your file
$AWK -F'\t' -v tf="$targets" -v min="$MIN_ARTISTS" "$LIB"'
BEGIN { load(tf, t) }
($3 in t) && !(($1 SUBSEP $3) in s) { s[$1, $3] = 1; n[$1]++; if (n[$1] == min) print $1 }' "$T/artist_credit_name" > "$credits"
[[ -s $credits ]] || die "No songs credit at least $MIN_ARTISTS of the artists."

say "Listing every credited artist"
acn_sub="$WORK_DIR/credit_members.txt"
$AWK -F'\t' -v cf="$credits" "$LIB"'
BEGIN { load(cf, c) }
$1 in c { print $1 "\t" $2 "\t" $3 }' "$T/artist_credit_name" > "$acn_sub"
cut -f3 "$acn_sub" | sort -u > "$WORK_DIR/credit_artist_ids.txt"
$AWK -F'\t' -v af="$WORK_DIR/credit_artist_ids.txt" "$LIB"'
BEGIN { load(af, a) }
$1 in a { print $1 "\t" clean($3) }' "$T/artist" > "$WORK_DIR/artist_names.txt"
credited="$WORK_DIR/credited.txt"
sort -t "$TAB" -k1,1n -k2,2n "$acn_sub" |
  $AWK -F'\t' -v nf="$WORK_DIR/artist_names.txt" '
BEGIN { while ((getline l < nf) > 0) { split(l, p, "\t"); nm[p[1]] = p[2] } close(nf) }
{ if ($1 != cur) { if (cur != "") print cur "\t" s; cur = $1; s = nm[$3] } else s = s "; " nm[$3] }
END { if (cur != "") print cur "\t" s }' > "$credited"

say "Finding songs"
songs="$WORK_DIR/songs.txt"
$AWK -F'\t' -v cf="$credits" "$LIB"'
BEGIN { load(cf, c) }
($4 in c) && $9 != "t" { print $1 "\t" $4 "\t" clean($3) }' "$T/recording" |
  sort -t "$TAB" -k1,1n > "$songs"
say "Found $(wc -l < "$songs") recordings"

# ---------- write, skipping lines that are already in the file ----------
mkdir -p "$(dirname "$TOP_ARTISTS_SONGS_FILE")"
header="song title,credited artists"
if [[ $OVERWRITE -eq 1 || ! -s $TOP_ARTISTS_SONGS_FILE ]]; then
  echo "$header" > "$TOP_ARTISTS_SONGS_FILE"; existing=""
else
  existing="$TOP_ARTISTS_SONGS_FILE"
  [[ -z $(tail -c1 "$TOP_ARTISTS_SONGS_FILE") ]] || echo >> "$TOP_ARTISTS_SONGS_FILE"   # make sure the last line ends with a newline
fi
before=$(wc -l < "$TOP_ARTISTS_SONGS_FILE")
$AWK -F'\t' -v cf="$credited" -v ex="$existing" "$LIB"'
BEGIN {
  while ((getline l < cf) > 0) { split(l, p, "\t"); cr[p[1]] = p[2] } close(cf)
  if (ex != "") load(ex, seen)
}
{
  line = q($3) "," q(cr[$2])
  if (!(line in seen)) { seen[line] = 1; print line }
}' "$songs" >> "$TOP_ARTISTS_SONGS_FILE"
after=$(wc -l < "$TOP_ARTISTS_SONGS_FILE")

say "Done: $(wc -l < "$songs") recordings found, $((after - before)) new lines written to $TOP_ARTISTS_SONGS_FILE."
say "You can delete the '$WORK_DIR' folder to reclaim disk space."
