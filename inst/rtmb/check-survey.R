# Offline checks for one independent, nonlethal biomass survey.
source("inst/rtmb/load.R")
rtmb_load()
library(testthat)
context <- biology_context(0:5, seq(0, 120, 5), .1)
groups <- list(
  small = rtmb_group(rtmb_biology_empirical(c(.1, .3, .7, 1, 2, 3), 1), .2),
  large = rtmb_group(rtmb_biology_empirical(c(.2, .5, 1, 2, 3, 4), 1), .35)
)
recruitment <- rtmb_recruitment_bh(1000, .75, c(small = .4, large = .6))
fleet <- rtmb_fleet(rtmb_selectivity("age_logistic", 2, 1), c(.1, .3, .2, .15), q = .02)
timing <- rtmb_timing("previous_year", .1, .2, .3)
make_model <- function(survey = NULL, g = groups) {
  rtmb_population_model(context, 2000:2003, g, recruitment, fleet, timing, survey = survey)
}
baseline <- rtmb_population(make_model())
selection <- c(.1, .2, .4, .7, .9, 1)

test_that("survey indices match independent multi-group survival and biomass calculations", {
  for (fraction in c(0, .8, 1)) {
    model <- make_model(rtmb_survey(rtmb_selectivity("age_supplied", values = selection),
      q = .03, fraction = fraction))
    result <- rtmb_population(model)
    expected <- vapply(seq_along(model$years), function(y) {
      .03 * sum(vapply(seq_along(groups), function(g) {
        z <- groups[[g]]$mortality + fleet$parameters$values[y] /
          (1 + exp(-(context$ages - 2)))
        sum(baseline$numbers_begin[y, , g] * exp(-z * fraction) *
          selection * groups[[g]]$biology$parameters$weight)
      }, numeric(1)))
    }, numeric(1))
    expect_equal(unname(result$index), expected, tolerance = 1e-10)
    for (quantity in c("numbers_begin", "catch_weight", "catch_numbers_at_age",
      "spawning", "recruitment", "next_numbers")) {
      expect_identical(result[[quantity]], baseline[[quantity]])
    }
    parameters <- model$parameters
    parameters$survey$q <- .06
    expect_equal(rtmb_population(model, parameters)$index, 2 * result$index)
  }
})

test_that("the survey remains nonlethal with catch-conditioned fishing and same-year recruitment", {
  survey <- rtmb_survey(rtmb_selectivity("age_supplied", values = selection), .03, .8)
  for (mode in c("bounded_root", "ss_hybrid")) {
    f <- rtmb_fleet(fleet$selectivity, baseline$catch_weight, mode = mode)
    plain <- rtmb_population(rtmb_population_model(context, 2000:2003, groups,
      recruitment, f, timing))
    observed <- rtmb_population(rtmb_population_model(context, 2000:2003, groups,
      recruitment, f, timing, survey = survey))
    for (quantity in c("annual_f", "numbers_begin", "catch_weight", "spawning")) {
      expect_identical(observed[[quantity]], plain[[quantity]])
    }
  }
  g <- groups
  for (i in seq_along(g)) g[[i]]$biology$parameters$maturity <- c(0, rep(1, 5))
  r <- recruitment
  r$parameters$deviations <- c(.2, -.1, .05, 0)
  recruit_survey <- rtmb_survey(rtmb_selectivity("age_supplied", values = c(1, rep(0, 5))), .03, .8)
  result <- rtmb_population(rtmb_population_model(context, 2000:2003, g, r,
    fleet, rtmb_timing("same_year", 0, .2, .3), survey = recruit_survey))
  expected <- vapply(1:4, function(y) {
    .03 * sum(vapply(seq_along(g), function(i) {
      z <- g[[i]]$mortality + fleet$parameters$values[y] / (1 + exp(2))
      result$numbers_begin[y, 1, i] * exp(-z * .8) * g[[i]]$biology$parameters$weight[1]
    }, numeric(1)))
  }, numeric(1))
  expect_equal(unname(result$index), expected, tolerance = 1e-10)
})

p <- biology_example_parameters()
p$length_cv <- .25
vb_groups <- list(stock = rtmb_group(rtmb_biology_vb(p), .2))
make_vb <- function(survey) {
  rtmb_population_model(context, 2000:2003, vb_groups,
    rtmb_recruitment_bh(1000, .75, c(stock = 1)), fleet, timing, survey = survey)
}

test_that("length survey selection integrates selected biomass at the survey time", {
  model <- make_vb(rtmb_survey(rtmb_selectivity("length_logistic", 40, .15), .012, .85))
  result <- rtmb_population(model)
  mean_length <- p$linf * (1 - exp(-p$k * (context$ages + .85 - p$t0)))
  alk <- t(vapply(seq_along(context$ages), function(a) {
    stats::pnorm(c(context$length_cuts, Inf), mean_length[a], p$length_cv * mean_length[a]) -
      stats::pnorm(c(-Inf, context$length_cuts), mean_length[a], p$length_cv * mean_length[a])
  }, numeric(length(context$length_centers))))
  selectivity <- 1 / (1 + exp(-.15 * (context$length_centers - 40)))
  weight <- p$weight_alpha * context$length_centers^p$weight_beta
  vulnerable <- as.vector(alk %*% (selectivity * weight))
  expected <- vapply(1:4, function(y) {
    z <- .2 + fleet$parameters$values[y] / (1 + exp(-(context$ages - 2)))
    .012 * sum(result$numbers_begin[y, , 1] * exp(-z * .85) * vulnerable)
  }, numeric(1))
  expect_equal(unname(result$index), expected, tolerance = 1e-10)
  expect_equal(result$products$stock$survey$biology$mean_length, mean_length)
  expect_equal(result$products$stock$survey$vulnerable_weight, vulnerable)
  naive <- as.vector(alk %*% selectivity) * as.vector(alk %*% weight)
  expect_gt(max(abs(naive - vulnerable)), .01)
  expect_gt(max(abs(result$products$stock$survey$biology$mean_weight -
    result$products$stock$fleet$mean_weight)), .01)
})

