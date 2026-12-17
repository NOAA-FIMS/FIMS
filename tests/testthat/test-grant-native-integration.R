.native_contract_plan <- function() {
  schema <- testthat::test_path("..", "..", "inst", "model-specification", "schema", "model-spec-v0.1.schema.json")
  model <- testthat::test_path("..", "..", "inst", "model-specification", "examples", "reference-catch-at-age-iid.json")
  request <- jsonlite::fromJSON(testthat::test_path("..", "..", "inst", "inference", "targets", "reference-catch-at-age-marginal-likelihood.json"), simplifyVector = FALSE)
  plan <- compile_inference_target(compile_scientific_model(read_model_specification(model, schema), schema), request, schema)
  list(plan = plan, schema = schema)
}

#' @description The scientific contract lowers to the native Schedule model with stable parameter identities and unchanged global core selection.
test_that("scientific lowering initializes the native backend without ambient core changes", {
  x <- .native_contract_plan()
  withr::local_options(fims.core = "catch_at_age")
  input <- .fims_initialize_grant_native(.fims_grant_native_inputs(.fims_lower_grant_schedule(x$plan, x$schema)))
  expect_identical(getOption("fims.core"), "catch_at_age")
  expect_identical(input$model_data$model_type, "Schedule")
  expect_identical(vapply(input$scientific_provenance$native_coordinates, `[[`, character(1), "scientific_id"),
    c("recruitment.R0", "survey.q"))
  expect_equal(input$scientific_provenance$native_latent_coordinates$timing, 2001:2009)
  expect_length(input$scientific_provenance$native_factors, length(x$plan$graph$factors))
  expected <- evaluate_scientific_model(x$plan$graph, exp(x$plan$initial$alpha), x$plan$initial$u, x$schema)
  native <- model_predictions(input$parameters, input$model_data)
  likelihood <- model_likelihood(native$parameters, input$model_data, native)
  expect_equal(as.numeric(native$population$numbers_at_age[1:10, ]), as.numeric(expected$numbers_start), tolerance = 1e-10)
  expect_equal(native$population$unfished_spawning_biomass[1], expected$unfished_spawning_biomass, tolerance = 1e-10, ignore_attr = TRUE)
  expect_equal(likelihood$jnll, expected$joint_negative_log_density, tolerance = 1e-10, ignore_attr = TRUE)
})

#' @description Fitting the specification through native FIMSFit agrees with the independent RTMB reference target and preserves provenance.
test_that("native FIMSFit and the reference marginal fit agree", {
  x <- .native_contract_plan()
  input <- .fims_initialize_grant_native(.fims_grant_native_inputs(.fims_lower_grant_schedule(x$plan, x$schema)))
  fit <- fit_fims(input, get_sd = TRUE, number_of_loops = 1,
    control = list(iter.max = 300, eval.max = 500, rel.tol = 1e-14, x.tol = 1e-12, sing.tol = 1e-20))
  reference <- fit_rtmb_model(x$plan, schema = x$schema)
  opt <- get_opt(fit)
  slots <- vapply(input$scientific_provenance$native_coordinates, function(coordinate) {
    which(names(opt$par) == coordinate$rtmb_name)
  }, integer(1))
  expect_s4_class(fit, "FIMSFit")
  expect_equal(opt$convergence, 0)
  expect_equal(unname(opt$par[slots]), unname(reference$working_estimates), tolerance = 1e-6)
  expect_equal(as.numeric(opt$objective), reference$objective, tolerance = 1e-7)
  expect_true(get_sdreport(fit)$pdHess)
  expect_identical(get_input(fit)$scientific_provenance, input$scientific_provenance)
})
