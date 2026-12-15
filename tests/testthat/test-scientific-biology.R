.vb_schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.3.schema.json")
.vb_model <- function() read_model_specification(testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-vb-biology.json"), .vb_schema)
.vb_reference <- function() jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "scientific-model", "reference-cases", "reference-vb-biology-v0.3.json"), simplifyVector = FALSE)
.vb_plan <- function() {
  compile_inference_target(
    compile_scientific_model(.vb_model(), .vb_schema),
    jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "reference-vb-biology-marginal-likelihood.json"), simplifyVector = FALSE), .vb_schema
  )
}

test_that("fixed VB biological graph has explicit coefficients, axes and equations", {
  g <- compile_scientific_model(.vb_model(), .vb_schema)
  published <- jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "inference-request-v0.3.schema.json"), simplifyVector = FALSE)
  expect_equal(published[setdiff(names(published), c("$schema", "title"))], .fims_request_schema("0.3.0"))
  expect_length(g$parameters, 13)
  expect_length(g$equations, 13)
  expect_length(g$axes$length, 20)
  expect_true(all(unlist(lapply(g$equations, function(e) e$output_axes)) %in% names(g$axes)))
  expect_true(all(vapply(g$equations, function(e) length(g$equation_source_paths[[e$id]]) > 0, logical(1))))
  expect_equal(g$symbol_bindings$reproductive, "biology_products.reproductive_output")
  expect_equal(g$parameter_roles$growth_t0, "biology.t0")
  expect_equal(.vb_plan()$initial$alpha, c(recruitment.R0 = log(900), recruitment.sigma = log(.3), survey.q = log(.012)))
  expect_true(any(grepl("biology.integrate.products", scientific_model_report(g, .vb_schema), fixed = TRUE)))
})

test_that("length probabilities and joint biological products match independent Python", {
  g <- compile_scientific_model(.vb_model(), .vb_schema)
  b <- scientific_biology_products(g, .vb_schema)
  ref <- .vb_reference()$biology_products
  for (key in setdiff(names(ref), "probability_length")) {
    expect_equal(unname(b[[key]]), unlist(ref[[key]]), tolerance = 1e-12)
  }
  probability <- do.call(rbind, lapply(ref$probability_length, unlist))
  expect_equal(unname(b$probability_length), unname(probability), tolerance = 1e-12)
  expect_equal(unname(rowSums(b$probability_length)), rep(1, 11), tolerance = 1e-14)
  expect_true(all(b$probability_length >= 0))
  expect_true(all(diff(b$mean_length) > 0))
  # Folding tails is not truncating and renormalizing a normal distribution.
  mean <- b$mean_length[11]
  sd <- b$sd_length[11]
  expect_equal(unname(b$probability_length[11, 20]), stats::pnorm(95, mean, sd, lower.tail = FALSE), tolerance = 1e-12)
  # Maturity and weight are correlated at length; this difference matters.
  expect_gt(max(abs(b$reproductive_output - b$mean_weight * b$mature_fraction)), .01)
})

test_that("new biological coefficients and bin geometry are validated", {
  s <- .vb_model()
  s$parameters$biology.cv$value <- 0
  expect_error(normalize_model_specification(s, .vb_schema), "biology.growth.cv")
  s <- .vb_model()
  s$parameters$biology.t0$value <- .5
  expect_error(normalize_model_specification(s, .vb_schema), "first biological evaluation age")
  s <- .vb_model()
  s$biology$length_edges[3] <- s$biology$length_edges[2]
  expect_error(normalize_model_specification(s, .vb_schema), "strictly increasing")
  s <- .vb_model()
  s$parameters$biology.k <- list(role = "estimated", support = "positive", initial = .2)
  expect_error(normalize_model_specification(s, .vb_schema), "biological coefficients must be fixed")
  s <- .vb_model()
  s$biology$growth$linf <- "unknown"
  expect_error(normalize_model_specification(s, .vb_schema), "unknown parameter ID")
  s <- .vb_model()
  s$biology$tail_policy <- "truncate"
  expect_error(normalize_model_specification(s, .vb_schema), "biology")
  # Changing a biology coefficient invalidates cached products/graph metadata.
  g <- compile_scientific_model(.vb_model(), .vb_schema)
  g$model$parameters$biology.linf$value <- 85
  expect_error(scientific_biology_products(g, .vb_schema), "compiled fields were changed")
})

test_that("VB states, densities and gradients retain the scientific target", {
  p <- .vb_plan()
  ref <- .vb_reference()
  parameters <- unlist(ref$evaluation_parameters[c("recruitment.R0", "recruitment.sigma", "survey.q")])
  u <- setNames(unlist(ref$evaluation_parameters$recruitment.dev), p$graph$latent_process$coordinates)
  x <- evaluate_scientific_model(p$graph, parameters, u, .vb_schema)
  close <- function(a, b) expect_true(all(abs(a - b) <= pmax(1e-9, 1e-12 * abs(b))))
  close(x$joint_negative_log_density, ref$joint_negative_log_density)
  for (i in seq_along(ref$trajectory)) {
    row <- ref$trajectory[[i]]
    close(x$numbers_start[i, ], unlist(row$numbers_start))
    close(x$spawning_biomass[i], row$spawning_biomass)
    close(x$catch_biomass[i], row$catch_biomass)
    close(x$index[i], row$index)
  }
  close(vapply(x$factors, function(f) f$negative_log_density, numeric(1)), vapply(ref$factors, function(f) f$negative_log_density, numeric(1)))
  skip_if_not_installed("RTMB", "1.7")
  obj <- make_rtmb_objective(p, FALSE, .vb_schema)
  point <- c(log(parameters), u)
  expect_equal(obj$fn(point), x$joint_negative_log_density, tolerance = 1e-10)
  report <- obj$report(point)
  expect_equal(unname(report$probability_length), unname(p$graph$biology_products$probability_length), tolerance = 1e-12)
  for (i in 1:3) {
    hi <- lo <- parameters
    hi[i] <- hi[i] * exp(1e-5)
    lo[i] <- lo[i] * exp(-1e-5)
    fd <- (evaluate_scientific_model(p$graph, hi, u, .vb_schema)$joint_negative_log_density - evaluate_scientific_model(p$graph, lo, u, .vb_schema)$joint_negative_log_density) / 2e-5
    expect_lt(abs(as.numeric(obj$gr(point))[i] - fd), 1e-5)
  }
})

test_that("VB biological products flow through fitting and derived uncertainty", {
  skip_if_not_installed("RTMB", "1.7")
  f <- fit_rtmb_model(.vb_plan(), schema = .vb_schema)
  expect_equal(f$diagnostics$convergence, 0)
  expect_lt(f$diagnostics$max_abs_gradient, 1e-4)
  expect_gt(f$estimates[["recruitment.sigma"]], .1)
  expect_length(f$latent_modes, 59)
  expect_equal(nrow(f$derived_uncertainty$summary), 241)
  expect_true(all(is.finite(f$derived_uncertainty$summary$standard_error)))
})
