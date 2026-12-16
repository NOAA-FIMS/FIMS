# Run from repository root: Rscript inst/rtmb/check-population.R
source("inst/rtmb/biology.R")
source("inst/rtmb/population.R")
library(testthat)
context <- biology_context(0:10, seq(0, 120, 2))
p <- biology_example_parameters()
products <- biology_products(context, p)
r0 <- 1000
h <- 0.75

test_that("constant mortality matches the geometric plus-group solution", {
  m <- .2
  expected <- exp(-m * context$ages)
  expected[11] <- exp(-m * 10) / (1 - exp(-m))
  expect_equal(population_numbers_per_recruit(context, m), expected)
  expect_equal(sum(expected), 1 / (1 - exp(-m)))
  eq <- population_unfished(context, products, m, r0)
  expect_equal(eq$b0, r0 * eq$spr0)
  expect_equal(eq$numbers, r0 * expected)
})
test_that("age-specific M equilibrium is invariant under annual aging", {
  m <- seq(.1, .4, length.out = 11)
  eq <- population_unfished(context, products, m, r0)
  expect_equal(population_advance(eq$numbers, m, r0), eq$numbers)
  expect_equal(sum(eq$numbers * (1 - exp(-m))), r0)
  # Iterative population dynamics independently converge to the closed form.
  numbers <- rep(0, 11)
  for (year in 1:500) numbers <- population_advance(numbers, m, r0)
  expect_equal(numbers, eq$numbers, tolerance = 1e-10)
  recruits <- population_recruitment_bh(eq$b0, eq, h)
  expect_equal(population_advance(eq$numbers, m, recruits), eq$numbers)
})
test_that("SPR timing and terminal biology have a known solution", {
  constant <- list(reproductive_output = rep(2, 11))
  eq <- population_unfished(context, constant, .2, r0)
  expect_equal(eq$spr0, 2 * exp(-.1) / (1 - exp(-.2)))
  single <- biology_context(0, 0:10)
  eq1 <- population_unfished(single, list(reproductive_output = 2), .2, r0)
  expect_equal(eq1$numbers, r0 / (1 - exp(-.2)))
  expect_equal(population_advance(eq1$numbers, .2, r0), eq1$numbers)
  expect_equal(eq1$spr0, eq$spr0)
  expect_equal(
    population_numbers_per_recruit(single, 1e-12),
    1 / (-expm1(-1e-12))
  )
})
test_that("BH satisfies the defining stock-recruit identities", {
  eq <- population_unfished(context, products, .2, r0)
  expect_equal(population_recruitment_bh(0, eq, h), 0)
  expect_equal(population_recruitment_bh(eq$b0, eq, h), r0)
  expect_equal(population_recruitment_bh(.2 * eq$b0, eq, h), h * r0)
  recruits <- population_recruitment_bh(seq(0, 2, length.out = 20) * eq$b0, eq, h)
  expect_true(all(diff(recruits) > 0))
})
test_that("invalid configuration fails before taping", {
  expect_true(population_validate(context, .2, r0, h))
  expect_error(population_validate(context, rep(.2, 2), r0, h), "mortality")
  expect_error(population_validate(context, 0, r0, h), "terminal")
  expect_error(population_validate(context, -.1, r0, h), "mortality")
  expect_error(population_validate(context, .2, 0, h), "r0")
  expect_error(population_validate(context, .2, r0, 1), "steepness")
  expect_error(population_validate(context, .2, r0, .2), "steepness")
  irregular <- biology_context(c(0, 2, 3), 0:10)
  expect_error(population_validate(irregular, .2, r0, h), "one year")
  expect_error(
    population_unfished(context, list(reproductive_output = 1), .2, r0),
    "match"
  )
})
test_that("joint equilibrium and BH gradients match finite differences", {
  objective <- function(par) {
    parameters <- p
    parameters$k <- exp(par$log_k)
    output <- biology_products(context, parameters)
    mortality <- exp(par$log_m)
    eq <- population_unfished(context, output, mortality, exp(par$log_r0))
    steepness <- .2 + .8 / (1 + exp(-par$logit_h))
    # Absolute spawning input avoids cancelling all SPR dependence in B/B0.
    recruits <- population_recruitment_bh(1e6, eq, steepness)
    next_numbers <- population_advance(eq$numbers, mortality, recruits)
    log(sum(next_numbers)) + log(eq$b0) + log(recruits)
  }
  initial <- list(
    log_k = log(.2), log_m = log(seq(.1, .3, length.out = 11)),
    log_r0 = log(r0), logit_h = log((h - .2) / (1 - h))
  )
  obj <- RTMB::MakeADFun(objective, initial, silent = TRUE)
  x <- obj$par
  numerical <- vapply(seq_along(x), function(i) {
    upper <- lower <- x
    upper[i] <- upper[i] + 1e-5
    lower[i] <- lower[i] - 1e-5
    (obj$fn(upper) - obj$fn(lower)) / 2e-5
  }, numeric(1))
  expect_equal(as.numeric(obj$gr(x)), numerical, tolerance = 1e-5)
  expect_equal(obj$fn(x), objective(initial), tolerance = 1e-10)
})
