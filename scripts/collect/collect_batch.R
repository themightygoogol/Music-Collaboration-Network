# Run from repository root:
# Rscript scripts/collect/collect_batch.R --email you@example.com
args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(flag, default = NULL) {
  i <- match(flag, args)
  if (is.na(i)) return(default)
  if (i == length(args)) stop("Missing value for ", flag)
  args[i+1L]
}
email <- get_arg("--email")
artists_path <- get_arg("--artists", "config/seed_artists.csv")
out <- get_arg("--output-dir", "data/raw/musicbrainz")
if (is.null(email)) stop("Pass --email you@example.com")
seeds <- read.csv(artists_path, stringsAsFactors = FALSE)
stopifnot(all(c("artist_mbid", "name") %in% names(seeds)), nrow(seeds) > 0, !anyNA(seeds$artist_mbid))
for (i in seq_len(nrow(seeds))) {
  cat(sprintf("\n[%d/%d] %s (%s)\n", i, nrow(seeds), seeds$name[i], seeds$artist_mbid[i]))
  status <- system2("Rscript", c("scripts/collect/collect_recordings.R", "--artist-id", seeds$artist_mbid[i],
                                   "--email", shQuote(email), "--output-dir", shQuote(out)))
  if (status != 0L) stop("Collection failed for ", seeds$name[i])
}
cat("All selected artists collected.\n")
