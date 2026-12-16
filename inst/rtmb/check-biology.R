# Run from repository root: Rscript inst/rtmb/check-biology.R
source("inst/rtmb/biology.R")
library(testthat)

context <- biology_context(0:10, seq(0, 120, by = 2))
p <- biology_example_parameters()
products <- biology_products(context, p)

test_that("biological equations have known values", {
  expect_equal(biology_growth_vb(0, 80, 0.2, 0), 0)
  expect_equal(biology_growth_vb(log(2) / 0.2, 80, 0.2, 0), 40)
  expect_equal(biology_weight(10, 0.01, 3), 10)
  expect_equal(biology_maturity(40, 40, 0.2), 0.5)
  expect_equal(biology_length_probabilities(10, 2, 10), matrix(c(.5, .5), 1))
})
test_that("length probabilities and integrated products are consistent", {
  expect_equal(rowSums(products$probability_length), rep(1, 11))
  expect_true(all(products$probability_length >= 0))
  expect_true(all(products$mature_fraction >= 0 & products$mature_fraction <= 1))
  # With exponent one, expected weight equals alpha times binned mean length.
  linear <- p
  linear$weight_beta <- 1
  expected_length <- drop(products$probability_length %*% context$length_centers)
  expect_equal(
    biology_products(context, linear)$mean_weight,
    p$weight_alpha * expected_length
  )
  # Integrate the joint product, rather than multiplying marginal expectations.
  expect_true(all(products$reproductive_output >=
    products$mature_fraction * products$mean_weight * p$fecundity_per_weight))
})
test_that("spawning timing applies survival exactly once", {
  n <- rep(100, 11)
  expect_equal(
    biology_spawning_output(n, 0, context, products),
    sum(n * products$reproductive_output)
  )
  expect_equal(
    biology_spawning_output(n, 0.2, context, products),
    exp(-0.1) * sum(n * products$reproductive_output)
  )
})
test_that("invalid fixed context fails before taping", {
  expect_error(biology_context(c(1, 1), 0:10), "ages")
  expect_error(biology_context(0:10, c(0, 2, 1)), "length_edges")
  expect_error(biology_context(0:10, 0:10, 2), "spawning_fraction")
})
test_that("RTMB tapes the entire chain and matches numerical derivatives", {
  skip_if_not_installed("RTMB")
  objective <- function(par) {
    parameters <- p
    parameters$linf <- exp(par$log_linf)
    parameters$k <- exp(par$log_k)
    parameters$length_cv <- exp(par$log_cv)
    parameters$maturity_l50 <- par$l50
    output <- biology_products(context, parameters)
    log(biology_spawning_output(rep(100, 11), 0.2, context, output))
  }
  initial <- list(
    log_linf = log(80), log_k = log(.2),
    log_cv = log(.1), l50 = 40
  )
  obj <- RTMB::MakeADFun(objective, initial, silent = TRUE)
  x <- obj$par
  step <- 1e-5
  numerical <- vapply(seq_along(x), function(i) {
    upper <- lower <- x
    upper[i] <- upper[i] + step
    lower[i] <- lower[i] - step
    (obj$fn(upper) - obj$fn(lower)) / (2 * step)
  }, numeric(1))
  expect_equal(as.numeric(obj$gr(x)), numerical, tolerance = 1e-5)
  expect_equal(obj$fn(x), objective(initial), tolerance = 1e-10)
})

test_that("parameter validation catches invalid natural-scale inputs", {
  expect_true(biology_validate_parameters(context, p))
  invalid <- p
  invalid$length_cv <- 0
  expect_error(biology_validate_parameters(context, invalid), "positive")
  invalid <- p
  invalid$t0 <- 1
  expect_error(biology_validate_parameters(context, invalid), "exceed t0")
  invalid <- p
  invalid$k <- c(.1, .2)
  expect_error(biology_validate_parameters(context, invalid), "scalar")
})
