# Run from repository root: Rscript scripts/clean/merge_recordings.R
suppressPackageStartupMessages(library(jsonlite))
args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(flag, default) {i <- match(flag,args); if(is.na(i)) default else {if(i==length(args)) stop("Missing ",flag); args[i+1L]}}
seeds <- read.csv(get_arg("--artists", "config/seed_artists.csv"), stringsAsFactors = FALSE)
base <- get_arg("--input-dir", "data/raw/musicbrainz")
output <- get_arg("--output", "data/raw/musicbrainz/all_recordings.json")
records <- list()
positions <- new.env(parent = emptyenv(), hash = TRUE)
count <- 0L
for (i in seq_len(nrow(seeds))) {
  path <- file.path(base, seeds$artist_mbid[i], "recordings.json")
  if (!file.exists(path)) stop("Missing ", path, ". Run collect_batch.R first.")
  payload <- fromJSON(path, simplifyVector = FALSE)
  if (!is.list(payload$recordings)) stop("Invalid recordings in ", path)
  for (r in payload$recordings) {
    rid <- r$id
    if (is.null(rid) || !nzchar(rid)) next
    count <- count + 1L
    if (exists(rid, envir = positions, inherits = FALSE)) {
      k <- get(rid, envir = positions, inherits = FALSE)
      if (length(r) > length(records[[k]])) records[[k]] <- r
    } else {
      records[[length(records) + 1L]] <- r
      assign(rid, length(records), envir = positions)
    }
  }
  cat(seeds$name[i], ":", length(payload$recordings), "recordings\n")
}
dir.create(dirname(output), recursive = TRUE, showWarnings = FALSE)
payload <- list(collected_at_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz="UTC"),
                artist_mbid_seeds = as.list(seeds$artist_mbid),
                `recording-count` = length(records), recordings = records)
tmp <- paste0(output, ".tmp")
writeLines(toJSON(payload, auto_unbox = TRUE, pretty = FALSE, null = "null"), tmp, useBytes = TRUE)
if (!file.rename(tmp, output)) stop("Cannot write merged file")
cat("Merged", count, "entries to", length(records), "unique MBIDs:", output, "\n")
