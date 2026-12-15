.growth_schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.4.schema.json")
.growth_model <- function() read_model_specification(testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-growth-length-data.json"), .growth_schema)
.growth_request <- function() jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "reference-growth-length-data-marginal-likelihood.json"), simplifyVector = FALSE)
.growth_ref <- function() jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "scientific-model", "reference-cases", "reference-growth-length-data-v0.4.json"), simplifyVector = FALSE)
.growth_plan <- function(s = .growth_model()) compile_inference_target(compile_scientific_model(s, .growth_schema), .growth_request(), .growth_schema)

test_that("length-at-age data declare sampling, counts and stable factor identities", {
  p <- .growth_plan()
  published <- jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "inference-request-v0.4.schema.json"), simplifyVector = FALSE)
  expect_equal(published[setdiff(names(published), c("$schema", "title"))], .fims_request_schema("0.4.0"))
  expect_length(p$coordinates, 5)
  expect_named(p$initial$alpha, c("biology.k", "biology.linf", "recruitment.R0", "recruitment.sigma", "survey.q"))
  expect_equal(p$manifest$biology_evaluation, "parameter_dependent_on_tape")
  expect_equal(p$graph$biology_products_at, "initial_estimated_coefficients")
  factors <- Filter(function(f) f$distribution == "multinomial", p$graph$factors)
  expect_length(factors, 11)
  expect_true(all(vapply(factors, function(f) sum(f$counts) == 200, logical(1))))
  expect_true(all(vapply(factors, function(f) f$constants == "included", logical(1))))
  expect_true(any(grepl("counting measure", scientific_model_report(p$graph, .growth_schema), fixed = TRUE)))
  expect_error(scientific_biology_products(p$graph, .growth_schema), "supply the named positive")
  b <- scientific_biology_products(p$graph, .growth_schema, parameters = c(biology.k = .2, biology.linf = 80))
  expect_equal(unname(b$mean_length), unlist(.growth_ref()$biology_products$mean_length), tolerance = 1e-12)
})

test_that("invalid length counts and insufficient age coverage fail at user paths", {
  s <- .growth_model()
  s$observations$length_at_age$samples[[1]]$counts[1] <- .5
  expect_error(normalize_model_specification(s, .growth_schema), "counts\\[1\\]")
  s <- .growth_model()
  s$observations$length_at_age$samples[[1]]$counts[1] <- -1
  expect_error(normalize_model_specification(s, .growth_schema), "counts\\[1\\]")
  s <- .growth_model()
  s$observations$length_at_age$samples[[1]]$counts <- rep(0, 20)
  expect_error(normalize_model_specification(s, .growth_schema), "positive total count")
  s <- .growth_model()
  s$observations$length_at_age$samples[[1]]$counts <- rep(1, 19)
  expect_error(normalize_model_specification(s, .growth_schema), "must match length bins")
  s <- .growth_model()
  s$observations$length_at_age$samples[[1]]$age <- 11
  expect_error(normalize_model_specification(s, .growth_schema), "not on the age axis")
  s <- .growth_model()
  s$observations$length_at_age$samples[[1]]$sample_id <- "catch.y1980"
  expect_error(normalize_model_specification(s, .growth_schema), "duplicate sample ID")
  s <- .growth_model()
  s$observations$length_at_age$samples <- s$observations$length_at_age$samples[1]
  expect_error(normalize_model_specification(s, .growth_schema), "at least two sampled ages")
  s <- .growth_model()
  s$parameters$biology.cv <- list(role = "estimated", support = "positive", initial = .1)
  expect_error(normalize_model_specification(s, .growth_schema), "biological coefficients must be fixed")
})

