# Load the shared collaboration graph

source("analysis/generate-graph.R")

graph <- simplify(graph, remove.multiple = TRUE, remove.loops = TRUE, edge.attr.comb = "ignore")

# Identify the largest connected component

component_info <- components(graph)
largest_component <- which.max(component_info$csize)
largest_ids <- which(component_info$membership == largest_component)
largest_graph <- induced_subgraph(graph, largest_ids)

# Display basic network information

cat("Total artists:", vcount(graph), "\n")
cat("Total edges:", ecount(graph), "\n")
cat("Artists in largest component:", vcount(largest_graph), "\n")
cat("Isolated artists:", sum(degree(graph) == 0), "\n")

# Calculate normalised betweenness centrality across all artists

betweenness_scores <- betweenness(graph, directed = FALSE, weights = NA, normalized = TRUE)

# Rank artists by betweenness centrality

betweenness_results <- data.frame(artist = V(graph)$name, betweenness = as.numeric(betweenness_scores))
betweenness_results <- betweenness_results[order(-betweenness_results$betweenness, betweenness_results$artist), ]

# Display betweenness results

cat("\nMaximum betweenness:", max(betweenness_scores), "\n")
cat("Mean betweenness:", mean(betweenness_scores), "\n")
cat("\nTop 10 artists by betweenness:\n")
print(head(betweenness_results, 10), row.names = FALSE)

# Calculate normalised closeness in the largest connected component

closeness_scores <- closeness(largest_graph, mode = "all", weights = NA, normalized = TRUE)

# Rank artists by closeness centrality

closeness_results <- data.frame(artist = V(largest_graph)$name, closeness = as.numeric(closeness_scores))
closeness_results <- closeness_results[order(-closeness_results$closeness, closeness_results$artist), ]

# Display closeness results

cat("\nCloseness calculated for", vcount(largest_graph), "connected artists.\n")
cat("Maximum closeness:", max(closeness_scores), "\n")
cat("Mean closeness:", mean(closeness_scores), "\n")
cat("\nTop 10 artists by closeness:\n")
print(head(closeness_results, 10), row.names = FALSE)

# Calculate eigenvector centrality and scale its maximum to 1

eigenvector_result <- eigen_centrality(graph, directed = FALSE, weights = NA)
eigenvector_scores <- eigenvector_result$vector
eigenvector_scores <- eigenvector_scores / max(eigenvector_scores)

# Rank artists by eigenvector centrality

eigenvector_results <- data.frame(artist = V(graph)$name, eigenvector = as.numeric(eigenvector_scores))
eigenvector_results <- eigenvector_results[order(-eigenvector_results$eigenvector, eigenvector_results$artist), ]

# Display eigenvector results

cat("\nMaximum eigenvector centrality:", max(eigenvector_scores), "\n")
cat("Mean eigenvector centrality:", mean(eigenvector_scores), "\n")
cat("\nTop 10 artists by eigenvector centrality:\n")
print(head(eigenvector_results, 10), row.names = FALSE)

# Set Katz parameters with alpha below the convergence limit

spectral_radius <- eigenvector_result$value
katz_alpha <- 0.5 / spectral_radius
katz_beta <- 1

# Calculate Katz centrality across all artists

adjacency <- as_adjacency_matrix(graph, sparse = FALSE, attr = NULL)
artist_count <- vcount(graph)
katz_scores <- as.numeric(solve(diag(artist_count) - katz_alpha * adjacency, rep(katz_beta, artist_count)))

# Rank artists by Katz centrality

katz_results <- data.frame(artist = V(graph)$name, katz = katz_scores)
katz_results <- katz_results[order(-katz_results$katz, katz_results$artist), ]

# Display Katz parameters and results

cat("\nKatz alpha:", katz_alpha, "\n")
cat("Katz beta:", katz_beta, "\n")
cat("Maximum Katz centrality:", max(katz_scores), "\n")
cat("Mean Katz centrality:", mean(katz_scores), "\n")
cat("\nTop 10 artists by Katz centrality:\n")
print(head(katz_results, 10), row.names = FALSE)

# Calculate PageRank across all artists

pagerank_damping <- 0.85
pagerank_scores <- page_rank(graph, directed = FALSE, damping = pagerank_damping, weights = NA)$vector

# Rank artists by PageRank

pagerank_results <- data.frame(artist = V(graph)$name, pagerank = as.numeric(pagerank_scores))
pagerank_results <- pagerank_results[order(-pagerank_results$pagerank, pagerank_results$artist), ]

# Display PageRank parameters and results

cat("\nPageRank damping:", pagerank_damping, "\n")
cat("Maximum PageRank:", max(pagerank_scores), "\n")
cat("Mean PageRank:", mean(pagerank_scores), "\n")
cat("\nTop 10 artists by PageRank:\n")
print(head(pagerank_results, 10), row.names = FALSE)

# Combine artist scores, using NA for closeness outside the largest component

artist_scores <- data.frame(artist = V(graph)$name, betweenness = as.numeric(betweenness_scores), closeness = closeness_results$closeness[match(V(graph)$name, closeness_results$artist)], eigenvector = as.numeric(eigenvector_scores), katz = as.numeric(katz_scores), pagerank = as.numeric(pagerank_scores))

# Summarise the maximum and mean for each metric

score_vectors <- list(betweenness = betweenness_scores, closeness = closeness_scores, eigenvector = eigenvector_scores, katz = katz_scores, pagerank = pagerank_scores)

centrality_summary <- data.frame(metric = names(score_vectors), artists_included = lengths(score_vectors), maximum = vapply(score_vectors, max, numeric(1)), mean = vapply(score_vectors, mean, numeric(1)), row.names = NULL)

# Display the centrality summary

cat("\nCentrality summary:\n")
print(centrality_summary, row.names = FALSE)