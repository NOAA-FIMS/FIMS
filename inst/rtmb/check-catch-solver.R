# Offline: Rscript inst/rtmb/check-catch-solver.R
source("inst/rtmb/catch-solver.R")
library(testthat)
n <- c(100, 80, 50)
m <- c(.1, .2, .3)
s <- c(.2, .5, 1)
w <- c(1, 2, 3)
# Independent numeric Baranov expression, without the solver's CDF helper.
catch_at_f <- function(f) sum(n * w * f * s / (m + f * s) * (1 - exp(-m - f * s)))

test_that("bounded roots recover known F and match an independent root finder", {
  for (f in c(0, 1e-7, .01, .5, 1.5, 2.9, 2.95)) {
    target <- catch_at_f(f)
    solution <- fleet_solve_catch(target, n, m, s, w)
    expect_equal(solution$f, f, tolerance = 1e-8)
    expect_equal(solution$predicted_catch, target, tolerance = 1e-9)
  }
  target <- 100
  independent <- stats::uniroot(function(f) catch_at_f(f) - target, c(0, 2.95), tol = 1e-12)$root
  expect_equal(fleet_solve_catch(target, n, m, s, w)$f, independent, tolerance = 1e-10)
  f <- .7
  step <- 1e-5
  expect_equal(fleet_catch_derivative(f, n, m, s, w)$derivative,
    (catch_at_f(f + step) - catch_at_f(f - step)) / (2 * step),
    tolerance = 1e-8
  )
})
test_that("unattainable catches and zero vulnerability are explicit", {
  capacity <- catch_at_f(2.95)
  result <- fleet_solve_catch(2 * capacity, n, m, s, w)
  expect_equal(result$f, 2.95)
  expect_equal(result$predicted_catch, capacity)
  expect_equal(result$shortfall, capacity)
  empty <- fleet_solve_catch(100, 0 * n, m, s, w)
  expect_equal(empty$predicted_catch, 0)
  expect_equal(empty$shortfall, 100)
  zero <- fleet_solve_catch(0, n, m, 0 * s, w)
  expect_equal(zero$f, 0)
  expect_equal(zero$shortfall, 0)
})
test_that("invalid numeric configuration fails before taping", {
  expect_true(fleet_validate_catch_solver(10, n, m, s, w))
  expect_error(fleet_validate_catch_solver(-1, n, m, s, w), "target_catch")
  expect_error(fleet_validate_catch_solver(10, n, 0 * m, s, w), "vectors")
  expect_error(fleet_validate_catch_solver(10, n, m, 2 * s, w), "vectors")
  expect_error(fleet_solve_catch(10, n, m[-1], s, w), "matching")
})
test_that("root derivatives agree with implicit differentiation and change across cap regimes", {
  fun <- function(par) {
    fleet_solve_catch(100, exp(par$log_n) * n, m, s, w)$f
  }
  obj <- RTMB::MakeADFun(fun, list(log_n = 0), silent = TRUE)
  f <- obj$fn(0)
  implicit <- -100 / fleet_catch_derivative(f, n, m, s, w)$derivative
  expect_equal(as.numeric(obj$gr(0)), implicit, tolerance = 1e-8)
  for (log_n in c(-4, 0, 2)) {
    expect_equal(obj$fn(log_n), fun(list(log_n = log_n)), tolerance = 1e-10)
    numerical <- (obj$fn(log_n + 1e-5) - obj$fn(log_n - 1e-5)) / 2e-5
    expect_equal(as.numeric(obj$gr(log_n)), numerical, tolerance = 1e-5)
  }
  expect_equal(as.numeric(obj$gr(-4)), 0)
})
test_that("hybrid iterations and exact-root solving are distinct modes", {
  target <- catch_at_f(2)
  exact <- fleet_solve_catch(target, n, m, s, w)
  hybrid <- fleet_solve_ss_hybrid(target, n, m, s, w)
  expect_equal(exact$f, 2, tolerance = 1e-8)
  expect_gt(abs(hybrid$f - exact$f), 1e-4)
  zero <- fleet_solve_ss_hybrid(0, n, m, s, w)
  expect_equal(zero$f, 0)
  expect_equal(zero$predicted_catch, 0)
})

test_that("solver restores caller tape configuration after success and failure", {
  previous <- RTMB::TapeConfig()
  fleet_solve_catch(100, n, m, s, w)
  expect_identical(RTMB::TapeConfig(), previous)
  expect_error(fleet_solve_catch(100, n, m[-1], s, w), "matching")
  expect_identical(RTMB::TapeConfig(), previous)
})
