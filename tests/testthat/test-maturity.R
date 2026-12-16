.mat_schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.7.schema.json")
.mat_model <- function() read_model_specification(testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-maturity.json"), .mat_schema)
.mat_request <- function() jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "reference-maturity-marginal-likelihood.json"), simplifyVector = FALSE)
.mat_reference <- function() jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "scientific-model", "reference-cases", "reference-maturity-v0.7.json"), simplifyVector = FALSE)
.mat_plan <- function(s = .mat_model()) compile_inference_target(compile_scientific_model(s, .mat_schema), .mat_request(), .mat_schema)

test_that("maturity samples and scientific coordinates are explicit", {
  p <- .mat_plan()
  expect_true(any(grepl("reference-maturity-v0.7.md", scientific_model_report(p$graph, .mat_schema), fixed = TRUE)))
  expect_length(p$coordinates, 10)
  expect_equal(p$graph$parameter_roles$maturity_l50, "biology.l50")
  expect_equal(p$graph$parameter_roles$maturity_slope, "biology.slope")
  factors <- Filter(function(f) f$distribution == "binomial", p$graph$factors)
  expect_length(factors, 11)
  expect_equal(sum(vapply(factors, function(f) f$examined, numeric(1))), 660)
  expect_true(all(vapply(factors, function(f) f$constants == "included", logical(1))))
  expect_true(any(grepl("examined", scientific_model_report(p$graph, .mat_schema), fixed = TRUE)))
  published <- jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "inference-request-v0.7.schema.json"), simplifyVector = FALSE)
  expect_equal(published[setdiff(names(published), c("$schema", "title"))], .fims_request_schema("0.7.0"))
})

test_that("maturity validates counts, classification, identities and design coverage", {
  s <- .mat_model()
  s$observations$maturity$samples[[1]]$mature <- 61
  expect_error(normalize_model_specification(s, .mat_schema), "cannot exceed examined")
  s <- .mat_model()
  s$observations$maturity$samples[[1]]$mature <- .5
  expect_error(normalize_model_specification(s, .mat_schema), "mature")
  s <- .mat_model()
  s$observations$maturity$samples[[1]]$examined <- 0
  expect_error(normalize_model_specification(s, .mat_schema), "examined")
  s <- .mat_model()
  s$observations$maturity$samples[[1]]$length <- 0
  expect_error(normalize_model_specification(s, .mat_schema), "length")
  s <- .mat_model()
  s$observations$maturity$samples[[1]]$sample_id <- "catch.y1980"
  expect_error(normalize_model_specification(s, .mat_schema), "duplicate sample ID")
  s <- .mat_model()
  s$observations$maturity$samples[[1]]$year <- 1970
  expect_error(normalize_model_specification(s, .mat_schema), "not on the year axis")
  s <- .mat_model()
  s$observations$maturity$classification <- "unknown_error"
  expect_error(normalize_model_specification(s, .mat_schema), "classification")
  s <- .mat_model()
  s$observations$maturity$samples <- s$observations$maturity$samples[1]
  expect_error(normalize_model_specification(s, .mat_schema), "two distinct lengths")
  s <- .mat_model()
  s$observations$maturity$samples <- lapply(s$observations$maturity$samples, function(x) {
    x$mature <- x$examined
    x
  })
  expect_error(normalize_model_specification(s, .mat_schema), "both mature and immature")
  s$parameters$biology.l50 <- list(role = "fixed", value = 40)
  s$parameters$biology.slope <- list(role = "fixed", value = .2)
  expect_true(validate_model_specification(s, .mat_schema))
})

test_that("binomial constants and endpoint counts are stable on logits", {
  for (eta in c(-5, 0, 5)) {
    for (y in c(0, 30, 60)) {
      expect_equal(.fims_binomial_logit_nll(y, 60, eta), -stats::dbinom(y, 60, stats::plogis(eta), log = TRUE), tolerance = 1e-12)
    }
  }
  skip_if_not_installed("RTMB", "1.7")
  for (eta in c(-1000, 1000)) {
    for (y in c(0, 30, 60)) {
      fn <- function(p) -RTMB::dbinom_robust(y, 60, p$eta, log = TRUE)
      obj <- RTMB::MakeADFun(fn, list(eta = eta), silent = TRUE)
      expect_equal(obj$fn(eta), .fims_binomial_logit_nll(y, 60, eta), tolerance = 1e-12)
      expect_equal(as.numeric(obj$gr(eta)), 60 * stats::plogis(eta) - y, tolerance = 1e-12)
    }
  }
})