test_that("growth and composition target matches independent reference and numerical gradients", {
  p <- .growth_plan()
  ref <- .growth_ref()
  ids <- names(p$initial$alpha)
  parameters <- vapply(ids, function(id) ref$evaluation_parameters[[id]], numeric(1))
  u <- setNames(unlist(ref$evaluation_parameters$recruitment.dev), p$graph$latent_process$coordinates)
  x <- evaluate_scientific_model(p$graph, parameters, u, .growth_schema)
  expect_lt(abs(x$joint_negative_log_density - ref$joint_negative_log_density), 1e-9)
  reference_factors <- setNames(vapply(ref$factors, function(f) f$negative_log_density, numeric(1)), vapply(ref$factors, function(f) f$id, character(1)))
  factors <- setNames(vapply(x$factors, function(f) f$negative_log_density, numeric(1)), vapply(x$factors, function(f) f$id, character(1)))
  expect_equal(factors, reference_factors[names(factors)], tolerance = 1e-10)
  skip_if_not_installed("RTMB", "1.7")
  obj <- make_rtmb_objective(p, FALSE, .growth_schema)
  for (shift in c(0, .01)) {
    alpha <- log(parameters) + shift
    point <- c(alpha, u)
    numeric_fn <- function(a) evaluate_scientific_model(p$graph, setNames(exp(a), ids), u, .growth_schema)$joint_negative_log_density
    expect_equal(obj$fn(point), numeric_fn(alpha), tolerance = 1e-10)
    fd <- vapply(seq_along(alpha), function(i) {
      hi <- lo <- alpha
      hi[i] <- hi[i] + 1e-5
      lo[i] <- lo[i] - 1e-5
      (numeric_fn(hi) - numeric_fn(lo)) / 2e-5
    }, numeric(1))
    expect_lt(max(abs(as.numeric(obj$gr(point))[seq_along(alpha)] - fd)), 5e-5)
  }
  # A parameter-dependent cache would leave these reports at starting values.
  report <- obj$report(c(log(parameters), u))
  expect_equal(as.numeric(report$mean_length_at_age), unlist(ref$biology_products$mean_length), tolerance = 1e-12)
  for (f in Filter(function(f) f$distribution == "multinomial", p$graph$factors)) {
    expected <- -stats::dmultinom(f$counts, prob = x$biology$probability_length[match(f$age, p$graph$axes$age), ], log = TRUE)
    expect_equal(unname(factors[f$id]), expected, tolerance = 1e-10)
  }
})

test_that("AD growth mean has the analytic k derivative despite expm1 regression", {
  skip_if_not_installed("RTMB", "1.7")
  p <- .growth_plan()
  s <- p$graph$model
  ids <- names(p$initial$alpha)
  fn <- function(par) sum(.fims_rtmb_biology(s, exp(par$alpha), ids)$mean_length)
  obj <- RTMB::MakeADFun(fn, list(alpha = p$initial$alpha), silent = TRUE)
  offsets <- s$dimensions$ages + s$biology$evaluation_fraction - s$parameters[[s$biology$growth$t0]]$value
  k <- exp(p$initial$alpha[["biology.k"]])
  linf <- exp(p$initial$alpha[["biology.linf"]])
  expected <- linf * k * sum(offsets * exp(-k * offsets))
  expect_equal(as.numeric(obj$gr(obj$par))[match("biology.k", ids)], expected, tolerance = 1e-12)
})

test_that("growth fit is locally identified from multiple starts and propagates uncertainty", {
  skip_if_not_installed("RTMB", "1.7")
  p <- .growth_plan()
  f <- fit_rtmb_model(p, schema = .growth_schema)
  expect_equal(f$diagnostics$convergence, 0)
  expect_lt(f$diagnostics$max_abs_gradient, 1e-4)
  expect_gt(f$diagnostics$marginal_hessian_rcond, 1e-10)
  expect_equal(dim(f$covariance), c(5L, 5L))
  expect_true(all(eigen(f$covariance, symmetric = TRUE)$values > 0))
  expect_gt(abs(stats::cov2cor(f$covariance)["biology.k", "biology.linf"]), .5)
  se <- sqrt(diag(f$covariance))
  expect_lt(abs(f$estimates[["biology.linf"]] - 80), 4 * se[["biology.linf"]])
  expect_lt(abs(f$estimates[["biology.k"]] - .2), 4 * se[["biology.k"]])
  s <- p$graph$model
  s$parameters$biology.linf$initial <- 85
  s$parameters$biology.k$initial <- .16
  alternate <- fit_rtmb_model(.growth_plan(s), schema = .growth_schema)
  expect_lt(max(abs(alternate$working_estimates - f$working_estimates)), 1e-6)
  expect_true(all(is.finite(f$derived_uncertainty$summary$standard_error)))
  expect_equal(nrow(f$derived_uncertainty$summary), 241)
})
