.cv_schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.5.schema.json")
.cv_model <- function() read_model_specification(testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-length-cv.json"), .cv_schema)
.cv_request <- function() jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "reference-length-cv-marginal-likelihood.json"), simplifyVector = FALSE)
.cv_reference <- function() jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "scientific-model", "reference-cases", "reference-length-cv-v0.5.json"), simplifyVector = FALSE)
.cv_plan <- function(s = .cv_model(), r = .cv_request()) compile_inference_target(compile_scientific_model(s, .cv_schema), r, .cv_schema)

test_that("v0.5 exposes independent positive length CV without changing the data", {
  p <- .cv_plan()
  expect_length(p$coordinates, 6)
  expect_named(p$initial$alpha, c("biology.cv", "biology.k", "biology.linf", "recruitment.R0", "recruitment.sigma", "survey.q"))
  expect_equal(exp(p$initial$alpha[["biology.cv"]]), .12)
  expect_equal(p$manifest$latent_transform, "identity")
  old <- jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-growth-length-data.json"), simplifyVector = FALSE)
  expect_equal(p$graph$model$observations, normalize_model_specification(old, testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.4.schema.json"))$observations)
  published <- jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "inference-request-v0.5.schema.json"), simplifyVector = FALSE)
  expect_equal(published[setdiff(names(published), c("$schema", "title"))], .fims_request_schema("0.5.0"))
  s <- .cv_model()
  s$parameters$biology.cv$initial <- 0
  expect_error(normalize_model_specification(s, .cv_schema), "parameters.biology.cv")
  s <- .cv_model()
  s$schema_version <- "0.4.0"
  expect_error(normalize_model_specification(s, testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.4.schema.json")), "biological coefficients must be fixed")
})

test_that("CV changes distribution width and joint products at supplied coordinates", {
  p <- .cv_plan()
  g <- p$graph
  narrow <- scientific_biology_products(g, .cv_schema, parameters = c(biology.cv = .08, biology.k = .2, biology.linf = 80))
  wide <- scientific_biology_products(g, .cv_schema, parameters = c(biology.cv = .12, biology.k = .2, biology.linf = 80))
  expect_equal(wide$mean_length, narrow$mean_length)
  expect_equal(wide$sd_length, 1.5 * narrow$sd_length)
  expect_true(any(abs(wide$mean_weight - narrow$mean_weight) > .001))
  expect_true(any(abs(wide$reproductive_output - narrow$reproductive_output) > .001))
  expect_equal(unname(rowSums(wide$probability_length)), rep(1, 11), tolerance = 1e-14)
})

test_that("joint density and all biological gradients agree independently", {
  p <- .cv_plan()
  reference <- .cv_reference()
  ids <- names(p$initial$alpha)
  parameters <- vapply(ids, function(id) reference$evaluation_parameters[[id]], numeric(1))
  u <- setNames(unlist(reference$evaluation_parameters$recruitment.dev), p$graph$latent_process$coordinates)
  x <- evaluate_scientific_model(p$graph, parameters, u, .cv_schema)
  expect_lt(abs(x$joint_negative_log_density - reference$joint_negative_log_density), 1e-9)
  expect_equal(as.numeric(x$biology$sd_length), unlist(reference$biology_products$sd_length), tolerance = 1e-12)
  ref_factors <- setNames(vapply(reference$factors, function(f) f$negative_log_density, numeric(1)), vapply(reference$factors, function(f) f$id, character(1)))
  factors <- setNames(vapply(x$factors, function(f) f$negative_log_density, numeric(1)), vapply(x$factors, function(f) f$id, character(1)))
  expect_equal(factors, ref_factors[names(factors)], tolerance = 1e-10)
  skip_if_not_installed("RTMB", "1.7")
  obj <- make_rtmb_objective(p, FALSE, .cv_schema)
  for (shift in c(0, .01)) {
    alpha <- log(parameters) + shift
    numeric_fn <- function(a) evaluate_scientific_model(p$graph, setNames(exp(a), ids), u, .cv_schema)$joint_negative_log_density
    expect_equal(obj$fn(c(alpha, u)), numeric_fn(alpha), tolerance = 1e-10)
    finite_difference <- vapply(seq_along(alpha), function(i) {
      hi <- lo <- alpha
      hi[i] <- hi[i] + 1e-5
      lo[i] <- lo[i] - 1e-5
      (numeric_fn(hi) - numeric_fn(lo)) / 2e-5
    }, numeric(1))
    expect_lt(max(abs(as.numeric(obj$gr(c(alpha, u)))[seq_along(alpha)] - finite_difference)), 5e-5)
  }
})

test_that("CV fit is interior and uncertainty includes its covariance", {
  skip_if_not_installed("RTMB", "1.7")
  p <- .cv_plan()
  f <- fit_rtmb_model(p, schema = .cv_schema)
  expect_equal(f$diagnostics$convergence, 0)
  expect_lt(f$diagnostics$max_abs_gradient, 1e-4)
  expect_gt(f$diagnostics$marginal_hessian_rcond, 1e-10)
  expect_equal(dim(f$covariance), c(6L, 6L))
  se <- sqrt(diag(f$covariance))
  expect_lt(abs(f$estimates[["biology.cv"]] - .1), 4 * se[["biology.cv"]])
  expect_true(all(eigen(f$covariance, symmetric = TRUE)$values > 0))
  expect_true(any(f$covariance["biology.cv", setdiff(names(f$estimates), "biology.cv")] != 0))
  expect_true(all(is.finite(f$derived_uncertainty$summary$standard_error)))
  # A fixed-CV fit is nested in the six-coordinate likelihood, with no Jacobian.
  s <- p$graph$model
  s$parameters$biology.cv <- list(role = "fixed", value = .1)
  r <- .cv_request()
  r$free_parameters <- Filter(function(p) p$id != "biology.cv", r$free_parameters)
  fixed <- fit_rtmb_model(.cv_plan(s, r), schema = .cv_schema)
  expect_lte(f$objective, fixed$objective + 1e-8)
  s <- .cv_model()
  s$parameters$biology.cv$initial <- .08
  s$parameters$biology.k$initial <- .16
  s$parameters$biology.linf$initial <- 85
  alternate <- fit_rtmb_model(.cv_plan(s), schema = .cv_schema)
  expect_lt(max(abs(alternate$working_estimates - f$working_estimates)), 1e-6)
})
