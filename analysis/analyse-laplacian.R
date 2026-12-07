source("analysis/generate-graph.R")


g <- simplify(graph, remove.multiple = TRUE, remove.loops = TRUE) # Remove multiple edges and self-loops

L <- as.matrix(laplacian_matrix(g, sparse = FALSE))

# Calculate eigenvalues in ascending order
eigenvalues <- sort(eigen(L, symmetric = TRUE, only.values = TRUE)$values)

# The number of zero eigenvalues equals the number of connected components
zero_eigenvalues <- sum(abs(eigenvalues) < 1e-8)
num_components <- components(g)$no

# Extract the largest connected component
c <- components(g)
largest <- induced_subgraph(g, which(c$membership == which.max(c$csize)))

# Calculate the Laplacian and eigenvalues of the largest component
L_largest <- as.matrix(laplacian_matrix(largest, sparse = FALSE))
eigenvalues_largest <- sort(
  eigen(L_largest, symmetric = TRUE, only.values = TRUE)$values
)

cat("Connected components:", num_components, "\n")
cat("Zero eigenvalues:", zero_eigenvalues, "\n")
cat("Algebraic connectivity:", round(eigenvalues[2], 6), "\n")
cat("Largest component size:", vcount(largest), "\n")
cat("Largest component algebraic connectivity:",
    round(eigenvalues_largest[2], 6), "\n")

# Plot eigenvalues in ascending order.
pdf("laplacian_eigenvalues.pdf", width = 9, height = 6)

plot(
  eigenvalues,
  type = "b",
  pch = 16,
  cex = 0.5,
  col = "steelblue",
  main = "Graph Laplacian Eigenvalues",
  xlab = "Eigenvalue Index",
  ylab = "Eigenvalue"
)

invisible(dev.off())

# Verification
stopifnot(zero_eigenvalues == num_components)
