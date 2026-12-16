# Offline: Rscript inst/rtmb/check-ss-trajectory.R
source("inst/rtmb/biology.R")
source("inst/rtmb/population.R")
source("inst/rtmb/fleet.R")
source("inst/rtmb/fims-parity.R")
source("inst/rtmb/ss-parity.R")
source("inst/rtmb/modules.R")
source("inst/rtmb/engine.R")
source("inst/rtmb/ss-trajectory.R")
library(testthat)
fixture <- readRDS("inst/rtmb/fixtures/ss-trajectory-reference.rds")
s <- fixture$spec
t <- fixture$extension$spec
expected <- fixture$extension$expected
actual <- ss_trajectory_predict(s, t)
comparison <- ss_parity_comparison(actual, expected)

test_that("trajectory pins inputs and uses prescribed F and nonzero deviations", {
  expect_identical(fixture$provenance$release, "v3.30.26")
  expect_equal(nchar(fixture$provenance$executable_sha256), 64)
  for (name in names(fixture$inputs)) {
    expect_identical(
      readLines(file.path("inst/rtmb/fixtures/ss3-trajectory", name)),
      fixture$inputs[[name]]
    )
  }
  expect_equal(t$years, 1971:2001)
  expect_equal(t$annual_f, fixture$extension$ss_reported_f)
  expect_equal(t$deviations, fixture$extension$ss_reported_deviations)
  expect_equal(t$bias_adjustment, fixture$extension$ss_reported_bias_adjustment)
  expect_equal(sum(t$deviations), 0)
  expect_equal(sum(t$deviations != 0), 4)
})
test_that("the independent forward trajectory matches SS", {
  expect_equal(nrow(comparison), 20)
  for (name in names(expected)) expect_true(all(is.finite(expected[[name]])))
  for (i in seq_len(nrow(comparison))) {
    expect_true(comparison$pass[i], info = paste(
      comparison$quantity[i],
      "tolerance fraction:", comparison$max_scaled_error[i]
    ))
  }
  # The forward predictor must not consume reported spawning or reference N/F.
  independent <- s
  independent$recruitment_spawning[] <- NA_real_
  expect_equal(ss_trajectory_predict(independent, t), actual)
})
test_that("recruitment is same-year and bias is applied exactly once", {
  eq_b0 <- ss_parity_predict(s)$b0
  expect_equal(actual$spawning[1], eq_b0)
  expect_equal(
    actual$recruitment / actual$expected_recruitment,
    exp(t$deviations - .5 * t$sigma_r^2 * t$bias_adjustment)
  )
  expect_equal(
    actual$bias_adjusted_recruitment / actual$expected_recruitment,
    exp(-.5 * t$sigma_r^2 * t$bias_adjustment)
  )
  n <- matrix(actual$sex1_numbers_begin, nrow = length(t$years), byrow = TRUE)
  expect_equal(n[, 1], actual$recruitment * s$sex_fraction[1])
  # Current-year births survive to next year's age 1, without another lag.
  expect_equal(n[2, 2], n[1, 1] * exp(-s$m[1]))
  shifted <- c(actual$recruitment[1], head(actual$recruitment, -1))
  expect_gt(max(abs(shifted - actual$recruitment)), 100)
})
test_that("the fixture detects bias, deviation and F errors", {
  no_bias <- t
  no_bias$bias_adjustment[] <- 0
  altered <- ss_parity_comparison(ss_trajectory_predict(s, no_bias), expected)
  expect_false(altered$pass[altered$quantity == "recruitment"])
  no_deviations <- t
  no_deviations$deviations[] <- 0
  altered <- ss_parity_comparison(ss_trajectory_predict(s, no_deviations), expected)
  expect_false(altered$pass[altered$quantity == "sex1_numbers_begin"])
  wrong_f <- t
  wrong_f$annual_f <- rev(wrong_f$annual_f)
  altered <- ss_parity_comparison(ss_trajectory_predict(s, wrong_f), expected)
  expect_false(altered$pass[altered$quantity == "catch_weight"])
})
test_that("selected weights exceed unselected mean weights in this increasing fishery", {
  context <- biology_context(s$ages, s$length_edges, .5)
  for (sex in 1:2) {
    products <- biology_products(context, s$biology[[sex]])
    selected <- actual[[paste0("sex", sex, "_selected_weight")]]
    expect_true(all(selected >= products$mean_weight))
    expect_gt(max(selected - products$mean_weight), .01)
  }
  expect_equal(actual$catch_weight[1], 0)
  expect_equal(actual$catch_numbers[1], 0)
})
test_that("the full SS trajectory differentiates through abundance and recruitment", {
  objective <- function(par) {
    biology <- s
    trajectory <- t
    biology$r0 <- exp(par$log_r0)
    biology$steepness <- .2 + .8 / (1 + exp(-par$logit_h))
    trajectory$sigma_r <- exp(par$log_sigma_r)
    trajectory$annual_f <- t$annual_f * exp(par$log_f_multiplier)
    prediction <- ss_trajectory_predict(biology, trajectory)
    log(sum(prediction$catch_weight)) + log(sum(prediction$spawning)) +
      log(sum(prediction$recruitment))
  }
  parameters <- list(
    log_r0 = log(s$r0), logit_h = log((s$steepness - .2) / (1 - s$steepness)),
    log_sigma_r = log(t$sigma_r), log_f_multiplier = 0
  )
  obj <- RTMB::MakeADFun(objective, parameters, silent = TRUE)
  x <- obj$par
  numerical <- vapply(seq_along(x), function(i) {
    upper <- lower <- x
    upper[i] <- upper[i] + 1e-5
    lower[i] <- lower[i] - 1e-5
    (obj$fn(upper) - obj$fn(lower)) / 2e-5
  }, numeric(1))
  expect_equal(as.numeric(obj$gr(x)), numerical, tolerance = 1e-5)
  expect_equal(obj$fn(x), objective(parameters), tolerance = 1e-10)
})
cat(
  "Compared", nrow(comparison), "trajectory quantities over", length(t$years),
  "years; maximum tolerance fraction:", max(comparison$max_scaled_error), "\n"
)
