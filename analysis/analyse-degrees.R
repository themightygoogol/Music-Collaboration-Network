GRAPH_SCRIPT <- "analysis/generate-graph.R"


source(GRAPH_SCRIPT)


if (is_connected(graph)) {
  cat("The graph is connected.\n")
} else {
  cat("The graph is NOT connected. Number of connected components:",
      components(graph)$no, "\n")
}

degrees <- degree(graph)
cat("\nDegree sequence:\n")
print(sort(degrees, decreasing = TRUE))

hist(
    degrees,
    breaks = seq(-0.5, max(degrees) + 0.5, by = 1),
    main = "Degree Distribution",
    xlab = "Degree",
    ylab = "Number of nodes",
    col = "steelblue"
)

cat("\nAverage degree:", mean(degrees), "\n")

cat("Density:", edge_density(graph), "\n")
