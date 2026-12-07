# Load the shared collaboration graph

source("analysis/generate-graph.R")

# Create a separate graph with one edge per artist pair

similarity_graph <- simplify(graph, remove.multiple = TRUE, remove.loops = TRUE, edge.attr.comb = "ignore")

# Identify artists with at least one collaborator

collaborator_counts <- degree(similarity_graph)
active_ids <- which(collaborator_counts > 0)
isolated_artists <- V(similarity_graph)$name[collaborator_counts == 0]

cat("Total artists:", vcount(similarity_graph), "\n")
cat("Unique collaboration pairs:", ecount(similarity_graph), "\n")
cat("Artists included in comparisons:", length(active_ids), "\n")
cat("Isolated artists excluded:", length(isolated_artists), "\n")

if (length(active_ids) < 2) {
  stop("At least two artists with collaborators are needed for comparison.")
}

# Build binary collaborator profiles for the included artists

adjacency <- as_adjacency_matrix(similarity_graph, sparse = FALSE, attr = NULL)
profiles <- adjacency[active_ids, , drop = FALSE]
artist_names <- V(similarity_graph)$name[active_ids]
unique_collaborators <- rowSums(profiles)

# Count shared collaborators for every artist pair

shared_collaborators <- tcrossprod(profiles)

# Calculate cosine similarity

cosine_denominator <- sqrt(outer(unique_collaborators, unique_collaborators, "*"))
cosine_similarity <- shared_collaborators / cosine_denominator

# Calculate Jaccard similarity

combined_collaborators <- outer(unique_collaborators, unique_collaborators, "+") - shared_collaborators
jaccard_similarity <- shared_collaborators / combined_collaborators

# Keep each unordered artist pair once and exclude self-comparisons

pair_indices <- which(upper.tri(shared_collaborators), arr.ind = TRUE)
first_ids <- pair_indices[, 1]
second_ids <- pair_indices[, 2]

similarity_results <- data.frame(
  artist_1 = artist_names[first_ids],
  artist_2 = artist_names[second_ids],
  collaborators_1 = unique_collaborators[first_ids],
  collaborators_2 = unique_collaborators[second_ids],
  shared_collaborators = shared_collaborators[pair_indices],
  recorded_collaboration = adjacency[cbind(active_ids[first_ids], active_ids[second_ids])] > 0,
  cosine = cosine_similarity[pair_indices],
  jaccard = jaccard_similarity[pair_indices],
  row.names = NULL
)

# Rank pairs by similarity, using shared collaborator counts to break ties

cosine_results <- similarity_results[order(-similarity_results$cosine, -similarity_results$shared_collaborators, similarity_results$artist_1, similarity_results$artist_2), ]
jaccard_results <- similarity_results[order(-similarity_results$jaccard, -similarity_results$shared_collaborators, similarity_results$artist_1, similarity_results$artist_2), ]

# Summarise similarity across all included artist pairs

similarity_summary <- data.frame(
  metric = c("Cosine", "Jaccard"),
  pairs_included = nrow(similarity_results),
  maximum = c(max(similarity_results$cosine), max(similarity_results$jaccard)),
  mean = c(mean(similarity_results$cosine), mean(similarity_results$jaccard))
)

cat("\nSimilarity summary:\n")
print(similarity_summary, row.names = FALSE)

recorded_pairs <- similarity_results[similarity_results$recorded_collaboration, ]
unrecorded_pairs <- similarity_results[!similarity_results$recorded_collaboration, ]

collaboration_summary <- data.frame(
  pair_type = c("Recorded collaboration", "No recorded collaboration"),
  pairs_included = c(nrow(recorded_pairs), nrow(unrecorded_pairs)),
  mean_cosine = c(mean(recorded_pairs$cosine), mean(unrecorded_pairs$cosine)),
  mean_jaccard = c(mean(recorded_pairs$jaccard), mean(unrecorded_pairs$jaccard))
)

cat("\nSimilarity by recorded collaboration status:\n")
print(collaboration_summary, row.names = FALSE)

# Display the top 10 pairs for each similarity measure

cat("\nTop 10 artist pairs by cosine similarity:\n")
print(head(cosine_results, 10), row.names = FALSE)

cat("\nTop 10 artist pairs by Jaccard similarity:\n")
print(head(jaccard_results, 10), row.names = FALSE)

# Identify pairs with shared collaborators but no recorded direct collaboration

potential_pairs <- jaccard_results[!jaccard_results$recorded_collaboration & jaccard_results$shared_collaborators > 0, ]

cat("\nTop 10 pairs without recorded collaboration by Jaccard similarity:\n")
print(head(potential_pairs, 10), row.names = FALSE)