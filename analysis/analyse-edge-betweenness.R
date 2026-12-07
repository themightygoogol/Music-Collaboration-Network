source("analysis/generate-graph.R")


g <- simplify(graph, remove.multiple = TRUE, remove.loops = TRUE)

# Calculate every edge betweenness
scores <- edge_betweenness(g, directed = FALSE, weights = NA)

# Associate each score with the corresponding artist pair
results <- data.frame(
  artist_1 = ends(g, E(g))[, 1],
  artist_2 = ends(g, E(g))[, 2],
  betweenness = scores
)

# Rank collaborations by edge betweenness
results <- results[order(-results$betweenness), ]

cat("Maximum edge betweenness:", max(scores), "\n")
cat("Mean edge betweenness:", mean(scores), "\n")

cat("\nTop 10 collaborations by edge betweenness:\n")
print(head(results, 10), row.names = FALSE)

# Plot the top 10 collaborations by edge betweenness
top_10 <- head(results, 10)

labels <- paste(top_10$artist_1, top_10$artist_2, sep = " - ")

pdf("edge_betweenness_bar_plot.pdf", width = 11, height = 6)

par(mar = c(5, 16, 4, 2))

barplot(
  rev(top_10$betweenness),
  names.arg = rev(labels),
  horiz = TRUE,
  las = 1,
  col = "steelblue",
  border = NA,
  main = "Top 10 Collaborations by Edge Betweenness",
  xlab = "Edge Betweenness",
  cex.names = 0.8
)

invisible(dev.off())

# Highlight the top 10 highest-betweenness edges in the network
top_edges <- order(scores, decreasing = TRUE)[seq_len(nrow(top_10))]

highlight_colors <- c(
  "#E41A1C", # Red
  "#377EB8", # Blue
  "#4DAF4A", # Green
  "#984EA3", # Purple
  "#FF7F00", # Orange
  "#A65628", # Brown
  "#F781BF", # Pink
  "#008B8B", # Teal
  "#808000", # Olive
  "#555555"  # Dark grey
)

# Remove isolated artists from the visualization only
g_plot <- induced_subgraph(g, V(g)[degree(g) > 0])

# Match highlighted collaborations to edges in the plotted graph
edge_key <- function(pairs) {
  apply(pairs, 1, function(pair) paste(sort(pair), collapse = "|"))
}

top_pairs <- ends(g, E(g)[top_edges])
plot_pairs <- ends(g_plot, E(g_plot))

plot_top_edges <- match(edge_key(top_pairs), edge_key(plot_pairs))
stopifnot(!anyNA(plot_top_edges))

edge_colors <- rep("grey90", ecount(g_plot))
edge_colors[plot_top_edges] <- highlight_colors

edge_widths <- rep(0.4, ecount(g_plot))
edge_widths[plot_top_edges] <- 3

# Highlight artists involved in the top 10 edges
highlighted_artists <- unique(as.vector(top_pairs))

vertex_colors <- ifelse(
  V(g_plot)$name %in% highlighted_artists,
  "steelblue",
  "grey75"
)

# Generate a consistent network layout
set.seed(1234)
node_layout <- layout_with_fr(g_plot)

# Create labels for the top 10 collaborations
legend_labels <- paste(top_10$artist_1, top_10$artist_2, sep = " - ")

# Plot highlighted collaborations with a separate legend
pdf("edge_betweenness_network.pdf", width = 17, height = 9)
layout(matrix(c(1, 2), nrow = 1), widths = c(3, 2.5))

par(mar = c(2, 1, 4, 1))

plot(
  g_plot,
  layout = node_layout,
  vertex.size = 5,
  vertex.color = vertex_colors,
  vertex.frame.color = NA,
  vertex.label = NA,
  edge.width = edge_widths,
  edge.color = edge_colors,
  main = "Highest-Betweenness Collaborations"
)

# Draw the colour-coded legend with separate rank, artist pair and score columns
par(mar = c(2, 0, 4, 1))
plot.new()
plot.window(xlim = c(0, 1), ylim = c(0, 11.5))

text(0.06, 10.85, "Rank", adj = 0, font = 2, cex = 0.9)
text(0.25, 10.85, "Collaboration", adj = 0, font = 2, cex = 0.9)
text(0.96, 10.85, "Score", adj = 1, font = 2, cex = 0.9)
segments(0.06, 10.48, 0.96, 10.48, col = "grey75", lwd = 0.8)

for (i in seq_len(nrow(top_10))) {
  y <- 10.0 - (i - 1) * 0.92
  text(0.08, y, paste0(i, "."), adj = 0, cex = 0.8)
  segments(0.17, y, 0.23, y, col = highlight_colors[i], lwd = 3)
  text(0.25, y, legend_labels[i], adj = 0, cex = 0.78)
  text(0.96, y, sprintf("%.2f", top_10$betweenness[i]), adj = 1, cex = 0.8)
}

invisible(dev.off())

# Check whether the highest-betweenness edge is a bridge
top_edge <- which.max(scores)
cat("\nHighest-betweenness edge is a bridge:",
    top_edge %in% as.integer(bridges(g)), "\n")

# Remove the highest-betweenness edge and inspect the components
g_removed <- delete_edges(g, top_edge)

cat("Components before:", components(g)$no, "\n")
cat("Components after:", components(g_removed)$no, "\n")
cat("Largest components after removal:",
    head(sort(components(g_removed)$csize, decreasing = TRUE), 5), "\n")

# Verification
stopifnot(length(scores) == ecount(g))
stopifnot(all(scores >= 0))
