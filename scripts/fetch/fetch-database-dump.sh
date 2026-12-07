#!/usr/bin/env bash
# Download the MusicBrainz database dump.
#
# Run (from the repository root):
#   bash scripts/fetch/fetch-database-dump.sh
#
# The script takes no arguments. Change the constants below, or the shared paths in
# scripts/configuration.sh (DB_DUMP_FILE is where the dump is saved).
#
# The dump is several GB. If the download is interrupted, run the script again and it resumes
# where it left off. If the file is already complete, nothing is downloaded.
# Needs: curl.

set -euo pipefail

source "scripts/configuration.sh"

URL="https://data.metabrainz.org/pub/musicbrainz/data/fullexport/20261205-002220/mbdump.tar.bz2"

say() { printf '%s\n' "$*" >&2; }
die() { say "Error: $*"; exit 1; }

(( $# == 0 )) || die "This script takes no arguments. Edit the constants at the top of the file instead."

command -v curl > /dev/null 2>&1 || die "curl is required but not installed."

mkdir -p "$(dirname "$DB_DUMP_FILE")"

say "Downloading $URL"
say "Saving to $DB_DUMP_FILE"

# --continue-at - resumes a partial download; --fail stops on HTTP errors instead of saving an error page
curl --fail --location --show-error --progress-bar \
  --retry 3 \
  --continue-at - \
  --output "$DB_DUMP_FILE" "$URL" || die "Download failed. Run the script again to resume."

say "Done: $(du -h "$DB_DUMP_FILE" | cut -f1) saved to $DB_DUMP_FILE"
