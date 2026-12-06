source("analysis/generate-graph.R")


if (is_connected(g)) {
  cat("The graph is connected.\n")
} else {
  cat("The graph is NOT connected. Number of connected components:",
      components(g)$no, "\n")
}

deg <- degree(g)
cat("\nDegree sequence:\n")
print(sort(deg, decreasing = TRUE))

hist(
    deg,
    breaks = seq(-0.5, max(deg) + 0.5, by = 1),
    main = "Degree Distribution",
    xlab = "Degree",
    ylab = "Number of nodes",
    col = "steelblue"
)

cat("\nAverage degree:", mean(deg), "\n")

cat("Density:", edge_density(g), "\n")
