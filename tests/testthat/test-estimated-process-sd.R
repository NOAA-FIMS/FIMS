.sd_fixed_schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.1.schema.json")
.sd_fixed_request <- function() jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "reference-catch-at-age-marginal-likelihood.json"), simplifyVector = FALSE)
.sd_fixed_graph <- function() compile_scientific_model(read_model_specification(testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-catch-at-age-iid.json"), .sd_fixed_schema), .sd_fixed_schema)
.sd_fixed_plan <- function() compile_inference_target(.sd_fixed_graph(), .sd_fixed_request(), .sd_fixed_schema)
.sd_schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.2.schema.json")
.sd_example <- testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-estimated-sd.json")
.sd_case <- testthat::test_path("..", "..", "inst", "scientific-model", "reference-cases", "reference-estimated-sd-v0.2.json")
.sd_request <- testthat::test_path("..", "..", "inst", "inference", "targets", "reference-estimated-sd-marginal-likelihood.json")
.sd_plan <- function() {
  compile_inference_target(
    compile_scientific_model(read_model_specification(.sd_example, .sd_schema), .sd_schema),
    jsonlite::fromJSON(.sd_request, simplifyVector = FALSE), .sd_schema
  )
}

test_that("v0.2 makes process SD an independent positive parameter", {
  p <- .sd_plan()
  published <- jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "inference-request-v0.2.schema.json"), simplifyVector = FALSE)
  expect_equal(published[setdiff(names(published), c("$schema", "title"))], .fims_request_schema("0.2.0"))
  expect_length(p$coordinates, 3)
  expect_length(p$fixed_parameters, 2)
  expect_named(p$initial$alpha, c("recruitment.R0", "recruitment.sigma", "survey.q"))
  expect_equal(p$manifest$latent_transform, "identity")
  expect_length(p$initial$u, 59)
  expect_error(compile_scientific_model(p$graph$model, .sd_fixed_schema), "schema_version")
  bad <- p$request
  bad$request_version <- "0.1.0"
  expect_error(compile_inference_target(p$graph, bad, .sd_schema), "must match")
})

test_that("estimated-SD scientific states and factors match independent simulation", {
  p <- .sd_plan()
  reference <- jsonlite::fromJSON(.sd_case, simplifyVector = FALSE)
  parameters <- unlist(reference$evaluation_parameters[c("recruitment.R0", "recruitment.sigma", "survey.q")])
  u <- setNames(unlist(reference$evaluation_parameters$recruitment.dev), p$graph$latent_process$coordinates)
  x <- evaluate_scientific_model(p$graph, parameters, u, .sd_schema)
  close <- function(a, b) expect_true(all(abs(a - b) <= pmax(1e-9, 1e-12 * abs(b))))
  close(x$joint_negative_log_density, reference$joint_negative_log_density)
  for (i in seq_along(reference$trajectory)) {
    row <- reference$trajectory[[i]]
    close(x$numbers_start[i, ], unlist(row$numbers_start))
    close(x$spawning_biomass[i], row$spawning_biomass)
    close(x$catch_biomass[i], row$catch_biomass)
    close(x$index[i], row$index)
  }
  close(
    vapply(x$factors, function(f) f$negative_log_density, numeric(1)),
    vapply(reference$factors, function(f) f$negative_log_density, numeric(1))
  )
  skip_if_not_installed("RTMB", "1.7")
  joint <- make_rtmb_objective(p, FALSE, .sd_schema)
  point <- c(log(parameters), u)
  expect_equal(joint$fn(point), x$joint_negative_log_density, tolerance = 1e-10)
  # Sigma affects both its normal density and the recruitment bias adjustment.
  step <- 1e-5
  hi <- lo <- parameters
  hi["recruitment.sigma"] <- hi["recruitment.sigma"] * exp(step)
  lo["recruitment.sigma"] <- lo["recruitment.sigma"] * exp(-step)
  numerical <- (evaluate_scientific_model(p$graph, hi, u, .sd_schema)$joint_negative_log_density -
    evaluate_scientific_model(p$graph, lo, u, .sd_schema)$joint_negative_log_density) / (2 * step)
  expect_lt(abs(as.numeric(joint$gr(point))[2] - numerical), 1e-5)
})