test_that("maturity joint factors and all ten gradients agree independently", {
  p <- .mat_plan()
  ref <- .mat_reference()
  ids <- names(p$initial$alpha)
  parameters <- vapply(ids, function(id) ref$evaluation_parameters[[id]], numeric(1))
  u <- setNames(unlist(ref$evaluation_parameters$recruitment.dev), p$graph$latent_process$coordinates)
  x <- evaluate_scientific_model(p$graph, parameters, u, .mat_schema)
  expect_lt(abs(x$joint_negative_log_density - ref$joint_negative_log_density), 1e-9)
  factors <- setNames(vapply(x$factors, function(f) f$negative_log_density, numeric(1)), vapply(x$factors, function(f) f$id, character(1)))
  ref_nll <- setNames(vapply(ref$factors, function(f) f$negative_log_density, numeric(1)), vapply(ref$factors, function(f) f$id, character(1)))
  expect_equal(factors, ref_nll[names(factors)], tolerance = 1e-10)
  for (f in Filter(function(f) f$distribution == "binomial", p$graph$factors)) {
    probability <- stats::plogis(.2 * (f$length - 40))
    expect_equal(unname(factors[f$id]), -stats::dbinom(f$observed, f$examined, probability, log = TRUE), tolerance = 1e-12)
  }
  skip_if_not_installed("RTMB", "1.7")
  obj <- make_rtmb_objective(p, FALSE, .mat_schema)
  for (shift in c(0, .01)) {
    alpha <- log(parameters) + shift
    numeric_fn <- function(a) evaluate_scientific_model(p$graph, setNames(exp(a), ids), u, .mat_schema)$joint_negative_log_density
    expect_equal(obj$fn(c(alpha, u)), numeric_fn(alpha), tolerance = 1e-10)
    fd <- vapply(seq_along(alpha), function(i) {
      hi <- lo <- alpha
      hi[i] <- hi[i] + 1e-5
      lo[i] <- lo[i] - 1e-5
      (numeric_fn(hi) - numeric_fn(lo)) / 2e-5
    }, numeric(1))
    expect_lt(max(abs(as.numeric(obj$gr(c(alpha, u)))[seq_along(alpha)] - fd)), 1e-4)
  }
  alternative <- parameters
  alternative["biology.l50"] <- 42
  changed <- evaluate_scientific_model(p$graph, alternative, u, .mat_schema)
  expect_equal(changed$biology$mean_weight, x$biology$mean_weight)
  expect_true(any(abs(changed$biology$reproductive_output - x$biology$reproductive_output) > .01))
  expect_false(isTRUE(all.equal(changed$spawning_biomass, x$spawning_biomass)))
})

test_that("maturity is locally identified and full uncertainty includes its covariance", {
  skip_if_not_installed("RTMB", "1.7")
  p <- .mat_plan()
  f <- fit_rtmb_model(p, schema = .mat_schema)
  expect_equal(f$diagnostics$convergence, 0)
  expect_lt(f$diagnostics$max_abs_gradient, 1e-4)
  expect_gt(f$diagnostics$marginal_hessian_rcond, 1e-10)
  expect_equal(dim(f$covariance), c(10L, 10L))
  se <- sqrt(diag(f$covariance))
  expect_lt(abs(f$estimates[["biology.l50"]] - 40), 4 * se[["biology.l50"]])
  expect_lt(abs(f$estimates[["biology.slope"]] - .2), 4 * se[["biology.slope"]])
  expect_true(all(eigen(f$covariance, symmetric = TRUE)$values > 0))
  expect_true(all(is.finite(f$derived_uncertainty$summary$standard_error)))
  expect_true(any(f$covariance["biology.l50", setdiff(names(f$estimates), "biology.l50")] != 0))
  s <- p$graph$model
  s$parameters$biology.l50$initial <- 44
  s$parameters$biology.slope$initial <- .25
  alternate <- fit_rtmb_model(.mat_plan(s), schema = .mat_schema)
  expect_lt(max(abs(alternate$working_estimates - f$working_estimates)), 1e-6)
})


test_that("maturity can be estimated with all other biological coefficients fixed", {
  skip_if_not_installed("RTMB", "1.7")
  s <- .mat_model()
  ref <- .mat_reference()
  for (id in c("biology.beta", "biology.cv", "biology.k", "biology.linf", "biology.weight_ref")) s$parameters[[id]] <- list(role = "fixed", value = ref$evaluation_parameters[[id]])
  r <- .mat_request()
  r$free_parameters <- Filter(function(p) s$parameters[[p$id]]$role == "estimated", r$free_parameters)
  p <- compile_inference_target(compile_scientific_model(s, .mat_schema), r, .mat_schema)
  expect_length(p$coordinates, 5)
  obj <- make_rtmb_objective(p, FALSE, .mat_schema)
  ids <- names(p$initial$alpha)
  alpha <- p$initial$alpha
  u <- p$initial$u
  numeric_fn <- function(a) evaluate_scientific_model(p$graph, setNames(exp(a), ids), u, .mat_schema)$joint_negative_log_density
  expect_equal(obj$fn(c(alpha, u)), numeric_fn(alpha), tolerance = 1e-10)
  fd <- vapply(seq_along(alpha), function(i) {
    hi <- lo <- alpha
    hi[i] <- hi[i] + 1e-5
    lo[i] <- lo[i] - 1e-5
    (numeric_fn(hi) - numeric_fn(lo)) / 2e-5
  }, numeric(1))
  expect_lt(max(abs(as.numeric(obj$gr(c(alpha, u)))[seq_along(alpha)] - fd)), 1e-4)
  fit <- fit_rtmb_model(p, schema = .mat_schema)
  expect_equal(fit$diagnostics$convergence, 0)
})
