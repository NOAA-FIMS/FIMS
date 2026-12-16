# Offline: Rscript inst/rtmb/check-ss-hybrid.R
source("inst/rtmb/biology.R")
source("inst/rtmb/population.R")
source("inst/rtmb/fleet.R")
source("inst/rtmb/catch-solver.R")
source("inst/rtmb/fims-parity.R")
source("inst/rtmb/ss-parity.R")
source("inst/rtmb/modules.R")
source("inst/rtmb/engine.R")
source("inst/rtmb/ss-trajectory.R")
library(testthat)
fixture <- readRDS("inst/rtmb/fixtures/ss-hybrid-reference.rds")
s <- fixture$spec
t <- fixture$extension$spec
actual <- ss_trajectory_predict(s, t)
expected <- fixture$extension$expected
comparison <- ss_parity_comparison(actual[names(expected)], expected)

test_that("the hybrid model and source conventions are pinned", {
  expect_identical(t$catch_solver, "ss_hybrid")
  expect_identical(t$normal_cdf, "admb_13.2")
  expect_equal(t$hybrid_iterations, 4)
  expect_null(t$annual_f)
  for (name in names(fixture$inputs)) {
    expect_identical(
      readLines(file.path("inst/rtmb/fixtures/ss3-simple", name)),
      fixture$inputs[[name]]
    )
  }
  expect_true(nzchar(fixture$provenance$normal_cdf_source))
  expect_true(nzchar(fixture$provenance$hybrid_source))
})
test_that("catch-driven F and the full trajectory match SS at unchanged report tolerance", {
  expect_equal(nrow(comparison), 21)
  for (i in seq_len(nrow(comparison))) {
    expect_true(all(is.finite(expected[[comparison$quantity[i]]])))
    expect_true(comparison$pass[i], info = paste(
      comparison$quantity[i],
      "scaled error:", comparison$max_scaled_error[i]
    ))
  }
  # Never read the reference F or spawning time series as model inputs.
  independent <- s
  independent$recruitment_spawning[] <- NA_real_
  ignored_f <- t
  ignored_f$annual_f <- rep(100, length(t$years))
  expect_equal(ss_trajectory_predict(independent, ignored_f), actual)
})
test_that("attainable catches and capped catch shortfalls remain visible", {
  expect_equal(actual$annual_f[1], 0)
  capped_years <- which(actual$annual_f > .999 * t$max_f)
  expect_equal(t$years[capped_years], c(2000L, 2001L))
  expect_true(all(actual$catch_shortfall[capped_years] > 1000))
  expect_equal(actual$catch_shortfall, t$target_catch - actual$catch_weight)
  exact_t <- t
  exact_t$catch_solver <- "bounded_root"
  exact <- ss_trajectory_predict(s, exact_t)
  expect_equal(exact$catch_weight[1:29], t$target_catch[1:29], tolerance = 1e-9)
  expect_equal(exact$annual_f[30:31], rep(t$max_f, 2))
  expect_true(all(exact$catch_shortfall[30:31] > 1000))
  expect_gt(max(abs(exact$annual_f - actual$annual_f)), .001)
})
test_that("normal-CDF and solver-mode discrepancies are detected", {
  changed <- t
  changed$normal_cdf <- "rtmb"
  other <- ss_trajectory_predict(s, changed)
  expect_false(all(ss_parity_comparison(other[names(expected)], expected)$pass))
  changed <- t
  changed$hybrid_iterations <- 2L
  other <- ss_trajectory_predict(s, changed)
  expect_false(all(ss_parity_comparison(other[names(expected)], expected)$pass))
  expect_lt(max(abs(ss_cumd_norm(seq(-6, 6, .1)) - stats::pnorm(seq(-6, 6, .1)))), 1e-7)
})
test_that("both catch-driven trajectories preserve RTMB derivatives", {
  for (mode in c("ss_hybrid", "bounded_root")) {
    objective <- function(par) {
      biology <- s
      trajectory <- t
      trajectory$catch_solver <- mode
      biology$r0 <- exp(par$log_r0)
      trajectory$sigma_r <- exp(par$log_sigma)
      trajectory$target_catch <- t$target_catch * exp(par$log_catch_scale)
      prediction <- ss_trajectory_predict(biology, trajectory)
      log(sum(prediction$spawning)) + log(sum(prediction$recruitment)) +
        log(sum(prediction$annual_f))
    }
    parameters <- list(log_r0 = log(s$r0), log_sigma = log(t$sigma_r), log_catch_scale = 0)
    obj <- RTMB::MakeADFun(objective, parameters, silent = TRUE)
    x <- obj$par
    numerical <- vapply(seq_along(x), function(i) {
      upper <- lower <- x
      upper[i] <- upper[i] + 1e-5
      lower[i] <- lower[i] - 1e-5
      (obj$fn(upper) - obj$fn(lower)) / 2e-5
    }, numeric(1))
    expect_equal(as.numeric(obj$gr(x)), numerical, tolerance = 1e-5, info = mode)
    expect_equal(obj$fn(x), objective(parameters), tolerance = 1e-10, info = mode)
  }
})
cat(
  "Compared", nrow(comparison), "catch-driven SS quantities; maximum tolerance fraction:",
  max(comparison$max_scaled_error), "\n"
)
