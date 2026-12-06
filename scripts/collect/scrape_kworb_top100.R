# Scrape Spotify top 100 artists from https://kworb.net/spotify/artists.html
# Run from the repository root: Rscript scripts/collect/scrape_kworb_top100.R
# Packages to install: install.packages(c("httr2", "rvest", "xml2"))

suppressPackageStartupMessages({
  library(httr2)
  library(rvest)
  library(xml2)
})

url <- "https://kworb.net/spotify/artists.html"
output_path <- "data/processed/kworb_top100.csv"  # The CSV file that downstream scripts will read
snapshot_dir <- "data/processed/kworb_snapshots" # Where dated copies of the ranking will be saved
raw_dir <- "data/raw/kworb"

retrieved_at <- format(Sys.time(), "%Y-%m-%dT%H:%M:%SZ", tz = "UTC") # String representation

response <- request(url) |>
  req_user_agent("COSC421-MusicCollaborationNetwork/1.0 (academic research)") |>
  req_timeout(45) |> # Stop waiting if the request exceeds 45 seconds
  req_retry(max_tries = 3) |> # Retry transient failures, up to three attempts total
  req_perform() # Actually send the HTTP request and return the response

# Converting response
html <- resp_body_string(response)
page <- read_html(html)

# Identify the desired table by its headers instead of assuming an HTML id.
tables <- html_elements(page, "table")
if (length(tables) == 0) stop("No HTML tables found on Kworb page.")

get_headers <- function(tbl) {
  hdr <- html_elements(tbl, "thead tr th")
  if (length(hdr) == 0) hdr <- html_elements(tbl, "tr:first-child th")
  tolower(trimws(html_text2(hdr)))
}

wanted <- c("artist", "streams", "daily", "as lead", "solo", "as feature")
matching <- which(vapply(tables, function(tbl) {
  all(wanted %in% get_headers(tbl))
}, logical(1)))

if (length(matching) != 1) {
  stop("Expected exactly one artist ranking table; found ", length(matching),
       ". Kworb may have changed its HTML structure.")gi
}

tbl <- tables[[matching]]
headers <- get_headers(tbl)
rows <- html_elements(tbl, "tbody tr")
if (length(rows) == 0) rows <- html_elements(tbl, "tr")

parse_number <- function(s) {
  s <- gsub(",", "", trimws(s), fixed = TRUE)
  s[s == ""] <- NA_character_
  suppressWarnings(as.numeric(s))
}

records <- lapply(rows, function(tr) {
  tds <- html_elements(tr, "td")
  if (length(tds) != length(headers)) return(NULL)
  cells <- trimws(html_text2(tds))
  names(cells) <- headers
  link <- html_element(tds[[match("artist", headers)]], "a[href]")
  if (inherits(link, "xml_missing")) return(NULL)
  href <- html_attr(link, "href")
  artist_url <- if (is.na(href) || !nzchar(href)) NA_character_ else xml2::url_absolute(href, url)
  c(artist_name = cells[["artist"]],
    streams_millions = cells[["streams"]],
    daily_millions = cells[["daily"]],
    as_lead_millions = cells[["as lead"]],
    solo_millions = cells[["solo"]],
    as_feature_millions = cells[["as feature"]],
    kworb_artist_url = artist_url)
})
records <- Filter(Negate(is.null), records)
if (length(records) < 100) {
  stop("Only ", length(records), " artist rows found; expected at least 100. No CSV written.")
}

artists <- as.data.frame(do.call(rbind, records), stringsAsFactors = FALSE)
for (field in c("streams_millions", "daily_millions", "as_lead_millions",
                "solo_millions", "as_feature_millions")) {
  artists[[field]] <- parse_number(artists[[field]])
}

if (anyNA(artists$streams_millions) ||
    any(!nzchar(artists$artist_name)) ||
    anyDuplicated(artists$kworb_artist_url)) {
  stop("Invalid artist names, stream totals, or duplicated URLs. No CSV written.")
}

# The intended ranking is by total cumulative streams, not daily streams.
artists <- artists[order(-artists$streams_millions), , drop = FALSE]
artists <- head(artists, 100)
artists$rank <- seq_len(nrow(artists))
artists$scraped_at_utc <- retrieved_at
artists$source_url <- url

artists <- artists[, c("rank", "artist_name", "streams_millions",
                       "daily_millions", "as_lead_millions", "solo_millions",
                       "as_feature_millions", "kworb_artist_url",
                       "scraped_at_utc", "source_url")]

# Save both latest file (for downstream scripts) and immutable dated snapshot.
dir.create(dirname(output_path), recursive = TRUE, showWarnings = FALSE)
dir.create(snapshot_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(raw_dir, recursive = TRUE, showWarnings = FALSE)
writeLines(html, file.path(raw_dir, paste0("artists_", format(Sys.time(), "%Y%m%d_%H%M%S", tz = "UTC"), ".html")), useBytes = TRUE)
write.csv(artists, output_path, row.names = FALSE, na = "")
snapshot_path <- file.path(snapshot_dir, paste0("kworb_top100_", format(Sys.time(), "%Y%m%d_%H%M%S", tz = "UTC"), ".csv"))
write.csv(artists, snapshot_path, row.names = FALSE, na = "")

cat("Saved", nrow(artists), "artists to", output_path, "\n")
cat("Historical snapshot:", snapshot_path, "\n")
cat("Collected UTC:", retrieved_at, "\n")
print(head(artists[, c("rank", "artist_name", "streams_millions")], 10), row.names = FALSE)
