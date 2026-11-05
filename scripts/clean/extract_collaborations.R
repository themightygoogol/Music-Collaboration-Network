# Run from repository root:
# Rscript scripts/clean/extract_collaborations.R --input data/raw/musicbrainz/all_recordings.json --output-dir data/processed
suppressPackageStartupMessages(library(jsonlite))
args <- commandArgs(trailingOnly = TRUE)
get_arg <- function(flag, default) {i <- match(flag,args); if(is.na(i)) default else {if(i==length(args)) stop("Missing ",flag); args[i+1L]}}
input <- get_arg("--input", "data/raw/musicbrainz/all_recordings.json")
out <- get_arg("--output-dir", "data/processed")
payload <- fromJSON(input, simplifyVector = FALSE)
if (!is.list(payload$recordings)) stop("Expected recordings array in ", input)
dir.create(out, recursive = TRUE, showWarnings = FALSE)
artists <- list(); recordings <- list(); collabs <- list()
seen_recordings <- new.env(parent = emptyenv(), hash = TRUE)
for (r in payload$recordings) {
  rid <- r$id
  if (is.null(rid) || !nzchar(rid) || exists(rid, envir=seen_recordings, inherits=FALSE)) next
  assign(rid, TRUE, envir=seen_recordings)
  date <- if (is.null(r[["first-release-date"]])) "" else r[["first-release-date"]]
  year <- suppressWarnings(as.integer(substr(date, 1L, 4L)))
  if (is.na(year) || year < 1996L || year > 2025L) next
  credited <- list()
  for (item in r[["artist-credit"]]) {
    a <- item$artist
    if (is.null(a) || is.null(a$id) || identical(a$type, "Other")) next
    id <- a$id
    credited[[id]] <- a
    artists[[id]] <- data.frame(artist_mbid=id, name=if(is.null(a$name)) "" else a$name,
      type=if(is.null(a$type)) "" else a$type,
      country=if(is.null(a$country)) "" else a$country, stringsAsFactors=FALSE)
  }
  ids <- sort(names(credited))
  recordings[[length(recordings)+1L]] <- data.frame(
    recording_mbid=rid, title=if(is.null(r$title)) "" else r$title,
    first_release_date=date,
    date_precision=if(nchar(date)==10L) "day" else if(nchar(date)==7L) "month" else if(nchar(date)==4L) "year" else "other",
    disambiguation=if(is.null(r$disambiguation)) "" else r$disambiguation,
    artist_count=length(ids), stringsAsFactors=FALSE)
  if (length(ids) >= 2L) {
    pairs <- utils::combn(ids, 2L)
    for (j in seq_len(ncol(pairs))) {
      collabs[[length(collabs)+1L]] <- data.frame(source=pairs[1L,j], target=pairs[2L,j],
                                                   recording_mbid=rid, year=year, stringsAsFactors=FALSE)
    }
  }
}
combine <- function(rows, names, types = rep("character", length(names))) {
  if (length(rows)) return(do.call(rbind, rows))
  result <- as.data.frame(setNames(lapply(types, function(t) if(t=="integer") integer() else character()),names),
                          stringsAsFactors=FALSE)
  result
}
a <- combine(unname(artists), c("artist_mbid","name","type","country"))
r <- combine(recordings, c("recording_mbid","title","first_release_date","date_precision","disambiguation","artist_count"),
             c(rep("character",5),"integer"))
e <- combine(collabs, c("source","target","recording_mbid","year"), c("character","character","character","integer"))
a <- a[order(a$artist_mbid),,drop=FALSE]
write.csv(a, file.path(out,"artists.csv"), row.names=FALSE, na="")
write.csv(r, file.path(out,"recordings.csv"), row.names=FALSE, na="")
write.csv(e, file.path(out,"collaborations.csv"), row.names=FALSE, na="")
cat("Exported",nrow(a),"artists,",nrow(r),"recordings,",nrow(e),"recording-level edges.\n")
