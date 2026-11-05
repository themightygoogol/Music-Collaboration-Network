# MusicBrainz recording collector. Run from the repository root.
# Rscript scripts/collect/collect_recordings.R --artist-id MBID --email you@example.com
suppressPackageStartupMessages({library(httr2); library(jsonlite)})

args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(flag, default = NULL) {
  i <- match(flag, args)
  if (is.na(i)) return(default)
  if (i == length(args)) stop("Missing value for ", flag)
  args[i + 1L]
}
artist_id <- get_arg("--artist-id")
email <- get_arg("--email")
output_dir <- get_arg("--output-dir", "data/raw/musicbrainz")
if (is.null(artist_id) || is.null(email) || !nzchar(artist_id) || !grepl("@", email, fixed=TRUE)) {
  stop("Usage: Rscript scripts/collect/collect_recordings.R --artist-id MBID --email you@example.com")
}

# Preserve arrays as lists, even when they contain only one element.
read_json <- function(path) jsonlite::fromJSON(path, simplifyVector = FALSE)
write_json <- function(path, obj) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".tmp")
  writeLines(jsonlite::toJSON(obj, auto_unbox = TRUE, pretty = TRUE, null = "null"), tmp, useBytes = TRUE)
  if (!file.rename(tmp, path)) stop("Unable to write ", path)
}
valid_page <- function(x, offset) {
  is.list(x) && !is.null(x[["recording-offset"]]) &&
    identical(as.integer(x[["recording-offset"]]), as.integer(offset)) &&
    !is.null(x[["recording-count"]]) && is.list(x$recordings) &&
    length(x$recordings) <= 100L
}
root <- file.path(output_dir, artist_id)
pages_dir <- file.path(root, "pages")
dir.create(pages_dir, recursive = TRUE, showWarnings = FALSE)

# Avoid rapid requests within a run. Also don't run multiple collectors concurrently.
last_request <- as.numeric(Sys.time()) - 2
fetch_page <- function(offset) {
  path <- file.path(pages_dir, sprintf("offset_%07d.json", offset))
  if (file.exists(path)) {
    x <- tryCatch(read_json(path), error = function(e) NULL)
    if (!is.null(x) && valid_page(x, offset)) {
      cat("Using saved page at offset", offset, "\n")
      return(x)
    }
  }
  for (attempt in 1:6) {
    elapsed <- as.numeric(Sys.time()) - last_request
    if (elapsed < 1.2) Sys.sleep(1.2 - elapsed)
    last_request <<- as.numeric(Sys.time())
    response <- tryCatch(
      request("https://musicbrainz.org/ws/2/recording") |>
        req_url_query(artist = artist_id, inc = "artist-credits", limit = 100, offset = offset, fmt = "json") |>
        req_user_agent(paste0("COSC421MusicNetwork/0.1 (contact: ", email, ")")) |>
        req_timeout(45) |>
        req_error(is_error = function(resp) FALSE) |>
        req_perform(),
      error = function(e) e
    )
    if (!inherits(response, "error")) {
      status <- resp_status(response)
      if (status == 200L) {
        x <- jsonlite::fromJSON(resp_body_string(response), simplifyVector = FALSE)
        if (!valid_page(x, offset)) stop("Unexpected API response at offset ", offset)
        write_json(path, x)
        cat("Downloaded offset", offset, ":", length(x$recordings), "recordings\n")
        return(x)
      }
      if (!(status %in% c(429L, 500L, 502L, 503L, 504L))) stop("HTTP ", status, " at offset ", offset)
      message("HTTP ", status, "; retrying")
    } else message("Request failed: ", conditionMessage(response))
    if (attempt == 6L) break
    Sys.sleep(min(60, 2^(attempt - 1L)))
  }
  stop("Failed to download page at offset ", offset)
}

first <- fetch_page(0L)
expected <- as.integer(first[["recording-count"]])
all_records <- first$recordings
if (expected > 100L) {
  for (offset in seq.int(100L, expected - 1L, by = 100L)) {
    page <- fetch_page(offset)
    if (as.integer(page[["recording-count"]]) != expected) {
      stop("MusicBrainz count changed during collection. Review/reset cached pages and retry.")
    }
    all_records <- c(all_records, page$recordings)
  }
}
if (length(all_records) < expected) stop("Incomplete download: ", length(all_records), " of ", expected)
ids <- vapply(all_records, function(r) if (is.null(r$id)) "" else r$id, character(1))
unique_records <- all_records[!duplicated(ids) & nzchar(ids)]
write_json(file.path(root, "recordings.json"), list(
  artist_mbid = artist_id,
  collected_at_utc = format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"),
  `recording-count` = expected,
  recordings = unique_records
))
cat("Saved", length(unique_records), "unique recording MBIDs to", file.path(root, "recordings.json"), "\n")
