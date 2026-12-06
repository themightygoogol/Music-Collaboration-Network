#!/usr/bin/env bash
# List every MusicBrainz recording ("song") that features at least two artists (by default)
# from a file of artist names, and save: song title, credited artists.
#
# Works from tables already extracted by extract_tables.sh; it never reads the database dump.
# Needs only bash, awk, sort, grep, sed and coreutils. No R, no DuckDB, nothing to compile.
#
#   ./find-top-artists-songs.sh --artists=data/raw/top-artists.csv \
#       --tables=data/raw/tables --out=data/find-top-artists-songs.csv
#
#   --artists      Single-column CSV with one artist name per line. Names containing commas
#                  or quotes may be quoted the CSV way ("Tyler, The Creator"). A first line
#                  that is just artist, artists, name, names or artist_name is treated as a
#                  header and skipped; blank lines are ignored.
#   --tables       Folder holding the extracted tables artist, artist_credit_name and
#                  recording, either directly in it or in a mbdump/ subfolder.
#   --out          Output file, comma separated, fields quoted only when needed.
#                  If it exists, only lines not already in it are appended.
#   --min-artists  Keep only songs whose credit lists at least this many different artists
#                  from your file (default: 2).
#   --work         Folder for temporary files (default: data/temporary/find-top-artists-songs).
#   --overwrite    Replace the output file instead of appending to it.
#
# Notes: names are matched case-insensitively for ASCII letters only. A name is used only
# when exactly one MusicBrainz artist has it; skipped names are listed in the console.
# Recordings with the same title and credited artists collapse into one line.

set -euo pipefail
export LC_ALL=C
AWK="${AWK:-awk}"
TAB=$'\t'

say() { printf '%s\n' "$*" >&2; }
die() { say "Error: $*"; exit 1; }
usage() {
  die "Usage: $0 --artists=<artists file> --tables=<folder> --out=<output file> [--min-artists=N] [--work=<folder>] [--overwrite]"
}

artists="" out="" tables_dir="" work="data/temporary/find-top-artists-songs" overwrite=0 min_artists=2
for a in "$@"; do
  case "$a" in
    --tables=*) tables_dir="${a#*=}" ;;
    --min-artists=*) min_artists="${a#*=}" ;;
    --artists=*) artists="${a#*=}" ;;
    --out=*) out="${a#*=}" ;;
    --work=*) work="${a#*=}" ;;
    --overwrite) overwrite=1 ;;
    *) say "Unknown option: $a"; usage ;;
  esac
done
[[ -n $artists && -n $out && -n $tables_dir ]] || usage
[[ $min_artists =~ ^[1-9][0-9]*$ ]] || die "--min-artists must be a whole number of at least 1"
[[ -f $artists ]] || die "Artists file not found: $artists"
[[ -d $tables_dir ]] || die "Tables folder not found: $tables_dir"
mkdir -p "$work"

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
'

# ---------- read the artists file ----------
names="$work/wanted_names.txt"
clean_in="$work/artists_input.txt"
tr -d '\r' < "$artists" | sed '1s/^\xEF\xBB\xBF//' > "$clean_in"
$AWK "$LIB"'
{ gsub(/^[ \t]+|[ \t]+$/, "") }
NR == 1 && tolower($0) ~ /^"?(artists?|names?|artist[ _]?names?)"?$/ { next }   # header row
$0 == "" { next }
{
  # CSV quoting: "Tyler, The Creator" -> Tyler, The Creator ; "" inside quotes -> "
  if (length($0) >= 2 && substr($0, 1, 1) == "\"" && substr($0, length($0), 1) == "\"") {
    $0 = substr($0, 2, length($0) - 2); gsub("\"\"", "\"")
  }
  print norm($0)
}' "$clean_in" | sort -u > "$names"
[[ -s $names ]] || die "No artist names found in $artists"
say "Artists to look for: $(wc -l < "$names") names"

