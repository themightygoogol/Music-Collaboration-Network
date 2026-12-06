library(igraph)


GRAPH_SCRIPT <- "analysis/generate-graph.R"


source(GRAPH_SCRIPT)

set.seed(SEED)
louvain_communities <- cluster_louvain(graph)  # Louvain modularity maximisation (needs an undirected graph).

cat("\nLouvain Modularity Maximisation:\n")
cat("Number of clusters:", length(louvain_communities), "\n")
cat("Modularity:", modularity(louvain_communities), "\n")

cat("\nCluster sizes:\n")
print(sort(sizes(louvain_communities), decreasing = TRUE))

cat("\nCluster membership:\n")
for (i in seq_along(louvain_communities)) {
  cat("Cluster", i, ":", paste(louvain_communities[[i]], collapse = ", "), "\n")
}

layout <- layout_with_fr(graph)

plot(
  louvain_communities,
  graph,
  layout = layout,
  vertex.size = 3,
  vertex.label = NA,
  edge.width = 0.5,
  edge.color = "grey70"
)

walktrap_communities <- cluster_walktrap(graph)

cat("\nWalktrap Clustering:\n")
cat("Number of clusters:", length(walktrap_communities), "\n")
cat("Modularity:", modularity(walktrap_communities), "\n")

cat("\nCluster sizes:\n")
print(sort(sizes(walktrap_communities), decreasing = TRUE))

# Members of each cluster
cat("\nCluster membership:\n")
for (i in seq_along(walktrap_communities)) {
  cat("Cluster", i, ":", paste(walktrap_communities[[i]], collapse = ", "), "\n")
}

set.seed(SEED)
plot(
  walktrap_communities,
  graph,
  layout = layout,
  vertex.size = 3,
  vertex.label = NA,
  edge.width = 0.5,
  edge.color = "grey70"
)
