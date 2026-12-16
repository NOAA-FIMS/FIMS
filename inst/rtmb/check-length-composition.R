# Offline, independent checks for catch-number length mixtures and observations.
source("inst/rtmb/load.R")
rtmb_load()
library(testthat)
context <- biology_context(0:12, c(20, 40, 60, 80))
config <- assessment_config(context, biology_example_parameters(), .2, .75,
  rep(c(.5, 1, 1.5, .8), 3), 3, 1)
truth <- list(log_r0 = log(1000), log_f_scale = log(.25), log_q = log(.01))
prediction <- assessment_predict(config, 1000, .25, .01)
probability <- prediction$catch_numbers_at_length / rowSums(prediction$catch_numbers_at_length)
counts <- round(300 * probability)
age_counts <- round(200 * prediction$catch_numbers_at_age / rowSums(prediction$catch_numbers_at_age))
sd <- .1
make_data <- function(length_counts = counts, age = NULL, cfg = config) {
  assessment_data(cfg, prediction$catch * exp(-sd^2 / 2),
    prediction$index * exp(-sd^2 / 2), sd, sd,
    catch_age_counts = age, catch_length_counts = length_counts)
}

test_that("length mixtures agree with independent normal-CDF and Baranov calculations", {
  p <- config$biology
  mean_length <- p$linf * (1 - exp(-p$k * (context$ages + context$spawning_fraction - p$t0)))
  alk <- t(vapply(seq_along(context$ages), function(a) {
    stats::pnorm(c(context$length_cuts, Inf), mean_length[a], p$length_cv * mean_length[a]) -
      stats::pnorm(c(-Inf, context$length_cuts), mean_length[a], p$length_cv * mean_length[a])
  }, numeric(3)))
  selection <- 1 / (1 + exp(-(context$ages - 3)))
  expected <- t(vapply(seq_along(config$effort), function(y) {
    f <- .25 * config$effort[y] * selection
    z <- .2 + f
    caught <- prediction$numbers[y, ] * f / z * (1 - exp(-z))
    vapply(seq_len(3), function(bin) sum(caught * alk[, bin]), numeric(1))
  }, numeric(3)))
  expect_equal(unname(prediction$catch_numbers_at_length), expected, tolerance = 1e-10)
  expect_equal(unname(rowSums(prediction$catch_numbers_at_length)),
    unname(rowSums(prediction$catch_numbers_at_age)), tolerance = 1e-10)
  expect_identical(dim(prediction$catch_numbers_at_length), c(12L, 3L))
  expect_identical(colnames(prediction$catch_numbers_at_length), c("30", "50", "70"))
  expect_equal(prediction$length_centers, c(30, 50, 70))
  expect_equal(prediction$length_cuts, c(40, 60))
  # The finite outside edges are not truncation points: both outer tails survive.
  expect_gt(alk[1, 1], .99)
  expect_gt(stats::pnorm(80, utils::tail(mean_length, 1),
    p$length_cv * utils::tail(mean_length, 1), lower.tail = FALSE), .01)
})

test_that("age and length likelihoods add independently with full multinomial constants", {
  baseline <- assessment_objective(config, make_data(NULL))(truth)
  length_nll <- -sum(vapply(1:12, function(y) {
    stats::dmultinom(counts[y, ], prob = probability[y, ], log = TRUE)
  }, numeric(1)))
  age_nll <- -sum(vapply(1:12, function(y) {
    stats::dmultinom(age_counts[y, ], prob = prediction$catch_numbers_at_age[y, ], log = TRUE)
  }, numeric(1)))
  expect_equal(assessment_objective(config, make_data())(truth),
    baseline + length_nll, tolerance = 1e-10)
  expect_equal(assessment_objective(config, make_data(age = age_counts))(truth),
    baseline + length_nll + age_nll, tolerance = 1e-10)
})