# ---------- locate the extracted tables ----------
want=(artist artist_credit_name recording)
find_table() {
  local c
  for c in "$tables_dir/$1" "$tables_dir/mbdump/$1"; do
    if [[ -f $c ]]; then echo "$c"; return 0; fi
  done
  return 1
}
missing=()
for t in "${want[@]}"; do find_table "$t" > /dev/null || missing+=("$t"); done
(( ${#missing[@]} == 0 )) || die "Tables not found in $tables_dir: ${missing[*]}. Run extract_tables.sh first."
# One folder of links, so the rest of the script can use a single path per table
T="$work/linked/mbdump"
mkdir -p "$T"
for t in "${want[@]}"; do ln -sfn "$(realpath "$(find_table "$t")")" "$T/$t"; done

# ---------- find the matching artists ----------
say "Matching artists"
targets="$work/targets.txt"; skipped="$work/skipped_names.txt"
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
say "Finding credits with at least $min_artists of your artists"
credits="$work/credits.txt"
# A credit qualifies once it lists $min_artists distinct artists from your file
$AWK -F'\t' -v tf="$targets" -v min="$min_artists" "$LIB"'
BEGIN { load(tf, t) }
($3 in t) && !(($1 SUBSEP $3) in s) { s[$1, $3] = 1; n[$1]++; if (n[$1] == min) print $1 }' "$T/artist_credit_name" > "$credits"
[[ -s $credits ]] || die "No songs credit at least $min_artists of the artists."

say "Listing every credited artist"
acn_sub="$work/credit_members.txt"
$AWK -F'\t' -v cf="$credits" "$LIB"'
BEGIN { load(cf, c) }
$1 in c { print $1 "\t" $2 "\t" $3 }' "$T/artist_credit_name" > "$acn_sub"
cut -f3 "$acn_sub" | sort -u > "$work/credit_artist_ids.txt"
$AWK -F'\t' -v af="$work/credit_artist_ids.txt" "$LIB"'
BEGIN { load(af, a) }
$1 in a { print $1 "\t" clean($3) }' "$T/artist" > "$work/artist_names.txt"
credited="$work/credited.txt"
sort -t "$TAB" -k1,1n -k2,2n "$acn_sub" |
  $AWK -F'\t' -v nf="$work/artist_names.txt" '
BEGIN { while ((getline l < nf) > 0) { split(l, p, "\t"); nm[p[1]] = p[2] } close(nf) }
{ if ($1 != cur) { if (cur != "") print cur "\t" s; cur = $1; s = nm[$3] } else s = s "; " nm[$3] }
END { if (cur != "") print cur "\t" s }' > "$credited"

say "Finding songs"
songs="$work/songs.txt"
$AWK -F'\t' -v cf="$credits" "$LIB"'
BEGIN { load(cf, c) }
($4 in c) && $9 != "t" { print $1 "\t" $4 "\t" clean($3) }' "$T/recording" |
  sort -t "$TAB" -k1,1n > "$songs"
say "Found $(wc -l < "$songs") recordings"

# ---------- write, skipping lines that are already in the file ----------
mkdir -p "$(dirname "$out")"
header="song title,credited artists"
if [[ $overwrite -eq 1 || ! -s $out ]]; then
  echo "$header" > "$out"; existing=""
else
  existing="$out"
  [[ -z $(tail -c1 "$out") ]] || echo >> "$out"   # make sure the last line ends with a newline
fi
before=$(wc -l < "$out")
$AWK -F'\t' -v cf="$credited" -v ex="$existing" "$LIB"'
BEGIN {
  while ((getline l < cf) > 0) { split(l, p, "\t"); cr[p[1]] = p[2] } close(cf)
  if (ex != "") load(ex, seen)
}
{
  line = q($3) "," q(cr[$2])
  if (!(line in seen)) { seen[line] = 1; print line }
}' "$songs" >> "$out"
after=$(wc -l < "$out")

say "Done: $(wc -l < "$songs") recordings found, $((after - before)) new lines written to $out."
say "You can delete the '$work' folder to reclaim disk space."
