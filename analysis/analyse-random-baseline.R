source("analysis/generate-graph.R")


g <- simplify(graph, remove.multiple = TRUE, remove.loops = TRUE)

set.seed(1234)
n_simulations <- 200

# Calculate clustering coefficients of the original network
actual_global <- transitivity(g, type = "global")
actual_local <- transitivity(g, type = "local", isolates = "zero")
actual_mean <- mean(actual_local)
actual_mean_connected <- mean(actual_local[degree(g) >= 2])

# Generate randomized networks that preserve the degree sequence
random_global <- numeric(n_simulations)
random_mean <- numeric(n_simulations)
random_mean_connected <- numeric(n_simulations)

for (i in seq_len(n_simulations)) {
  random_g <- rewire(
    g,
    with = keeping_degseq(
      loops = FALSE,
      niter = ecount(g) * 10
    )
  )

  # Verify that each artist retains the same degree
  stopifnot(identical(degree(g), degree(random_g)))
  stopifnot(is_simple(random_g))

  # Calculate clustering coefficients for each random network
  random_local <- transitivity(random_g, type = "local", isolates = "zero")

  random_global[i] <- transitivity(random_g, type = "global")
  random_mean[i] <- mean(random_local)
  random_mean_connected[i] <- mean(random_local[degree(random_g) >= 2])
}

# Compare actual results against randomized networks
cat("Number of simulations:", n_simulations, "\n")

cat("\nGlobal clustering:\n")
cat("Actual:", round(actual_global, 6), "\n")
cat("Random mean:", round(mean(random_global), 6), "\n")
cat("Random SD:", round(sd(random_global), 6), "\n")

cat("\nMean local clustering:\n")
cat("Actual:", round(actual_mean, 6), "\n")
cat("Random mean:", round(mean(random_mean), 6), "\n")

cat("\nMean local clustering (degree >= 2):\n")
cat("Actual:", round(actual_mean_connected, 6), "\n")
cat("Random mean:", round(mean(random_mean_connected), 6), "\n")

# Proportion of randomized networks with clustering at least as high as observed
p_value <- (sum(random_global >= actual_global) + 1) /
  (n_simulations + 1)

cat("\nEmpirical upper-tail p-value:", round(p_value, 6), "\n")

# Plot actual clustering against randomized networks
pdf("random_clustering_comparison.pdf", width = 9, height = 6)

hist(
  random_global,
  breaks = 20,
  xlim = c(0.28, 0.46),
  col = "lightgrey",
  main = "Clustering: Actual vs Randomized Networks",
  xlab = "Global Clustering Coefficient",
  ylab = "Number of Randomized Networks"
)

abline(v = actual_global, col = "red", lwd = 2)
abline(v = mean(random_global), col = "steelblue", lwd = 2, lty = 2)

legend(
  "topright",
  legend = c("Actual network", "Random mean"),
  col = c("red", "steelblue"),
  lty = c(1, 2),
  lwd = 2
)

invisible(dev.off())