test_that("length samples validate shapes and missingness before taping", {
  expect_error(make_data(counts[, -1]), "year-by-length")
  bad <- counts; bad[1, 1] <- NA_real_
  expect_error(make_data(bad), "entirely")
  for (value in c(-1, .5, Inf)) {
    bad <- counts; bad[1, 1] <- value
    expect_error(make_data(bad), "integer")
  }
  bad <- counts; bad[1, ] <- 0
  expect_error(make_data(bad), "positive row totals")
  cfg <- config; cfg$effort[1] <- 0
  expect_error(assessment_data(cfg, rep(NA_real_, 12), prediction$index, sd, sd,
    catch_length_counts = counts), "missing catch length")
  cfg <- config; cfg$selectivity[] <- 0
  expect_error(make_data(cfg = cfg), "positive fleet vulnerability")
  missing <- counts; missing[1, ] <- NA_real_
  cfg <- config; cfg$effort[1] <- 0
  observed <- assessment_data(cfg, rep(NA_real_, 12), rep(NA_real_, 12), sd, sd,
    catch_length_counts = missing)
  obj <- RTMB::MakeADFun(assessment_objective(cfg, observed), truth, silent = TRUE)
  expect_true(is.finite(obj$fn(obj$par)))
  expect_true(all(is.finite(obj$gr(obj$par))))
})

test_that("joint length gradients and synthetic fitting retain their AD dependence", {
  fn <- assessment_objective(config, make_data(age = age_counts))
  initial <- list(log_r0 = log(800), log_f_scale = log(.15), log_q = log(.02))
  obj <- RTMB::MakeADFun(fn, initial, silent = TRUE)
  for (x in list(obj$par, unlist(truth))) {
    numerical <- vapply(seq_along(x), function(i) {
      upper <- lower <- x
      upper[i] <- upper[i] + 1e-5
      lower[i] <- lower[i] - 1e-5
      (fn(as.list(upper)) - fn(as.list(lower))) / 2e-5
    }, numeric(1))
    expect_equal(as.numeric(obj$gr(x)), unname(numerical), tolerance = 1e-5)
    expect_equal(obj$fn(x), fn(as.list(x)), tolerance = 1e-10)
  }
  fit <- stats::nlminb(obj$par, obj$fn, obj$gr, control = list(rel.tol = 1e-10))
  expect_identical(fit$convergence, 0L)
  expect_lt(max(abs(exp(fit$par) / exp(unlist(truth)) - 1)), .02)
  expect_lt(max(abs(obj$gr(fit$par))), 1e-3)

  growth_fn <- function(par) {
    cfg <- config
    cfg$biology$k <- exp(par$log_k)
    pred <- assessment_predict(cfg, 1000, .25, .01)
    sum(pred$catch_numbers_at_length[, 3]) / sum(pred$catch_numbers_at_length)
  }
  growth <- RTMB::MakeADFun(growth_fn, list(log_k = log(.2)), silent = TRUE)
  x <- growth$par[1]
  numerical <- (growth_fn(list(log_k = x + 1e-5)) - growth_fn(list(log_k = x - 1e-5))) / 2e-5
  expect_gt(abs(numerical), .01)
  expect_equal(as.numeric(growth$gr(x)), unname(numerical), tolerance = 1e-6)
})

test_that("unreachable length bins preserve zero probabilities without NaN terms", {
  cfg <- assessment_config(biology_context(0, c(0, 1000, 2000)),
    biology_example_parameters(), .2, .75, 1, 3, 1)
  pred <- assessment_predict(cfg, 1000, .25, .01)
  expect_identical(dim(pred$catch_numbers_at_length), c(1L, 2L))
  expect_equal(unname(pred$catch_numbers_at_length[1, 2]), 0)
  observed <- assessment_data(cfg, NA_real_, NA_real_, sd, sd,
    catch_length_counts = matrix(c(100, 0), 1, 2))
  fn <- assessment_objective(cfg, observed)
  expect_equal(fn(truth), 0, tolerance = 1e-12)
  obj <- RTMB::MakeADFun(fn, truth, silent = TRUE)
  expect_true(all(is.finite(obj$gr(obj$par))))
  impossible <- assessment_data(cfg, NA_real_, NA_real_, sd, sd,
    catch_length_counts = matrix(c(100, 1), 1, 2))
  expect_identical(assessment_objective(cfg, impossible)(truth), Inf)
})
