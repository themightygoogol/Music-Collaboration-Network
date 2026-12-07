source("analysis/generate-graph.R")


g <- simplify(graph, remove.multiple = TRUE, remove.loops = TRUE)

# Calculate degree assortativity
assortativity <- assortativity_degree(g, directed = FALSE)

cat("Degree assortativity:", round(assortativity, 6), "\n")

# abs because very low negative values is significant
if (abs(assortativity) < 0.05) {
  cat("Interpretation: The network shows little to no degree assortativity.\n")
} else if (assortativity > 0) {
  cat("Interpretation: The network is assortative by degree.\n")
} else {
  cat("Interpretation: The network is disassortative by degree.\n")
}

# Extract the degree at both ends of every collaboration edge
edge_ends <- ends(g, E(g), names = FALSE)
degrees <- degree(g)

degree_pairs <- data.frame(
  degree_1 = degrees[edge_ends[, 1]],
  degree_2 = degrees[edge_ends[, 2]]
)

# Because the graph is undirected, duplicate each pair in reverse order
# so the heatmap is symmetric and does not depend on arbitrary edge ordering
degree_pairs_symmetric <- rbind(
  degree_pairs,
  data.frame(
    degree_1 = degree_pairs$degree_2,
    degree_2 = degree_pairs$degree_1
  )
)

# Count how many collaborations occur for each degree pairing
pair_counts <- as.data.frame(table(
  degree_pairs_symmetric$degree_1,
  degree_pairs_symmetric$degree_2
))

names(pair_counts) <- c("degree_1", "degree_2", "count")

pair_counts$degree_1 <- as.numeric(as.character(pair_counts$degree_1))
pair_counts$degree_2 <- as.numeric(as.character(pair_counts$degree_2))
pair_counts$count <- as.numeric(pair_counts$count)

# Create a full degree-by-degree matrix
all_degrees <- seq(0, max(degrees)) # Axes include every degree, including those with zero observations.

mixing_matrix <- matrix(
  0,
  nrow = length(all_degrees),
  ncol = length(all_degrees),
  dimnames = list(all_degrees, all_degrees)
)

for (i in seq_len(nrow(pair_counts))) {
  row_index <- match(pair_counts$degree_1[i], all_degrees)
  col_index <- match(pair_counts$degree_2[i], all_degrees)
  mixing_matrix[row_index, col_index] <- pair_counts$count[i]
}

# Colour palette for the heatmap
heatmap_colors <- colorRampPalette(
  c("white", "#cfe8f3", "#73b3d8", "#2b8cbe", "#084081")
)(100)

# Create a separate legend scale
max_count <- max(mixing_matrix)

# Plot degree mixing heatmap
pdf("degree_assortativity_heatmap.pdf", width = 12, height = 8)

layout(matrix(c(1, 2), nrow = 1), widths = c(5, 1))

# Leave room for the title and explanation
par(oma = c(4, 0, 4, 0))
par(mar = c(4, 5, 1, 1))

# Draw the heatmap as vector graphics to prevent blurring
image(
  x = all_degrees,
  y = all_degrees,
  z = mixing_matrix,
  col = heatmap_colors,
  axes = FALSE,
  useRaster = FALSE,
  xlab = "Degree of Artist 1",
  ylab = "Degree of Artist 2",
  asp = 1
)

axis(1, at = seq(0, max(degrees), by = 5))
axis(2, at = seq(0, max(degrees), by = 5), las = 1)

# Diagonal represents collaborations between artists with equal degrees
abline(a = 0, b = 1, lty = 2, col = "grey40")

box()

# Draw the colour scale
par(mar = c(4, 2, 1, 5))

plot.new()
plot.window(xlim = c(0, 1), ylim = c(0, max_count))

legend_breaks <- seq(0, max_count, length.out = length(heatmap_colors) + 1)

for (i in seq_along(heatmap_colors)) {
  rect(
    0,
    legend_breaks[i],
    1,
    legend_breaks[i + 1],
    col = heatmap_colors[i],
    border = NA
  )
}

axis(4, at = pretty(c(0, max_count)), las = 1)

mtext(
  "Number of collaboration edges",
  side = 4,
  line = 3,
  cex = 0.9
)

box()

# Title and explanation outside the plotting area
mtext(
  "Degree Mixing Heatmap of Artist Collaborations",
  side = 3,
  outer = TRUE,
  line = 2,
  cex = 1.4,
  font = 2
)

mtext(
  paste("Degree assortativity:", round(assortativity, 6)),
  side = 3,
  outer = TRUE,
  line = 0.5,
  cex = 1
)

mtext(
  "Each cell counts collaborations between artists with the degrees shown on the axes.",
  side = 1,
  outer = TRUE,
  line = 1,
  cex = 0.85
)

mtext(
  "Darker blue = more collaborations. Dashed diagonal = equal degrees.",
  side = 1,
  outer = TRUE,
  line = 2.3,
  cex = 0.85
)

invisible(dev.off())

# Verification
stopifnot(is.finite(assortativity))
stopifnot(assortativity >= -1 && assortativity <= 1)
