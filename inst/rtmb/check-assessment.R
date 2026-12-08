# Run from repository root: Rscript inst/rtmb/check-assessment.R
source("inst/rtmb/biology.R")
source("inst/rtmb/population.R")
source("inst/rtmb/fleet.R")
source("inst/rtmb/modules.R")
source("inst/rtmb/engine.R")
source("inst/rtmb/assessment.R")
library(testthat)
context <- biology_context(0:20, seq(0, 120, 2))
config <- assessment_config(
  context, biology_example_parameters(), .2, .75,
  rep(c(.5, 1, 1.5, .8), 5), 3, 1
)
prediction <- assessment_predict(config, 1000, .25, .01)
sd <- .1
# Observations at the distribution medians yield exact parameter recovery with
# fixed log SD. These are not arithmetic-mean observations or a noisy replicate.
data <- assessment_data(
  config, prediction$catch * exp(-sd^2 / 2),
  prediction$index * exp(-sd^2 / 2), sd, sd
)
objective <- assessment_objective(config, data)
initial <- list(log_r0 = log(800), log_f_scale = log(.15), log_q = log(.02))

test_that("Baranov catch and natural deaths balance abundance", {
  numbers <- c(100, 80, 50)
  m <- c(.1, .2, .3)
  sel <- c(.2, .5, 1)
  weight <- c(1, 2, 3)
  result <- fleet_annual(numbers, m, .4, sel, weight, .5, .01)
  z <- m + .4 * sel
  expected <- numbers * (.4 * sel) / z * (1 - exp(-z))
  expect_equal(result$catch_numbers, expected)
  expect_equal(result$catch_biomass, sum(expected * weight))
  expect_equal(
    result$catch_numbers + result$natural_deaths + result$survivors,
    numbers
  )
  expect_equal(result$index, .01 * sum(numbers * exp(-.5 * z) * sel * weight))
  zero <- fleet_annual(numbers, m, 0, sel, weight, 0, .01)
  expect_equal(zero$catch_biomass, 0)
  expect_equal(zero$survivors, numbers * exp(-m))
  expect_equal(fleet_selectivity_logistic(3, 3, 1), .5)
})
test_that("zero fishing preserves equilibrium and annual aging matches records", {
  unfished <- config
  unfished$effort[] <- 0
  result <- assessment_predict(unfished, 1000, .25, .01)
  expect_equal(result$catch, rep(0, 20))
  expect_equal(result$final_numbers, result$equilibrium$numbers)
  expect_equal(result$spawning, rep(result$equilibrium$b0, 20))
  m <- config$natural_mortality + .25 * config$effort[1] * config$selectivity
  expect_equal(
    prediction$numbers[2, ],
    population_advance(prediction$numbers[1, ], m, prediction$recruits[1])
  )
})
test_that("lognormal likelihood matches independent stats evaluation", {
  truth <- list(log_r0 = log(1000), log_f_scale = log(.25), log_q = log(.01))
  expected <- -sum(stats::dlnorm(data$catch, log(prediction$catch) - sd^2 / 2,
    sd,
    log = TRUE
  )) -
    sum(stats::dlnorm(data$index, log(prediction$index) - sd^2 / 2,
      sd,
      log = TRUE
    ))
  expect_equal(objective(truth), expected)
  missing <- assessment_data(config, rep(NA_real_, 20), data$index, sd, sd)
  expect_equal(
    assessment_objective(config, missing)(truth),
    -sum(stats::dlnorm(data$index, log(prediction$index) - sd^2 / 2,
      sd,
      log = TRUE
    ))
  )
  obj <- RTMB::MakeADFun(assessment_objective(config, missing), truth, silent = TRUE)
  expect_equal(obj$fn(obj$par), assessment_objective(config, missing)(truth))
})
test_that("invalid data and fleet configuration fail before taping", {
  expect_error(assessment_data(config, rep(0, 20), data$index, sd, sd), "positive")
  expect_error(assessment_data(config, data$catch[-1], data$index, sd, sd), "per year")
  expect_error(assessment_data(config, data$catch, data$index, 0, sd), "log SD")
  expect_error(
    assessment_config(context, config$biology, 0, .75, 1, 3, 1),
    "mortality"
  )
  expect_error(
    assessment_config(context, config$biology, .2, .75, -1, 3, 1),
    "effort"
  )
  no_effort <- config
  no_effort$effort[1] <- 0
  expect_error(assessment_data(no_effort, data$catch, data$index, sd, sd), "zero-effort")
})
test_that("joint catch-index gradients match finite differences", {
  obj <- RTMB::MakeADFun(objective, initial, silent = TRUE)
  x <- obj$par
  numerical <- vapply(seq_along(x), function(i) {
    upper <- lower <- x
    upper[i] <- upper[i] + 1e-5
    lower[i] <- lower[i] - 1e-5
    (obj$fn(upper) - obj$fn(lower)) / 2e-5
  }, numeric(1))
  expect_equal(as.numeric(obj$gr(x)), numerical, tolerance = 1e-5)
})
test_that("fitting recovers synthetic median data with finite uncertainty", {
  obj <- RTMB::MakeADFun(objective, initial, silent = TRUE)
  fit <- nlminb(obj$par, obj$fn, obj$gr,
    control = list(rel.tol = 1e-10)
  )
  expect_equal(fit$convergence, 0L)
  expect_equal(unname(exp(fit$par)), c(1000, .25, .01), tolerance = 1e-5)
  expect_lt(max(abs(obj$gr(fit$par))), 1e-3)
  uncertainty <- RTMB::sdreport(obj, par.fixed = fit$par)
  expect_true(uncertainty$pdHess)
  expect_true(all(is.finite(uncertainty$cov.fixed)))
})
