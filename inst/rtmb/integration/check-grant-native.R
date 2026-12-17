# Run from repository root with the isolated runtime on R_LIBS:
# Rscript inst/rtmb/integration/check-grant-native.R SOURCE_DIRECTORY OUTPUT.csv
# SOURCE_DIRECTORY is produced by prepare-grant-native.py.
local({
  args <- commandArgs(TRUE)
  if (length(args) != 2L) stop("Expected prepared backend source directory and output CSV")
  source_dir <- normalizePath(args[[1]], mustWork = TRUE)
  revision <- "dea5216f25ff8c4650df4bd2e5b38e3e5d797e61"
  marker <- file.path(source_dir, "SCIENTIFIC_INTEGRATION_BASE")
  if (file.exists(marker)) {
    stopifnot(identical(readLines(marker), revision))
  } else {
    # A merged integration worktree contains the pinned backend as an ancestor.
    status <- system2("git", c("-C", shQuote(source_dir), "merge-base", "--is-ancestor", revision, "HEAD"))
    stopifnot(status == 0L)
  }
  stopifnot(utils::packageVersion("RTMB") >= "1.9", utils::packageVersion("rlang") >= "1.2.0")
  pkgload::load_all(source_dir, quiet = TRUE)
  backend <- asNamespace("FIMS")
  for (f in c("model_specification", "scientific_biology", "scientific_model", "inference_target", "backend_rtmb", "backend_grant_schedule", "backend_grant_native")) {
    sys.source(paste0("R/", f, ".R"), environment())
  }
  original <- system2("git", c("show", "d0b118adf66bf2b8b1bd68b85dcf04f9ff237df9:inst/model-specification/examples/reference-catch-at-age-iid.json"), stdout = TRUE)
  stopifnot(is.null(attr(original, "status")))
  spec <- jsonlite::fromJSON(paste(original, collapse = "\n"), simplifyVector = FALSE)
  schema <- "inst/model-specification/schema/model-spec-v0.1.schema.json"
  graph <- compile_scientific_model(spec, schema)
  request <- jsonlite::fromJSON("inst/inference/targets/reference-catch-at-age-marginal-likelihood.json", simplifyVector = FALSE)
  plan <- compile_inference_target(graph, request, schema)
  lowered <- .fims_lower_grant_schedule(plan, schema)
  inputs <- .fims_grant_native_inputs(lowered, backend)
  old_core <- getOption("fims.core")
  initialized <- .fims_initialize_grant_native(inputs, backend)
  stopifnot(identical(old_core, getOption("fims.core")))
  provenance <- initialized$scientific_provenance
  results <- list()
  check <- function(case, metric, actual, expected, tolerance) {
    stopifnot(length(actual) == length(expected), length(actual) > 0)
    error <- max(abs(as.numeric(actual) - as.numeric(expected)))
    if (!is.finite(error) || error >= tolerance) stop(case, ": ", metric, " discrepancy ", error)
    results[[length(results) + 1L]] <<- data.frame(case = case, metric = metric, max_absolute_error = error, tolerance = tolerance)
  }
  joint <- RTMB::MakeADFun(function(parameters) backend$fims_model(parameters, initialized$model_data),
    initialized$parameters,
    map = initialized$map, silent = TRUE
  )
  reference <- RTMB::MakeADFun(.fims_rtmb_target_function(plan), plan$initial, silent = TRUE)
  slot <- function(name, level) {
    found <- which(names(joint$par) == name)
    stopifnot(length(found) >= level)
    found[level]
  }
  slots <- c(
    vapply(provenance$native_coordinates, function(x) slot(x$rtmb_name, x$rtmb_level), integer(1)),
    vapply(seq_len(nrow(provenance$native_latent_coordinates)), function(i) {
      x <- provenance$native_latent_coordinates[i, ]
      slot(x$rtmb_name, x$rtmb_level)
    }, integer(1))
  )
  stopifnot(length(joint$par) == 11L, !anyDuplicated(slots))
  for (case in c("zero_deviations", "nonzero_deviations", "alternate_parameters")) {
    alpha <- log(c(recruitment.R0 = if (case == "alternate_parameters") 750 else 1000, survey.q = .01))
    u <- setNames(if (case == "zero_deviations") rep(0, 9) else seq(-.2, .2, length.out = 9), 2001:2009)
    canonical <- c(alpha, u)
    par <- joint$par
    par[slots] <- canonical
    expected <- evaluate_scientific_model(graph, exp(alpha), u, schema)
    check(case, "joint_nll_scientific", joint$fn(par), expected$joint_negative_log_density, 1e-8)
    check(case, "gradient_reference", joint$gr(par)[slots], reference$gr(canonical), 1e-7)
    check(case, "hessian_reference", joint$he(par)[slots, slots], reference$he(canonical), 1e-6)
    native_parameters <- initialized$parameters
    for (j in seq_along(provenance$native_coordinates)) {
      x <- provenance$native_coordinates[[j]]
      native_parameters[[x$rtmb_name]][x$rtmb_level] <- alpha[j]
    }
    latent <- provenance$native_latent_coordinates
    for (j in seq_len(nrow(latent))) native_parameters[[latent$rtmb_name[j]]][latent$rtmb_level[j]] <- u[j]
    model <- backend$model_predictions(native_parameters, initialized$model_data)
    likelihood <- backend$model_likelihood(model$parameters, initialized$model_data, model)
    check(case, "numbers_start", model$population$numbers_at_age[1:10, ], expected$numbers_start, 1e-8)
    check(case, "spawning_biomass", model$population$spawning_biomass[1:10], expected$spawning_biomass, 1e-8)
    check(case, "B0", model$population$unfished_spawning_biomass[1], expected$unfished_spawning_biomass, 1e-8)
    check(case, "catch_biomass", model$fleets$fishery$catch_expected, expected$catch_biomass, 1e-8)
    check(case, "index", model$fleets$survey$index_expected, expected$index, 1e-8)
    process_density <- Filter(function(d) d$distribution_type == "process", initialized$model_data$densities)[[1]]
    process_inputs <- backend$density_inputs(process_density, model$parameters, model, initialized$model_data)
    process_factors <- expected$factors[vapply(graph$factors, function(f) f$kind == "process", logical(1))]
    check(
      case, "process_factors", -backend$evaluate_density(process_density, process_inputs),
      vapply(process_factors, `[[`, numeric(1), "negative_log_density"), 1e-9
    )
    observation_factors <- expected$factors[vapply(graph$factors, function(f) f$kind == "observation", logical(1))]
    check(
      case, "observation_factors", -likelihood$observation_lpdf,
      vapply(observation_factors, `[[`, numeric(1), "negative_log_density"), 1e-9
    )
  }
  # Exercise the production fitter, fit class, sdreport and report assembly.
  fit <- backend$fit_fims(initialized,
    get_sd = TRUE, number_of_loops = 1,
    control = list(iter.max = 300, eval.max = 500, rel.tol = 1e-14, x.tol = 1e-12, sing.tol = 1e-20)
  )
  stopifnot(methods::is(fit, "FIMSFit"))
  native_obj <- backend$get_obj(fit)
  native_opt <- backend$get_opt(fit)
  marginal_reference <- RTMB::MakeADFun(.fims_rtmb_target_function(plan), plan$initial, random = "u", silent = TRUE)
  marginal_reference$env$inner.control <- list(trace = FALSE, maxit = 1000, tol = 1e-12, grad.tol = 1e-12, step.tol = 1e-12)
  ref_fit <- stats::nlminb(marginal_reference$par, marginal_reference$fn, marginal_reference$gr,
    control = list(iter.max = 300, eval.max = 500, rel.tol = 1e-14, x.tol = 1e-12, sing.tol = 1e-20)
  )
  stopifnot(native_opt$convergence == 0, ref_fit$convergence == 0)
  outer_slots <- vapply(provenance$native_coordinates, function(x) which(names(native_opt$par) == x$rtmb_name), integer(1))
  check("fit", "working_parameters", native_opt$par[outer_slots], ref_fit$par, 1e-5)
  check("fit", "marginal_nll", native_opt$objective, ref_fit$objective, 1e-7)
  check("fit", "outer_gradient", native_obj$gr(native_opt$par), rep(0, 2), 1e-4)
  native_sd <- backend$get_sdreport(fit)
  reference_sd <- RTMB::sdreport(marginal_reference, par.fixed = ref_fit$par)
  stopifnot(isTRUE(native_sd$pdHess))
  check("fit", "fixed_covariance", native_sd$cov.fixed[outer_slots, outer_slots], reference_sd$cov.fixed, 1e-5)
  check("fit", "latent_modes", native_sd$par.random, reference_sd$par.random, 1e-5)
  native_summary <- summary(native_sd, "report")
  reference_summary <- summary(reference_sd, "report")
  check(
    "fit", "B0_estimate_and_SE", native_summary[which(rownames(native_summary) == "unfished_spawning_biomass")[1], ],
    reference_summary[which(rownames(reference_summary) == "unfished_spawning_biomass")[1], ], 1e-5
  )
  stopifnot(identical(backend$get_input(fit)$scientific_provenance, initialized$scientific_provenance))
  saved_fit <- tempfile("fims-grant-fit-", fileext = ".rds")
  saveRDS(fit, saved_fit)
  restored <- readRDS(saved_fit)
  unlink(saved_fit)
  rebuilt <- backend$get_obj(restored)
  check("lifecycle", "rebuilt_marginal_nll", rebuilt$fn(backend$get_opt(restored)$par), native_opt$objective, 1e-7)
  sparse_spec <- graph$model
  sparse_spec$observations$index$samples <- sparse_spec$observations$index$samples[c(1, 4, 10)]
  sparse_graph <- compile_scientific_model(sparse_spec, schema)
  sparse_plan <- compile_inference_target(sparse_graph, request, schema)
  sparse_inputs <- .fims_grant_native_inputs(.fims_lower_grant_schedule(sparse_plan, schema), backend)
  sparse_initialized <- .fims_initialize_grant_native(sparse_inputs, backend)
  sparse_model <- backend$model_predictions(sparse_initialized$parameters, sparse_initialized$model_data)
  sparse_likelihood <- backend$model_likelihood(sparse_model$parameters, sparse_initialized$model_data, sparse_model)
  sparse_reference <- evaluate_scientific_model(sparse_graph, exp(sparse_plan$initial$alpha), sparse_plan$initial$u, schema)
  check("sparse_index", "joint_nll_scientific", sparse_likelihood$jnll, sparse_reference$joint_negative_log_density, 1e-8)
  zero_spec <- graph$model
  zero_spec$fleet$annual_fishing_mortality[1] <- 0
  zero_spec$observations$catch$samples <- zero_spec$observations$catch$samples[-1]
  zero_plan <- compile_inference_target(compile_scientific_model(zero_spec, schema), request, schema)
  error <- tryCatch(.fims_grant_native_inputs(.fims_lower_grant_schedule(zero_plan, schema), backend), error = conditionMessage)
  stopifnot(is.character(error), grepl("$.fleet.annual_fishing_mortality", error, fixed = TRUE))
  # Native contract failures, without changing global core state.
  bad <- inputs
  bad$scientific_contract$fixed_process_sd <- .4
  error <- tryCatch(.fims_initialize_grant_native(bad, backend), error = conditionMessage)
  stopifnot(is.character(error), grepl("process SD", error), identical(old_core, getOption("fims.core")))
  bad <- inputs
  bad$parameters$value[bad$parameters$module_name == "Selectivity"] <- 1.1
  error <- tryCatch(.fims_initialize_grant_native(bad, backend), error = conditionMessage)
  stopifnot(is.character(error), grepl("constant fractions", error))
  output <- do.call(rbind, results)
  utils::write.csv(output, args[[2]], row.names = FALSE)
  print(output, row.names = FALSE)
  cat(
    "Runtime:", R.version.string, "RTMB", as.character(utils::packageVersion("RTMB")),
    "TMB", as.character(utils::packageVersion("TMB")), "rlang", as.character(utils::packageVersion("rlang")), "\n"
  )
  cat("Pinned base:", revision, "plus reviewed native patch\n")
})
