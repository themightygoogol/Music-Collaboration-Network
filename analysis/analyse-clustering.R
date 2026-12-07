source("analysis/generate-graph.R")


g <- simplify(graph, remove.multiple = TRUE, remove.loops = TRUE) # Remove multiple edges and self-loops

# Calculate global and local clustering coefficients
global_clustering <- transitivity(g, type = "global")
local_clustering <- transitivity(g, type = "local", isolates = "zero") # Clustering coefficient of 0 to artists with fewer than two collaborators

# Calculate summary statistics
mean_clustering <- mean(local_clustering)
max_clustering <- max(local_clustering)

cat("Global clustering coefficient:", round(global_clustering, 6), "\n")
cat("Mean local clustering coefficient:", round(mean_clustering, 6), "\n")
cat("Maximum local clustering coefficient:", round(max_clustering, 6), "\n")

# Identify artists with the highest local clustering coefficients
results <- data.frame(
  artist = V(g)$name,
  degree = degree(g),
  clustering = local_clustering
)

results <- results[order(-results$clustering), ]

cat("\nTop 10 artists by local clustering:\n")
cat("Mean local clustering (degree >= 2):",mean(local_clustering[degree(g) >= 2]), "\n")
print(head(results, 10), row.names = FALSE)

# Verification
stopifnot(
  global_clustering >= 0,
  global_clustering <= 1,
  all(local_clustering >= 0),
  all(local_clustering <= 1),
  length(local_clustering) == vcount(g)
)