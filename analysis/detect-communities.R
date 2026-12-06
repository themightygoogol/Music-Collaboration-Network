library(igraph)


GRAPH_SCRIPT <- "analysis/generate-graph.R"


source(GRAPH_SCRIPT)

set.seed(SEED)
communities <- cluster_louvain(graph)  # Louvain modularity maximisation (needs an undirected graph).

cat("Number of clusters:", length(communities), "\n")
cat("Modularity:", modularity(communities), "\n")

cat("\nCluster sizes:\n")
print(sort(sizes(communities), decreasing = TRUE))

cat("\nCluster membership:\n")
for (i in seq_along(communities)) {
  cat("Cluster", i, ":", paste(communities[[i]], collapse = ", "), "\n")
}

# Plot graph coloured by cluster.
node_layout <- layout_with_fr(graph)

plot(
  communities,
  graph,
  layout = node_layout,
  vertex.size = 3,
  vertex.label = NA,
  edge.width = 0.5,
  edge.color = "grey70"
)
