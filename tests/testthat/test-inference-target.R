.target_schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.1.schema.json")
.target_example <- testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-catch-at-age-iid.json")
.target_request_path <- testthat::test_path("..", "..", "inst", "inference", "targets", "reference-catch-at-age-marginal-likelihood.json")
.target_request <- function() jsonlite::fromJSON(.target_request_path, simplifyVector = FALSE)
.target_graph <- function() compile_scientific_model(read_model_specification(.target_example, .target_schema), .target_schema)
.target_plan <- function() compile_inference_target(.target_graph(), .target_request(), .target_schema)

test_that("target resolves scientific coordinates and records likelihood conventions", {
  p <- .target_plan()
  expect_length(p$coordinates, 2)
  expect_length(p$fixed_parameters, 3)
  expect_named(p$initial$alpha, c("recruitment.R0", "survey.q"))
  expect_named(p$initial$u, as.character(2001:2009))
  expect_equal(unname(exp(p$initial$alpha)), c(900, .012))
  expect_identical(p$manifest$optimization_coordinate_jacobian, "none")
  expect_identical(p$manifest$latent_transform, "identity")
  expect_identical(p$manifest$density_constants, "included")
  expect_identical(p$manifest$priors, "none")
  expect_length(p$manifest$factor_ids, 29)
  expect_identical(p, .target_plan())
  req <- .target_request()
  req$free_parameters <- rev(req$free_parameters)
  expect_identical(compile_inference_target(.target_graph(), req, .target_schema), p)
  graph <- .target_graph()
  s <- graph$model
  s$observations$catch$samples[[1]]$value <- 500
  changed <- compile_inference_target(compile_scientific_model(s, .target_schema), .target_request(), .target_schema)
  expect_false(identical(p$manifest$graph_fingerprint, changed$manifest$graph_fingerprint))
})

test_that("published inference request schema matches the R contract", {
  path <- testthat::test_path("..", "..", "inst", "inference", "targets", "inference-request-v0.1.schema.json")
  published <- jsonlite::fromJSON(path, simplifyVector = FALSE)
  expect_equal(published[setdiff(names(published), c("$schema", "title"))], .fims_request_schema())
})

test_that("incompatible requests fail without silently changing the target", {
  mutations <- list(
    function(r) {
      r$target <- "joint_posterior"
      r
    },
    function(r) {
      r$include_priors <- TRUE
      r
    },
    function(r) {
      r$include_density_constants <- FALSE
      r
    },
    function(r) {
      r$optimization_coordinate_density_jacobian <- TRUE
      r
    },
    function(r) {
      r$integrate[[1]]$coordinates <- "standardized_deviations"
      r
    },
    function(r) {
      r$integrate[[1]]$process <- "unknown"
      r
    },
    function(r) {
      r$free_parameters[[2]]$id <- "recruitment.R0"
      r
    },
    function(r) {
      r$model_id <- "other"
      r
    },
    function(r) {
      r$unrecognized <- 1
      r
    }
  )
  for (mutate in mutations) expect_error(compile_inference_target(.target_graph(), mutate(.target_request()), .target_schema), "request")
})

test_that("RTMB common-point states and factors match the scientific evaluator", {
  skip_if_not_installed("RTMB", "1.7")
  p <- .target_plan()
  obj <- make_rtmb_objective(p, FALSE, .target_schema)
  for (shift in c(0, .02)) {
    alpha <- log(c(recruitment.R0 = 1000, survey.q = .01)) + shift
    u <- setNames(seq(-.1, .1, length.out = 9) * shift, 2001:2009)
    par <- c(alpha, u)
    scientific <- evaluate_scientific_model(p$graph, exp(alpha), u, .target_schema)
    expect_equal(obj$fn(par), scientific$joint_negative_log_density, tolerance = 1e-11)
    report <- obj$report(par)
    expect_equal(unname(report$numbers_start), unname(scientific$numbers_start), tolerance = 1e-11)
    expect_equal(as.numeric(report$spawning_biomass), as.numeric(scientific$spawning_biomass), tolerance = 1e-11)
    expect_equal(as.numeric(report$catch_biomass), as.numeric(scientific$catch_biomass), tolerance = 1e-11)
    expect_equal(as.numeric(report$index), as.numeric(scientific$index), tolerance = 1e-11)
    expect_equal(as.numeric(report$factor_nll), vapply(scientific$factors, function(f) f$negative_log_density, numeric(1)), tolerance = 1e-11)
    # Centered differences of the independently implemented scientific evaluator.
    numeric_fn <- function(x) {
      evaluate_scientific_model(
        p$graph,
        setNames(exp(x[1:2]), names(alpha)), setNames(x[-(1:2)], names(u)), .target_schema
      )$joint_negative_log_density
    }
    numerical <- vapply(seq_along(par), function(i) {
      hi <- lo <- par
      hi[i] <- hi[i] + 1e-5
      lo[i] <- lo[i] - 1e-5
      (numeric_fn(hi) - numeric_fn(lo)) / 2e-5
    }, numeric(1))
    expect_true(max(abs(as.numeric(obj$gr(par)) - numerical)) < 1e-5)
  }
  p$manifest$priors <- "invented"
  expect_error(make_rtmb_objective(p, FALSE, .target_schema), "compiled fields were changed")
})