test_that("survey configuration and runtime shapes are validated", {
  for (q in c(0, -1, Inf)) {
    expect_error(make_vb(rtmb_survey(rtmb_selectivity("age_supplied", values = 1), q)), "survey q")
  }
  for (fraction in list(-.1, 1.1, NA_real_, c(.2, .3))) {
    expect_error(make_vb(rtmb_survey(rtmb_selectivity("age_supplied", values = 1),
      fraction = fraction)), "survey fraction")
  }
  expect_error(make_model(rtmb_survey(rtmb_selectivity("age_supplied", values = c(.1, .2)))), "survey selectivity")
  expect_error(make_model(rtmb_survey(rtmb_selectivity("age_supplied", values = 1.1))), "survey selectivity")
  expect_error(make_vb(rtmb_survey(rtmb_selectivity("age_logistic", 2, 0))), "survey selectivity slope")
  expect_error(make_model(rtmb_survey(rtmb_selectivity("length_logistic", 40, .1))), "length distributions")
  model <- make_vb(rtmb_survey(rtmb_selectivity("age_logistic", 2, 1)))
  parameters <- model$parameters
  parameters$survey$q <- c(1, 2)
  expect_error(rtmb_population(model, parameters), "parameter shape: survey q", fixed = TRUE)
  parameters <- model$parameters
  parameters$survey$selectivity$location <- NULL
  expect_error(rtmb_population(model, parameters), "survey parameter names")
})

test_that("zero vulnerability gives a finite zero index without changing mortality", {
  model <- make_vb(rtmb_survey(rtmb_selectivity("length_logistic", 1e4, 100)))
  result <- rtmb_population(model)
  expect_equal(result$index, rep(0, 4))
  parameters <- model$parameters
  parameters$fleet$values <- 0
  expect_equal(rtmb_population(model, parameters)$catch_weight, rep(0, 4))
  model <- make_vb(rtmb_survey(rtmb_selectivity("age_supplied", values = 1), fraction = 0))
  parameters <- model$parameters
  parameters$fleet$values <- 0
  expect_true(all(rtmb_population(model, parameters)$index > 0))
})

test_that("survey q, length selection, fishing, and growth gradients match finite differences", {
  model <- make_vb(rtmb_survey(rtmb_selectivity("length_logistic", 40, .15), .012, .85))
  fn <- function(par) {
    parameters <- model$parameters
    parameters$survey$q <- exp(par$log_q)
    parameters$survey$selectivity$location <- par$location
    parameters$survey$selectivity$slope <- exp(par$log_slope)
    parameters$biology$stock$k <- exp(par$log_k)
    parameters$fleet$values <- fleet$parameters$values * exp(par$log_f)
    log(sum(rtmb_population(model, parameters)$index))
  }
  initial <- list(log_q = log(.012), location = 40, log_slope = log(.15), log_k = log(.2), log_f = 0)
  obj <- RTMB::MakeADFun(fn, initial, silent = TRUE)
  for (x in list(obj$par, obj$par + c(.1, 2, -.1, .1, -.2))) {
    numerical <- vapply(seq_along(x), function(i) {
      upper <- lower <- x
      upper[i] <- upper[i] + 1e-5
      lower[i] <- lower[i] - 1e-5
      (fn(as.list(upper)) - fn(as.list(lower))) / 2e-5
    }, numeric(1))
    expect_equal(as.numeric(obj$gr(x)), unname(numerical), tolerance = 1e-6)
    expect_equal(obj$fn(x), fn(as.list(x)), tolerance = 1e-10)
    expect_equal(as.numeric(obj$gr(x))[1], 1, tolerance = 1e-10)
  }
})

test_that("the assessment fits a distinct survey and retains the legacy default", {
  ctx <- biology_context(0:20, seq(0, 120, 2))
  legacy <- assessment_config(ctx, biology_example_parameters(), .2, .75,
    rep(c(.5, 1, 1.5, .8), 5), 3, 1)
  matched <- legacy
  matched$survey <- rtmb_survey(rtmb_selectivity("age_supplied", values = legacy$selectivity), fraction = .5)
  pred <- assessment_predict(legacy, 1000, .25, .01)
  expect_equal(assessment_predict(matched, 1000, .25, .01)$index, pred$index, tolerance = 1e-12)
  cfg <- assessment_config(ctx, biology_example_parameters(), .2, .75,
    legacy$effort, 3, 1,
    survey = rtmb_survey(rtmb_selectivity("age_logistic", 5, .7), q = .02, fraction = .8))
  distinct <- assessment_predict(cfg, 1000, .25, .015)
  expect_identical(distinct$catch, pred$catch)
  expect_gt(max(abs(distinct$index - pred$index)), .1)
  sd <- .1
  observed <- assessment_data(cfg, distinct$catch * exp(-sd^2 / 2),
    distinct$index * exp(-sd^2 / 2), sd, sd)
  obj <- RTMB::MakeADFun(assessment_objective(cfg, observed),
    list(log_r0 = log(800), log_f_scale = log(.15), log_q = log(.02)), silent = TRUE)
  fit <- stats::nlminb(obj$par, obj$fn, obj$gr, control = list(rel.tol = 1e-10))
  expect_identical(fit$convergence, 0L)
  expect_equal(unname(exp(fit$par)), c(1000, .25, .015), tolerance = 1e-5)
  expect_lt(max(abs(obj$gr(fit$par))), 1e-3)
})
