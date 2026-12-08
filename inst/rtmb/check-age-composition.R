# Offline checks for the restricted single-fleet catch-at-age observation model.
source("inst/rtmb/load.R")
rtmb_load()
library(testthat)
config <- assessment_config(
  biology_context(0:12, seq(0, 120, 2)), biology_example_parameters(), .2, .75,
  rep(c(.5, 1, 1.5, .8), 3), 3, 1
)
truth <- list(log_r0 = log(1000), log_f_scale = log(.25), log_q = log(.01))
prediction <- assessment_predict(config, 1000, .25, .01)
probability <- prediction$catch_numbers_at_age / rowSums(prediction$catch_numbers_at_age)
counts <- round(probability * 300)
sd <- .1
make_data <- function(age_counts = counts, cfg = config) {
  assessment_data(cfg, prediction$catch * exp(-sd^2 / 2),
    prediction$index * exp(-sd^2 / 2), sd, sd, catch_age_counts = age_counts)
}

test_that("catch numbers and the multinomial likelihood match independent calculations", {
  expect_identical(dim(prediction$catch_numbers_at_age), c(12L, 13L))
  expect_identical(colnames(prediction$catch_numbers_at_age), as.character(0:12))
  full <- rtmb_population(config$model, within(config$model$parameters, {
    recruitment$r0 <- 1000
    fleet$values <- .25 * config$effort
    fleet$q <- .01
  }))
  expect_equal(unname(prediction$catch_numbers_at_age), unname(full$catch_numbers_at_age[, , 1]))
  base <- assessment_data(config, prediction$catch * exp(-sd^2 / 2),
    prediction$index * exp(-sd^2 / 2), sd, sd)
  expected <- -sum(vapply(seq_len(nrow(counts)), function(y) {
    stats::dmultinom(counts[y, ], prob = probability[y, ], log = TRUE)
  }, numeric(1)))
  expect_equal(assessment_objective(config, make_data())(truth) -
    assessment_objective(config, base)(truth), expected, tolerance = 1e-10)
  # Length-dependent weight makes biomass proportions a different observation model.
  biomass <- sweep(prediction$catch_numbers_at_age, 2,
    full$products[[1]]$selected_weight, "*")
  biomass <- biomass / rowSums(biomass)
  expect_gt(max(abs(probability - biomass)), .01)
})

test_that("composition validation rejects malformed or unobservable samples", {
  expect_error(make_data(counts[-1, ]), "year-by-age")
  bad <- counts; bad[1, 1] <- NA_real_
  expect_error(make_data(bad), "entirely")
  bad <- counts; bad[1, 1] <- -.5
  expect_error(make_data(bad), "integer")
  bad <- counts; bad[1, 1] <- .5
  expect_error(make_data(bad), "integer")
  bad <- counts; bad[1, 1] <- Inf
  expect_error(make_data(bad), "integer")
  bad <- counts; bad[1, ] <- 0
  expect_error(make_data(bad), "positive row totals")
  cfg <- config; cfg$effort[1] <- 0
  expect_error(assessment_data(cfg, rep(NA_real_, 12), prediction$index, sd, sd,
    catch_age_counts = counts), "missing catch age")
  cfg <- config; cfg$selectivity[] <- 0
  expect_error(make_data(cfg = cfg), "positive fleet vulnerability")
})

test_that("whole missing years and zero-probability bins are handled without floors", {
  cfg <- config
  cfg$effort[1] <- 0
  cfg$selectivity[1] <- 0
  pred <- assessment_predict(cfg, 1000, .25, .01)
  sampled <- counts
  sampled[1, ] <- NA_real_
  sampled[, 1] <- 0
  sampled[1, ] <- NA_real_
  observed <- assessment_data(cfg, rep(NA_real_, 12), rep(NA_real_, 12), sd, sd,
    catch_age_counts = sampled)
  fn <- assessment_objective(cfg, observed)
  expected <- -sum(vapply(2:12, function(y) {
    stats::dmultinom(sampled[y, ], prob = pred$catch_numbers_at_age[y, ], log = TRUE)
  }, numeric(1)))
  expect_equal(fn(truth), expected, tolerance = 1e-10)
  sampled[2, 1] <- 1
  impossible <- assessment_objective(cfg, assessment_data(cfg,
    rep(NA_real_, 12), rep(NA_real_, 12), sd, sd, catch_age_counts = sampled))
  expect_identical(impossible(truth), Inf)
  obj <- RTMB::MakeADFun(fn, truth, silent = TRUE)
  expect_true(is.finite(obj$fn(obj$par)))
  expect_true(all(is.finite(obj$gr(obj$par))))
})

test_that("joint composition gradients and fitting work on the same tape", {
  fn <- assessment_objective(config, make_data())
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
  expect_lt(max(abs(exp(fit$par) / exp(unlist(truth)) - 1)), .01)
  expect_lt(max(abs(obj$gr(fit$par))), 1e-3)
})

test_that("a singleton age sample has probability one and zero composition NLL", {
  cfg <- assessment_config(biology_context(0, c(0, 10, 20)),
    biology_example_parameters(), .2, .75, 1, 3, 1)
  observed <- assessment_data(cfg, NA_real_, NA_real_, sd, sd,
    catch_age_counts = matrix(10, 1, 1))
  expect_identical(dim(assessment_predict(cfg, 1000, .25, .01)$catch_numbers_at_age), c(1L, 1L))
  expect_equal(assessment_objective(cfg, observed)(truth), 0, tolerance = 1e-12)
})
