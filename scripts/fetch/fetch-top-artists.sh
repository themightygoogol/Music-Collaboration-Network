#!/usr/bin/env bash
# Scrape Spotify top artists from the URL below.
#
# Run (from the repository root):
#   bash scripts/fetch/fetch-top-artists.sh
#
# The script takes no arguments. Change the constants below, or the shared paths in
# scripts/configuration.sh (TOP_ARTISTS_FILE is where the CSV is saved).
#
# Needs: curl, awk, sed, tr, sort (all standard on Linux).

set -euo pipefail
export LC_ALL=C

source "scripts/configuration.sh"

URL="https://kworb.net/spotify/artists.html"
TEMP_DIR="$TEMP_DATA_DIR/kworb"  # Raw HTML downloads and dated snapshot CSVs are saved here.
TOP_N=100                              # How many artists to keep
USER_AGENT="COSC421-MusicCollaborationNetwork/1.0 (academic research)"
TIMEOUT_SECONDS=45                     # Stop waiting if the request exceeds this

say() { printf '%s\n' "$*" >&2; }
die() { say "Error: $*"; exit 1; }

(( $# == 0 )) || die "This script takes no arguments. Edit the constants at the top of the file instead."

command -v curl > /dev/null 2>&1 || die "curl is required but not installed."

retrieved_at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
stamp="$(date -u +%Y%m%d_%H%M%S)"
html_path="$TEMP_DIR/artists_$stamp.html"
snapshot_path="$TEMP_DIR/kworb_top${TOP_N}_$stamp.csv"

mkdir -p "$TEMP_DIR" "$(dirname "$TOP_ARTISTS_FILE")"

# ---------- download (retries transient failures, up to three attempts total) ----------
curl --fail --silent --show-error --location \
  --max-time "$TIMEOUT_SECONDS" --retry 2 \
  --user-agent "$USER_AGENT" \
  --output "$html_path" "$URL" || die "Could not download $URL"

# ---------- parse the artist ranking table ----------
# The table is found by its headers (Artist, Streams) instead of an HTML id.
# Each </tr> is turned into a line break so every table row ends up on its own line.
rows_file="$(mktemp)"
trap 'rm -f "$rows_file"' EXIT

tr -d '\r' < "$html_path" | tr '\n' ' ' | sed 's#</[Tt][Rr]>#\n#g' | awk '
function decode(s) {
  gsub(/&lt;/, "<", s); gsub(/&gt;/, ">", s); gsub(/&quot;/, "\"", s)
  gsub(/&#39;|&#x27;|&apos;/, "\047", s); gsub(/&nbsp;/, " ", s)
  gsub(/&amp;/, "\\&", s)   # last, so "&amp;lt;" is not decoded twice
  return s
}
function textof(s) {
  gsub(/<[^>]*>/, "", s)
  s = decode(s)
  gsub(/[ \t\r\n]+/, " ", s)
  gsub(/^ | $/, "", s)
  return s
}
{
  line = $0

  # Header row: find which columns hold the artist and the streams
  if (line ~ /<[Tt][Hh][ >]/) {
    n = split(line, hp, /<[Tt][Hh]( [^>]*)?>/)
    ai = 0; si = 0
    for (i = 2; i <= n; i++) {
      h = tolower(textof(hp[i]))
      if (h == "artist" && !ai) ai = i - 1
      if (h == "streams" && !si) si = i - 1
    }
    if (ai && si) { matches++; in_table = 1; ncols = n - 1; artist_i = ai; streams_i = si }
    else in_table = 0
    next
  }

  if (!in_table) next
  if (line ~ /<\/[Tt][Aa][Bb][Ll][Ee]/) { in_table = 0; next }
  if (line !~ /<[Tt][Dd][ >]/) next

  nc = split(line, tp, /<[Tt][Dd]( [^>]*)?>/) - 1
  if (nc != ncols) next

  cell = tp[artist_i + 1]
  if (!match(cell, /href="[^"]*"/)) next          # rows without an artist link are skipped
  href = decode(substr(cell, RSTART + 6, RLENGTH - 7))
  if (href ~ /^https?:/) u = href
  else if (href ~ /^\//) u = "https://kworb.net" href
  else u = "https://kworb.net/spotify/" href

  name = textof(cell)
  streams = textof(tp[streams_i + 1])
  gsub(/,/, "", streams)

  if (name == "" || streams !~ /^[0-9]+(\.[0-9]+)?$/ || (u in seen)) bad++
  seen[u] = 1
  printf "%s\t%s\t%s\n", name, streams, u
}
END {
  if (matches != 1) {
    printf "Expected exactly one artist ranking table; found %d. Kworb may have changed its HTML structure.\n", matches > "/dev/stderr"
    exit 1
  }
  if (bad) {
    print "Invalid artist names, stream totals, or duplicated URLs. No CSV written." > "/dev/stderr"
    exit 1
  }
}' > "$rows_file" || die "Could not parse the Kworb page. No CSV written."

found="$(wc -l < "$rows_file")"
if (( found < TOP_N )); then
  die "Only $found artist rows found; expected at least $TOP_N. No CSV written."
fi

# ---------- rank by total cumulative streams and write the CSV ----------
# Only artist names that contain a comma are quoted (e.g. "Tyler, The Creator").
{
  echo "artist,streams_millions"
  sort -s -t $'\t' -k2,2nr "$rows_file" | awk -F'\t' -v n="$TOP_N" '
    NR > n { next }
    {
      name = $1
      if (index(name, ",")) { gsub("\"", "\"\"", name); name = "\"" name "\"" }
      print name "," $2
    }'
} > "$TOP_ARTISTS_FILE"

# Keep a dated snapshot next to the raw download
cp "$TOP_ARTISTS_FILE" "$snapshot_path"

echo "Saved $(( $(wc -l < "$TOP_ARTISTS_FILE") - 1 )) artists to $TOP_ARTISTS_FILE"
echo "Raw page: $html_path"
echo "Historical snapshot: $snapshot_path"
echo "Collected UTC: $retrieved_at"
head -n 11 "$TOP_ARTISTS_FILE"