test_that("varying-recruitment fit is interior and reports derived uncertainty", {
  skip_if_not_installed("RTMB", "1.7")
  p <- .sd_plan()
  f <- fit_rtmb_model(p, schema = .sd_schema)
  expect_equal(f$diagnostics$convergence, 0)
  expect_lt(f$diagnostics$max_abs_gradient, 1e-4)
  expect_lt(f$diagnostics$max_abs_inner_gradient, 1e-6)
  expect_gt(f$estimates[["recruitment.sigma"]], .1)
  expect_lt(f$estimates[["recruitment.sigma"]], 1)
  expect_equal(dim(f$covariance), c(3L, 3L))
  d <- f$derived_uncertainty$summary
  expect_equal(nrow(d), 241)
  expect_true(all(is.finite(d$standard_error) & d$standard_error > 0))
  expect_equal(diag(f$derived_uncertainty$covariance), setNames(d$standard_error^2, d$id), tolerance = 1e-10)
  # Last-year age zero is unobserved in these selectivity schedules. Its
  # recruitment uncertainty still includes the native conditional deviation.
  last <- tail(which(d$quantity == "recruitment"), 1)
  expect_gt(d$standard_error[last] / d$estimate[last], f$estimates[["recruitment.sigma"]] * .9)
})

test_that("derived covariance matches independent joint delta construction", {
  skip_if_not_installed("RTMB", "1.7")
  # Use the smaller v0.1 case for an independent finite-difference Jacobian.
  p <- .sd_fixed_plan()
  f <- fit_rtmb_model(p, schema = .sd_fixed_schema)
  obj <- make_rtmb_objective(p, FALSE, .sd_fixed_schema)
  full <- c(f$working_estimates, f$latent_modes)
  H <- obj$he(full)
  n <- length(f$working_estimates)
  ii <- n + seq_along(f$latent_modes)
  conditional <- solve(H[ii, ii])
  mode_jacobian <- -conditional %*% H[ii, seq_len(n), drop = FALSE]
  K <- rbind(diag(n), mode_jacobian)
  V <- K %*% f$working_covariance %*% t(K)
  V[ii, ii] <- V[ii, ii] + conditional
  derived <- function(point) {
    x <- evaluate_scientific_model(
      p$graph, setNames(exp(point[seq_len(n)]), names(f$estimates)),
      setNames(point[ii], names(f$latent_modes)), .sd_fixed_schema
    )
    unname(c(x$unfished_spawning_biomass, x$spawning_biomass, x$recruitment, x$catch_biomass, x$index))
  }
  J <- vapply(seq_along(full), function(i) {
    hi <- lo <- full
    hi[i] <- hi[i] + 1e-5
    lo[i] <- lo[i] - 1e-5
    (derived(hi) - derived(lo)) / 2e-5
  }, numeric(length(derived(full))))
  expected <- J %*% V %*% t(J)
  expect_equal(unname(f$derived_uncertainty$covariance), unname(expected), tolerance = 1e-7)
  # Correlations between years are retained, not just marginal SEs.
  expect_gt(abs(expected[2, 3]), 0)
})

test_that("deterministic reference flags a weak process-variance boundary", {
  skip_if_not_installed("RTMB", "1.7")
  s <- .sd_fixed_graph()$model
  s$schema_version <- "0.2.0"
  s$parameters$recruitment.sigma <- list(role = "estimated", support = "positive", initial = .3)
  r <- .sd_fixed_request()
  r$request_version <- "0.2.0"
  r$free_parameters[[3]] <- list(id = "recruitment.sigma", working_transform = "log")
  p <- compile_inference_target(compile_scientific_model(s, .sd_schema), r, .sd_schema)
  expect_error(fit_rtmb_model(p, schema = .sd_schema), "Hessian|optimization or gradient")
})
