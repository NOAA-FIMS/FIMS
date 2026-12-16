# From the repository root:
# Rscript inst/rtmb/development-plan/check-grant-schedule.R [results.csv]
# Pinned-source integration experiment, not a full Grant package test.
local({
  for (file in c("model_specification", "scientific_biology", "scientific_model", "inference_target", "backend_rtmb", "backend_grant_schedule")) {
    sys.source(paste0("R/", file, ".R"), environment())
  }
  revision <- "dea5216f25ff8c4650df4bd2e5b38e3e5d797e61"
  kernels <- new.env(parent = baseenv())
  definitions <- list(
    "R/step_year.R" = c("step_year", "decline", "survey_read_label", "new_state", "run_history"),
    "R/events.R" = c("event_mortality", "event_survey", "event_catch", "event_ageing", "event_recruitment"),
    "R/modules.R" = "call_module",
    "R/recruitment.R" = c("numbers_per_recruit", "beverton_holt_recruitment"),
    "R/fims_math.R" = "inv_logit",
    "R/distributions.R" = c("check_density_lengths", "lognormal_lpdf")
  )
  for (file in names(definitions)) {
    source <- system2("git", c("show", paste0(revision, ":", file)), stdout = TRUE)
    if (!is.null(attr(source, "status"))) stop("Fetch the pinned backend source first")
    found <- character()
    for (expr in parse(text = source)) {
      if (is.call(expr) && identical(expr[[1]], as.name("<-")) && is.symbol(expr[[2]]) &&
        as.character(expr[[2]]) %in% definitions[[file]]) {
        stopifnot(is.call(expr[[3]]), identical(expr[[3]][[1]], as.name("function")))
        eval(expr, kernels)
        found <- c(found, as.character(expr[[2]]))
      }
    }
    stopifnot(setequal(found, definitions[[file]]))
  }
  attr(kernels, "revision") <- revision
  # Read the reviewed committed reference; never rewrite a concurrent local edit.
  original <- system2("git", c("show", "d0b118adf66bf2b8b1bd68b85dcf04f9ff237df9:inst/model-specification/examples/reference-catch-at-age-iid.json"), stdout = TRUE)
  stopifnot(is.null(attr(original, "status")))
  spec <- jsonlite::fromJSON(paste(original, collapse = "\n"), simplifyVector = FALSE)
  schema <- "inst/model-specification/schema/model-spec-v0.1.schema.json"
  graph <- compile_scientific_model(spec, schema)
  request <- jsonlite::fromJSON("inst/inference/targets/reference-catch-at-age-marginal-likelihood.json", simplifyVector = FALSE)
  plan <- compile_inference_target(graph, request, schema)
  lowered <- .fims_lower_grant_schedule(plan, schema)
  fn <- .fims_grant_schedule_function(lowered, kernels)
  shared <- RTMB::MakeADFun(fn, plan$initial, silent = TRUE)
  reference <- RTMB::MakeADFun(.fims_rtmb_target_function(plan), plan$initial, silent = TRUE)
  results <- list()
  check <- function(case, metric, actual, expected, tolerance) {
    error <- max(abs(as.numeric(actual) - as.numeric(expected)))
    stopifnot(length(actual) == length(expected), is.finite(error), error < tolerance)
    results[[length(results) + 1L]] <<- data.frame(case = case, metric = metric, max_absolute_error = error, tolerance = tolerance)
  }
  for (case in c("equilibrium_deviations", "nonzero_deviations", "alternate_parameters")) {
    alpha <- log(c(recruitment.R0 = if (case == "alternate_parameters") 750 else 1000, survey.q = .01))
    u <- setNames(if (case == "equilibrium_deviations") rep(0, 9) else seq(-.2, .2, length.out = 9), 2001:2009)
    par <- c(alpha, u)
    expected <- evaluate_scientific_model(graph, exp(alpha), u, schema)
    check(case, "joint_nll_scientific", shared$fn(par), expected$joint_negative_log_density, 1e-8)
    report <- shared$report(par)
    for (name in c("numbers_start", "spawning_biomass", "catch_biomass", "index", "unfished_spawning_biomass")) {
      check(case, name, report[[name]], expected[[name]], 1e-8)
    }
    check(case, "factor_nll", report$factor_nll, vapply(expected$factors, `[[`, numeric(1), "negative_log_density"), 1e-9)
    check(case, "gradient_reference", shared$gr(par), reference$gr(par), 1e-7)
    check(case, "hessian_reference", shared$he(par), reference$he(par), 1e-6)
  }
  for (scenario in c("zero_f_sparse_catch", "coincident_events", "start_year_events")) {
    changed <- graph$model
    if (scenario == "zero_f_sparse_catch") {
      changed$fleet$annual_fishing_mortality[1] <- 0
      changed$observations$catch$samples <- changed$observations$catch$samples[-1]
      changed$observations$index$samples <- changed$observations$index$samples[c(1, 4, 10)]
    } else if (scenario == "coincident_events") {
      changed$timing$survey_fraction <- changed$timing$spawning_fraction
    } else {
      changed$timing$survey_fraction <- changed$timing$spawning_fraction <- 0
    }
    changed_graph <- compile_scientific_model(changed, schema)
    changed_plan <- compile_inference_target(changed_graph, request, schema)
    changed_lowering <- .fims_lower_grant_schedule(changed_plan, schema)
    obj <- RTMB::MakeADFun(.fims_grant_schedule_function(changed_lowering, kernels), changed_plan$initial, silent = TRUE)
    expected <- evaluate_scientific_model(changed_graph, exp(changed_plan$initial$alpha), changed_plan$initial$u, schema)
    check(scenario, "joint_nll_scientific", obj$fn(), expected$joint_negative_log_density, 1e-8)
    for (name in c("numbers_start", "spawning_biomass", "catch_biomass", "index")) {
      check(scenario, name, obj$report()[[name]], expected[[name]], 1e-8)
    }
  }
  marginal <- RTMB::MakeADFun(fn, plan$initial, random = "u", silent = TRUE)
  marginal_reference <- RTMB::MakeADFun(.fims_rtmb_target_function(plan), plan$initial, random = "u", silent = TRUE)
  for (obj in list(marginal, marginal_reference)) obj$env$inner.control <- list(trace = FALSE, maxit = 1000, tol = 1e-12, grad.tol = 1e-12, step.tol = 1e-12)
  check("laplace", "marginal_nll", marginal$fn(), marginal_reference$fn(), 1e-7)
  check("laplace", "gradient", marginal$gr(), marginal_reference$gr(), 1e-6)
  fit <- function(obj) stats::nlminb(obj$par, obj$fn, obj$gr, control = list(iter.max = 300, eval.max = 500, rel.tol = 1e-14, x.tol = 1e-12, sing.tol = 1e-20))
  a <- fit(marginal)
  b <- fit(marginal_reference)
  stopifnot(a$convergence == 0, b$convergence == 0)
  check("fit", "working_parameters", a$par, b$par, 1e-6)
  check("fit", "marginal_nll", a$objective, b$objective, 1e-7)
  check("fit", "outer_gradient", marginal$gr(a$par), rep(0, length(a$par)), 1e-4)
  marginal$fn(a$par)
  marginal_reference$fn(b$par)
  check("fit", "latent_modes", marginal$env$last.par.best[-seq_along(a$par)], marginal_reference$env$last.par.best[-seq_along(b$par)], 1e-6)
  covariance <- function(obj, par) solve(stats::optimHess(par, obj$fn, obj$gr))
  check("fit", "fixed_covariance", covariance(marginal, a$par), covariance(marginal_reference, b$par), 1e-6)
  # Explicit capability rejection, with source paths.
  endpoint <- spec
  endpoint$timing$spawning_fraction <- 1
  endpoint_plan <- compile_inference_target(compile_scientific_model(endpoint, schema), request, schema)
  error <- tryCatch(.fims_lower_grant_schedule(endpoint_plan, schema), error = conditionMessage)
  stopifnot(is.character(error), grepl("$.timing.spawning_fraction", error, fixed = TRUE))
  # This variant requires its declared v0.2 request/schema, and is deliberately rejected.
  estimated <- jsonlite::fromJSON("inst/model-specification/examples/reference-estimated-sd.json", simplifyVector = FALSE)
  estimated_schema <- "inst/model-specification/schema/model-spec-v0.2.schema.json"
  estimated_request <- jsonlite::fromJSON("inst/inference/targets/reference-estimated-sd-marginal-likelihood.json", simplifyVector = FALSE)
  estimated_plan <- compile_inference_target(compile_scientific_model(estimated, estimated_schema), estimated_request, estimated_schema)
  error <- tryCatch(.fims_lower_grant_schedule(estimated_plan, estimated_schema), error = conditionMessage)
  stopifnot(is.character(error), grepl("$request.free_parameters", error, fixed = TRUE))
  # No global core selection and no native registry mutation.
  stopifnot(
    !exists("event_functions", kernels, inherits = FALSE),
    identical(environment(kernels$run_history), kernels),
    identical(environment(kernels$event_recruitment), kernels)
  )
  output <- do.call(rbind, results)
  args <- commandArgs(TRUE)
  if (length(args)) utils::write.csv(output, args[[1]], row.names = FALSE)
  print(output, row.names = FALSE)
  cat("Pinned Grant kernels:", revision, "\n")
  cat("Year-step/AD integration only; native initialization, FIMSFit and supported-runtime package tests remain pending.\n")
})
