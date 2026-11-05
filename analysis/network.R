# Run from repository root: Rscript analysis/network.R
suppressPackageStartupMessages(library(igraph))
artists <- read.csv("data/processed/artists.csv", stringsAsFactors=FALSE)
collabs <- read.csv("data/processed/collaborations.csv", stringsAsFactors=FALSE)
if (!nrow(artists)) stop("artists.csv has no records")

# Normalize pair direction and deduplicate one pair per recording MBID.
source <- pmin(collabs$source, collabs$target)
target <- pmax(collabs$source, collabs$target)
events <- data.frame(source=source, target=target,
                     recording_mbid=collabs$recording_mbid, year=collabs$year,
                     stringsAsFactors=FALSE)
events <- unique(events[!is.na(events$year) & events$source != events$target,,drop=FALSE])
vertices <- data.frame(name=artists$artist_mbid, artist_name=artists$name,
                       stringsAsFactors=FALSE)

make_graphs <- function(cutoff=2025L, start_year=1996L) {
  e <- events[events$year >= start_year & events$year <= cutoff,,drop=FALSE]
  multigraph <- graph_from_data_frame(e[,c("source","target"),drop=FALSE],
                                      directed=FALSE, vertices=vertices)
  if (!nrow(e)) {
    weighted <- graph_from_data_frame(data.frame(source=character(),target=character(),weight=integer()),
                                      directed=FALSE,vertices=vertices)
  } else {
    pairs <- aggregate(recording_mbid ~ source + target, e,
                       FUN=function(x) length(unique(x)))
    names(pairs)[3L] <- "weight"
    weighted <- graph_from_data_frame(pairs, directed=FALSE, vertices=vertices)
  }
  list(multi=multigraph, weighted=weighted)
}

graphs <- make_graphs()
g <- graphs$weighted
cat("All artists:",vcount(g),"\n")
cat("Unique collaborating pairs:",ecount(g),"\n")
cat("Recording-level collaboration edges:",ecount(graphs$multi),"\n")
cat("Average degree:",mean(degree(g)),"\n")
cat("Density:",edge_density(g),"\n")

metrics <- data.frame(
  artist_mbid=V(g)$name,
  name=V(g)$artist_name,
  degree=degree(g),
  weighted_degree=strength(g, weights=E(g)$weight),
  betweenness=betweenness(g, directed=FALSE, weights=NA),
  stringsAsFactors=FALSE
)
# Eigenvector centrality on disconnected graphs is a global component-sensitive score.
metrics$eigenvector <- if(ecount(g)) eigen_centrality(g, directed=FALSE,
                                                       weights=E(g)$weight)$vector else rep(0,vcount(g))
if (ecount(g)) {
  memberships <- membership(cluster_louvain(g, weights=E(g)$weight))
  metrics$community <- unname(memberships[match(metrics$artist_mbid,names(memberships))])
} else metrics$community <- NA_integer_

dir.create("results/tables", recursive=TRUE, showWarnings=FALSE)
write.csv(metrics[order(-metrics$degree),], "results/tables/artist_metrics.csv",row.names=FALSE)

snapshots <- data.frame()
for (year in c(2000L,2005L,2010L,2015L,2020L,2025L)) {
  h <- make_graphs(cutoff=year)$weighted
  active <- V(h)[degree(h)>0]
  h <- induced_subgraph(h, active)
  snapshots <- rbind(snapshots, data.frame(year=year, active_artists=vcount(h),
          unique_pairs=ecount(h), mean_degree=if(vcount(h)) mean(degree(h)) else NA_real_,
          density=if(vcount(h)>1L) edge_density(h) else NA_real_))
}
write.csv(snapshots,"results/tables/historical_snapshots.csv",row.names=FALSE)
print(snapshots)
