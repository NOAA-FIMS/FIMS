.weight_schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.6.schema.json")
.weight_model <- function() read_model_specification(testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-length-weight.json"), .weight_schema)
.weight_request <- function() jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "reference-length-weight-marginal-likelihood.json"), simplifyVector = FALSE)
.weight_ref <- function() jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "scientific-model", "reference-cases", "reference-length-weight-v0.6.json"), simplifyVector = FALSE)
.weight_plan <- function(s = .weight_model(), r = .weight_request()) compile_inference_target(compile_scientific_model(s, .weight_schema), r, .weight_schema)

test_that("weight-at-reference and exponent have explicit identities, units and data", {
  p <- .weight_plan()
  expect_length(p$coordinates, 8)
  expect_equal(p$graph$parameter_roles$length_weight_alpha, "biology.weight_ref")
  expect_equal(p$graph$model$biology$length_weight$reference_length, 50)
  weight_parameter <- Filter(function(p) p$id == "biology.weight_ref", p$graph$parameters)[[1]]
  expect_equal(weight_parameter$units, "kg/fish")
  expect_length(Filter(function(f) identical(f$prediction, "biology.weight.power"), p$graph$factors), 41)
  published <- jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "inference-request-v0.6.schema.json"), simplifyVector = FALSE)
  expect_equal(published[setdiff(names(published), c("$schema", "title"))], .fims_request_schema("0.6.0"))
  expect_true(any(grepl("reference_length", scientific_model_report(p$graph, .weight_schema), fixed = TRUE)))
})

test_that("weight samples reject missing design, nonpositive values and duplicate identities", {
  s <- .weight_model()
  s$observations$length_weight <- NULL
  expect_error(normalize_model_specification(s, .weight_schema), "length_weight: required")
  s <- .weight_model()
  s$observations$length_weight$samples[[1]]$weight <- 0
  expect_error(normalize_model_specification(s, .weight_schema), "weight")
  s <- .weight_model()
  s$observations$length_weight$samples[[1]]$length <- 0
  expect_error(normalize_model_specification(s, .weight_schema), "length")
  s <- .weight_model()
  s$observations$length_weight$sd_log <- 0
  expect_error(normalize_model_specification(s, .weight_schema), "sd_log")
  s <- .weight_model()
  s$observations$length_weight$samples[[1]]$sample_id <- "catch.y1980"
  expect_error(normalize_model_specification(s, .weight_schema), "duplicate sample ID")
  s <- .weight_model()
  s$observations$length_weight$samples[[1]]$year <- 1970
  expect_error(normalize_model_specification(s, .weight_schema), "not on the year axis")
  s <- .weight_model()
  s$observations$length_weight$samples <- s$observations$length_weight$samples[1]
  expect_error(normalize_model_specification(s, .weight_schema), "two distinct lengths")
  s <- .weight_model()
  s$biology$length_weight$reference_length <- 0
  expect_error(normalize_model_specification(s, .weight_schema), "biology")
})

test_that("reference-length parameterization preserves the same physical power curve", {
  p <- .weight_plan()
  ref <- .weight_ref()
  ids <- names(p$initial$alpha)
  parameters <- vapply(ids, function(id) ref$evaluation_parameters[[id]], numeric(1))
  u <- setNames(unlist(ref$evaluation_parameters$recruitment.dev), p$graph$latent_process$coordinates)
  x <- evaluate_scientific_model(p$graph, parameters, u, .weight_schema)
  expect_equal(x$biology$weight_at_length, 1e-5 * x$biology$length_centers^3, tolerance = 1e-12)
  expect_lt(abs(x$joint_negative_log_density - ref$joint_negative_log_density), 1e-9)
  ref_nll <- setNames(vapply(ref$factors, function(f) f$negative_log_density, numeric(1)), vapply(ref$factors, function(f) f$id, character(1)))
  factors <- setNames(vapply(x$factors, function(f) f$negative_log_density, numeric(1)), vapply(x$factors, function(f) f$id, character(1)))
  expect_equal(factors, ref_nll[names(factors)], tolerance = 1e-10)
  for (f in Filter(function(f) identical(f$prediction, "biology.weight.power"), p$graph$factors)) {
    mu <- 1.25 * (f$length / 50)^3
    expected <- -stats::dlnorm(f$observed, log(mu) - f$sd_log^2 / 2, f$sd_log, log = TRUE)
    expect_equal(unname(factors[f$id]), expected, tolerance = 1e-10)
  }
  # Changing the declared reference length changes the scale's coordinate,
  # while preserving the physical curve and all normalized likelihood factors.
  s <- p$graph$model
  s$biology$length_weight$reference_length <- 40
  transformed <- parameters
  transformed["biology.weight_ref"] <- parameters[["biology.weight_ref"]] * (40 / 50)^parameters[["biology.beta"]]
  y <- evaluate_scientific_model(compile_scientific_model(s, .weight_schema), transformed, u, .weight_schema)
  expect_equal(y$joint_negative_log_density, x$joint_negative_log_density, tolerance = 1e-10)
  expect_equal(y$biology$mean_weight, x$biology$mean_weight, tolerance = 1e-12)
  skip_if_not_installed("RTMB", "1.7")
  obj <- make_rtmb_objective(p, FALSE, .weight_schema)
  for (shift in c(0, .01)) {
    alpha <- log(parameters) + shift
    numeric_fn <- function(a) evaluate_scientific_model(p$graph, setNames(exp(a), ids), u, .weight_schema)$joint_negative_log_density
    expect_equal(obj$fn(c(alpha, u)), numeric_fn(alpha), tolerance = 1e-10)
    fd <- vapply(seq_along(alpha), function(i) {
      hi <- lo <- alpha
      hi[i] <- hi[i] + 1e-5
      lo[i] <- lo[i] - 1e-5
      (numeric_fn(hi) - numeric_fn(lo)) / 2e-5
    }, numeric(1))
    expect_lt(max(abs(as.numeric(obj$gr(c(alpha, u)))[seq_along(alpha)] - fd)), 1e-4)
  }
})

test_that("weight observations identify scale and exponent and propagate covariance", {
  skip_if_not_installed("RTMB", "1.7")
  p <- .weight_plan()
  f <- fit_rtmb_model(p, schema = .weight_schema)
  expect_equal(f$diagnostics$convergence, 0)
  expect_lt(f$diagnostics$max_abs_gradient, 1e-4)
  expect_gt(f$diagnostics$marginal_hessian_rcond, 1e-10)
  expect_equal(dim(f$covariance), c(8L, 8L))
  se <- sqrt(diag(f$covariance))
  expect_lt(abs(f$estimates[["biology.weight_ref"]] - 1.25), 4 * se[["biology.weight_ref"]])
  expect_lt(abs(f$estimates[["biology.beta"]] - 3), 4 * se[["biology.beta"]])
  expect_true(all(eigen(f$covariance, symmetric = TRUE)$values > 0))
  expect_true(all(is.finite(f$derived_uncertainty$summary$standard_error)))
  expect_true(f$covariance["biology.weight_ref", "recruitment.R0"] != 0)
  s <- p$graph$model
  s$parameters$biology.weight_ref$initial <- 1.4
  s$parameters$biology.beta$initial <- 3.2
  alternate <- fit_rtmb_model(.weight_plan(s), schema = .weight_schema)
  expect_lt(max(abs(alternate$working_estimates - f$working_estimates)), 1e-6)
})
