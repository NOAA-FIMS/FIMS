# Run from repository root:
# Rscript inst/inference/check-rtmb-cpp.R [output.csv]
# Requires RTMB >= 1.7, TMB, a C++ toolchain, and no loaded FIMS package.
# Compiles only a temporary copy of the independent fixture; no baseline changes.
run_reference_comparison <- function() {
  # Homebrew clang may need SDKROOT even when R's own SDK banner is blank.
  # Resolve it for this process only, preserving the caller's environment.
  old_sdk <- Sys.getenv("SDKROOT", unset = NA_character_)
  if (Sys.info()[["sysname"]] == "Darwin" && is.na(old_sdk)) {
    sdk <- tryCatch(system2("xcrun", "--show-sdk-path", stdout = TRUE, stderr = FALSE),
      error = function(e) character()
    )
    if (length(sdk) == 1L && dir.exists(sdk)) Sys.setenv(SDKROOT = sdk)
  }
  on.exit(if (is.na(old_sdk)) Sys.unsetenv("SDKROOT") else Sys.setenv(SDKROOT = old_sdk), add = TRUE)
  cpp_objects <- list()
  for (file in c("model_specification", "scientific_biology", "scientific_model", "inference_target", "backend_rtmb")) {
    sys.source(paste0("R/", file, ".R"), envir = environment())
  }
  args <- commandArgs(trailingOnly = TRUE)
  maturity <- "--maturity" %in% args
  length_weight <- "--length-weight" %in% args || maturity
  length_cv <- "--length-cv" %in% args || length_weight
  growth_data <- "--growth-data" %in% args || length_cv
  vb <- "--vb-biology" %in% args || growth_data
  estimated <- "--estimated-sd" %in% args
  if (vb && estimated) stop("choose one reference case")
  args <- setdiff(args, c("--estimated-sd", "--vb-biology", "--growth-data", "--length-cv", "--length-weight", "--maturity"))
  if (length(args) > 1L) stop("usage: Rscript inst/inference/check-rtmb-cpp.R [--estimated-sd] [output.csv]")
  version <- if (maturity) "0.7" else if (length_weight) "0.6" else if (length_cv) "0.5" else if (growth_data) "0.4" else if (vb) "0.3" else if (estimated) "0.2" else "0.1"
  stem <- if (maturity) "reference-maturity" else if (length_weight) "reference-length-weight" else if (length_cv) "reference-length-cv" else if (growth_data) "reference-growth-length-data" else if (vb) "reference-vb-biology" else if (estimated) "reference-estimated-sd" else "reference-catch-at-age"
  schema <- paste0("inst/model-specification/schema/model-spec-v", version, ".schema.json")
  graph <- compile_scientific_model(read_model_specification(
    if (maturity) "inst/model-specification/examples/reference-maturity.json" else if (length_weight) "inst/model-specification/examples/reference-length-weight.json" else if (length_cv) "inst/model-specification/examples/reference-length-cv.json" else if (growth_data) "inst/model-specification/examples/reference-growth-length-data.json" else if (vb) "inst/model-specification/examples/reference-vb-biology.json" else if (estimated) "inst/model-specification/examples/reference-estimated-sd.json" else "inst/model-specification/examples/reference-catch-at-age-iid.json", schema
  ), schema)
  request <- jsonlite::fromJSON(paste0("inst/inference/targets/", stem, "-marginal-likelihood.json"), simplifyVector = FALSE)
  plan <- compile_inference_target(graph, request, schema)
  folder <- tempfile("fims-cpp-reference-")
  dir.create(folder)
  file.copy("tests/testthat/fixtures/model-architecture/inference/reference_target.cpp", folder)
  oldwd <- getwd()
  dll <- file.path(folder, "reference_target")
  on.exit(
    {
      setwd(oldwd)
      for (obj in cpp_objects) try(TMB::FreeADFun(obj), silent = TRUE)
      invisible(gc())
      if (file.exists(TMB::dynlib(dll))) try(dyn.unload(TMB::dynlib(dll)), silent = TRUE)
      unlink(folder, recursive = TRUE)
    },
    add = TRUE
  )
  setwd(folder)
  TMB::compile("reference_target.cpp", flags = "-O0 -g0", framework = "CppAD")
  setwd(oldwd)
  dyn.load(TMB::dynlib(dll))
  s <- graph$model
  role <- graph$parameter_roles
  free_ids <- names(plan$initial$alpha)
  nalpha <- length(free_ids)
  saved <- jsonlite::fromJSON(paste0("inst/scientific-model/reference-cases/", stem, "-v", version, ".json"), simplifyVector = FALSE)
  common_alpha <- log(vapply(free_ids, function(id) saved$evaluation_parameters[[id]], numeric(1)))
  common_u <- unlist(saved$evaluation_parameters$recruitment.dev)
  factors <- graph$factors
  bio_refs <- if (vb) c(s$biology$growth, s$biology$length_weight[c("alpha", "beta")], s$biology$maturity) else list()
  data <- list(
    age = s$dimensions$ages,
    biological_mode = as.integer(vb),
    biological_parameters = if (vb) vapply(bio_refs, function(id) if (s$parameters[[id]]$role == "fixed") s$parameters[[id]]$value else 0, numeric(1)) else rep(0, 8),
    biological_slots = if (vb) vapply(bio_refs, function(id) if (id %in% free_ids) match(id, free_ids) - 1L else -1L, integer(1)) else rep(-1L, 8),
    length_edges = if (vb) s$biology$length_edges else numeric(),
    biological_fraction = if (vb) s$biology$evaluation_fraction else 0,
    weight_reference_length = if (is.null(s$biology$length_weight$reference_length)) 1 else s$biology$length_weight$reference_length,
    weight = if (vb) rep(0, length(s$dimensions$ages)) else s$biology$weight,
    maturity = if (vb) rep(0, length(s$dimensions$ages)) else s$biology$maturity,
    selection = s$fleet$selectivity, survey_selection = s$observations$index$selectivity,
    annual_f = s$fleet$annual_fishing_mortality,
    mortality = s$parameters[[role$mortality]]$value, steepness = s$parameters[[role$steepness]]$value,
    process_sd = if (role$process_sd %in% free_ids) 0 else s$parameters[[role$process_sd]]$value,
    spawn_fraction = s$timing$spawning_fraction, survey_fraction = s$timing$survey_fraction,
    r0_slot = match(role$R0, free_ids) - 1L, q_slot = match(role$catchability, free_ids) - 1L,
    sigma_slot = if (role$process_sd %in% free_ids) match(role$process_sd, free_ids) - 1L else -1L,
    factor_kind = vapply(factors, function(f) if (f$kind == "process") 2L else if (f$distribution == "binomial") 5L else if (f$distribution == "multinomial") 3L else if (f$prediction == "biology.weight.power") 4L else if (f$prediction == "catch.baranov") 0L else 1L, integer(1)),
    factor_year = vapply(factors, function(f) match(f$year, s$dimensions$years) - 1L, integer(1)),
    observed = vapply(factors, function(f) if (f$kind == "process" || f$distribution == "multinomial") 0 else f$observed, numeric(1)),
    sd_log = vapply(factors, function(f) if (f$kind == "process" || f$distribution %in% c("multinomial", "binomial")) 0 else f$sd_log, numeric(1))
  )
  data$factor_length <- vapply(factors, function(f) if (f$distribution == "binomial" || identical(f$prediction, "biology.weight.power")) f$length else 0, numeric(1))
  data$factor_trials <- vapply(factors, function(f) if (f$distribution == "binomial") f$examined else 0, numeric(1))
  data$factor_age <- vapply(factors, function(f) if (f$distribution == "multinomial") match(f$age, s$dimensions$ages) - 1L else 0L, integer(1))
  nl <- if (vb) length(s$biology$length_edges) - 1L else 0L
  data$length_counts <- matrix(0, length(factors), nl)
  for (i in seq_along(factors)) if (factors[[i]]$distribution == "multinomial") data$length_counts[i, ] <- factors[[i]]$counts
  cpp <- function(marginal) {
    obj <- TMB::MakeADFun(data, plan$initial,
      DLL = "reference_target",
      random = if (marginal) "u" else NULL, silent = TRUE
    )
    if (marginal) do.call(TMB::newtonOption, c(list(obj = obj), plan$manifest$numerical_profile$inner_newton))
    cpp_objects[[length(cpp_objects) + 1L]] <<- obj
    obj
  }
  checks <- list()
  compare <- function(label, actual, expected, atol = 1e-7, rtol = 1e-8) {
    actual <- as.numeric(actual)
    expected <- as.numeric(expected)
    stopifnot(length(actual) == length(expected), all(is.finite(c(actual, expected))))
    error <- abs(actual - expected)
    passed <- all(error <= atol + rtol * abs(expected))
    checks[[length(checks) + 1L]] <<- data.frame(
      check = label, n = length(actual),
      max_absolute_error = max(error), absolute_tolerance = atol, relative_tolerance = rtol, passed = passed
    )
    if (!passed) stop("Comparison failed: ", label)
  }
  joints <- list(RTMB = make_rtmb_objective(plan, FALSE, schema), CppAD = cpp(FALSE))
  for (k in 0:2) {
    par <- c(common_alpha + k * .02, common_u + seq(-.1, .1, length.out = length(common_u)) * k)
    reference <- evaluate_scientific_model(
      graph, setNames(exp(par[seq_len(nalpha)]), free_ids),
      setNames(par[-seq_len(nalpha)], graph$latent_process$coordinates), schema
    )
    compare(paste0("joint.nll.scientific.", k), joints$CppAD$fn(par), reference$joint_negative_log_density, 1e-9, 1e-12)
    compare(paste0("joint.nll.", k), joints$CppAD$fn(par), joints$RTMB$fn(par))
    compare(paste0("joint.gradient.", k), joints$CppAD$gr(par), joints$RTMB$gr(par))
    compare(paste0("joint.hessian.", k), joints$CppAD$he(par), joints$RTMB$he(par))
    reports <- lapply(joints, function(o) o$report(par))
    for (name in names(reports$RTMB)) compare(paste0("joint.report.", name, ".", k), reports$CppAD[[name]], reports$RTMB[[name]])
  }
  marginal <- list(RTMB = make_rtmb_objective(plan, TRUE, schema), CppAD = cpp(TRUE))
  for (k in 0:2) {
    point <- common_alpha + k * .02
    values <- lapply(marginal, function(o) o$fn(point))
    compare(paste0("marginal.nll.", k), values$CppAD, values$RTMB)
    compare(paste0("marginal.gradient.", k), marginal$CppAD$gr(point), marginal$RTMB$gr(point))
    modes <- lapply(marginal, function(o) {
      o$fn(point)
      o$env$parList(par = o$env$last.par)$u
    })
    compare(paste0("marginal.latent_modes.", k), modes$CppAD, modes$RTMB)
  }
  fits <- lapply(marginal, function(o) stats::nlminb(o$par, o$fn, o$gr, control = plan$manifest$numerical_profile$nlminb))
  for (name in names(fits)) {
    compare(paste0("fit.convergence.", name), fits[[name]]$convergence, 0, 0, 0)
    stopifnot(max(abs(marginal[[name]]$gr(fits[[name]]$par))) < 1e-4)
  }
  compare("fit.working_parameters", fits$CppAD$par, fits$RTMB$par, 1e-6, 1e-8)
  compare("fit.scientific_parameters", exp(fits$CppAD$par), exp(fits$RTMB$par), 1e-5, 1e-7)
  compare("fit.objective", fits$CppAD$objective, fits$RTMB$objective)
  # Compare curvature at a common fitted point to avoid differences from stopping.
  point <- fits$RTMB$par
  hessians <- lapply(marginal, function(o) stats::optimHess(point, o$fn, o$gr))
  covariances <- lapply(hessians, function(H) chol2inv(chol(H)))
  compare("fit.marginal_hessian", hessians$CppAD, hessians$RTMB, 1e-6, 1e-6)
  compare("fit.working_covariance", covariances$CppAD, covariances$RTMB, 1e-8, 1e-6)
  compare(
    "fit.scientific_covariance", outer(exp(point), exp(point)) * covariances$CppAD,
    outer(exp(point), exp(point)) * covariances$RTMB, 1e-6, 1e-6
  )
  modes <- lapply(marginal, function(o) {
    o$fn(point)
    o$env$parList(par = o$env$last.par)$u
  })
  compare("fit.common_point_latent_modes", modes$CppAD, modes$RTMB)
  for (name in names(joints)) {
    full <- c(point, modes[[name]])
    H <- joints[[name]]$he(full)
    ii <- nalpha + seq_len(length(modes[[name]]))
    stopifnot(max(abs(as.numeric(joints[[name]]$gr(full))[ii])) < 1e-6)
    reconstructed <- joints[[name]]$fn(full) + sum(log(diag(chol(H[ii, ii, drop = FALSE])))) - length(ii) * log(2 * pi) / 2
    compare(paste0("fit.laplace_reconstruction.", name), marginal[[name]]$fn(point), reconstructed)
  }
  sd <- lapply(names(marginal), function(name) {
    obj <- marginal[[name]]
    if (name == "RTMB") {
      RTMB::sdreport(obj, par.fixed = point, hessian.fixed = hessians[[name]])
    } else {
      TMB::sdreport(obj, par.fixed = point, hessian.fixed = hessians[[name]])
    }
  })
  compare("fit.derived_values", sd[[2]]$value, sd[[1]]$value)
  compare("fit.derived_standard_errors", sd[[2]]$sd, sd[[1]]$sd, 1e-6, 1e-6)
  compare("fit.derived_covariance", sd[[2]]$cov, sd[[1]]$cov, 1e-5, 1e-6)
  result <- do.call(rbind, checks)
  if (length(args) == 1L) utils::write.csv(result, args[[1]], row.names = FALSE)
  cat(
    nrow(result), "matched scientific-model checks passed; RTMB", as.character(utils::packageVersion("RTMB")),
    "/ TMB", as.character(utils::packageVersion("TMB")), "C++ framework CppAD\n"
  )
  print(exp(fits$RTMB$par))
  print(result[c(1, 4, nrow(result) - 3L, nrow(result)), ], row.names = FALSE)
  invisible(result)
}
run_reference_comparison()
