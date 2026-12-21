# Direct module access for power users.
test_that("Dirichlet multinomial is exported and evaluates multiple rows", {
  on.exit(clear())
  distribution <- methods::new(FIMS::DDirichletMultinomDistribution)
  counts <- rbind(c(12, 8, 20), c(5, 15, 10))
  probabilities <- rbind(c(0.3, 0.2, 0.5), c(0.2, 0.5, 0.3))
  distribution$dims$resize(2)
  distribution$dims$set(0, nrow(counts))
  distribution$dims$set(1, ncol(counts))
  distribution$observed_values[] <- as.vector(t(counts))
  distribution$expected_values[] <- as.vector(t(probabilities))

  for (theta in c(0.2, 1, 5)) {
    distribution$theta$value <- theta
    expected <- sum(vapply(seq_len(nrow(counts)), function(i) {
      x <- counts[i, ]
      alpha <- theta * sum(x) * probabilities[i, ]
      lgamma(sum(x) + 1) - sum(lgamma(x + 1)) +
        lgamma(sum(alpha)) - lgamma(sum(x + alpha)) +
        sum(lgamma(x + alpha) - lgamma(alpha))
    }, numeric(1)))
    #' @description The exported power-user module evaluates row-major counts with a configurable linear theta.
    expect_equal(distribution$evaluate(), expected)
  }
})