test_that("Laplace value and latent mode match an independent numerical reconstruction", {
  skip_if_not_installed("RTMB", "1.7")
  p <- .target_plan()
  obj <- make_rtmb_objective(p, TRUE, .target_schema)
  alpha <- log(c(recruitment.R0 = 1000, survey.q = .01))
  value <- obj$fn(alpha)
  rtmb_mode <- obj$env$parList(par = obj$env$last.par)$u
  numeric_fn <- function(u) {
    evaluate_scientific_model(
      p$graph, exp(alpha),
      setNames(u, 2001:2009), .target_schema
    )$joint_negative_log_density
  }
  mode <- stats::nlminb(rep(0, 9), numeric_fn, control = list(rel.tol = 1e-12))
  expect_true(max(abs(as.numeric(rtmb_mode) - as.numeric(mode$par))) < 1e-5)
  H <- stats::optimHess(mode$par, numeric_fn, control = list(ndeps = rep(1e-4, 9)))
  reconstructed <- numeric_fn(mode$par) + sum(log(diag(chol(H)))) - 9 * log(2 * pi) / 2
  # Finite-difference Hessian accuracy, distinct from saved-reference tolerances.
  expect_true(abs(as.numeric(value) - reconstructed) < 1e-5)
  numerical <- vapply(1:2, function(i) {
    hi <- lo <- alpha
    hi[i] <- hi[i] + 1e-5
    lo[i] <- lo[i] - 1e-5
    (obj$fn(hi) - obj$fn(lo)) / 2e-5
  }, numeric(1))
  expect_true(max(abs(as.numeric(obj$gr(alpha)) - numerical)) < 1e-5)
  expect_identical(obj$execution_mode, "laplace_marginal_likelihood")
})

test_that("reference fit passes diagnostics and retains full marginal covariance", {
  skip_if_not_installed("RTMB", "1.7")
  p <- .target_plan()
  f <- fit_rtmb_model(p, schema = .target_schema)
  expect_equal(f$diagnostics$convergence, 0)
  expect_lt(f$diagnostics$max_abs_gradient, 1e-4)
  expect_lt(f$diagnostics$max_abs_inner_gradient, 1e-6)
  expect_true(all(eigen(f$covariance, symmetric = TRUE)$values > 0))
  expect_equal(f$covariance, outer(f$estimates, f$estimates) * f$working_covariance)
  expect_false(f$covariance[1, 2] == 0)
  expect_named(f$latent_modes, as.character(2001:2009))
  expect_named(f$report$factor_nll, p$manifest$factor_ids)
  expect_named(f$report$catch_biomass, as.character(2000:2009))
  scientific <- evaluate_scientific_model(p$graph, f$estimates, f$latent_modes, .target_schema)
  expect_equal(as.numeric(f$report$factor_nll), vapply(scientific$factors, function(x) x$negative_log_density, numeric(1)), tolerance = 1e-10)
  obj <- make_rtmb_objective(p, TRUE, .target_schema)
  expect_lt(f$objective, obj$fn(obj$par))
  expect_equal(as.numeric(obj$fn(f$working_estimates)), f$objective, tolerance = 1e-10)
  expect_error(fit_rtmb_model(p, control = list(iter.max = 0), schema = .target_schema), "optimization or gradient check failed")
})
