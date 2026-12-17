# Native input lowering for the pinned backend extension in inst/rtmb/integration.
# Internal until the merged package and complete backend suite are accepted.
.fims_grant_native_inputs <- function(lowered, backend = asNamespace("FIMS")) {
  stopifnot(inherits(lowered, "fims_grant_schedule_lowering"))
  required <- c("initialize_fims", "check_scientific_contract", "FIMSFrame", "setup_default_parameters_template", "setup_default_Growth", "setup_default_Maturity")
  if (!all(vapply(required, exists, logical(1), envir = backend, inherits = FALSE))) {
    stop("Grant native adapter requires the reviewed scientific-contract backend extension", call. = FALSE)
  }
  s <- lowered$plan$graph$model
  roles <- lowered$plan$graph$parameter_roles
  ages <- s$dimensions$ages
  years <- s$dimensions$years
  fixed <- function(role) s$parameters[[roles[[role]]]]$value
  initial <- function(role) s$parameters[[roles[[role]]]]$initial
  row <- function(module, label, value, module_type = NA_character_, fleet = NA_character_,
                  age = NA_real_, timing = NA_integer_, estimation_type = "constant",
                  distribution_type = NA_character_, distribution = NA_character_) {
    tibble::tibble(
      module_name = module, fleet = fleet, module_type = module_type,
      label = label, age = age, timing = as.integer(timing), value = value,
      estimation_type = estimation_type, distribution_type = distribution_type, distribution = distribution
    )
  }
  observations <- lapply(c("catch", "index"), function(stream) {
    x <- s$observations[[stream]]
    tibble::tibble(
      type = stream, fleet = if (stream == "catch") "fishery" else "survey",
      timing = vapply(x$samples, `[[`, numeric(1), "year"),
      observed = vapply(x$samples, `[[`, numeric(1), "value"),
      unit = if (stream == "catch") "kg" else "relative",
      fraction = if (stream == "catch") NA_real_ else s$timing$survey_fraction,
      uncertainty = sprintf("~ dlnorm_mean(mean = %s_expected, sdlog = %.17g)", stream, x$sd_log)
    )
  })
  weights <- tibble::tibble(
    type = "weight_at_age", fleet = NA_character_, age = ages,
    timing = NA_real_, observed = s$biology$weight, unit = "kg", uncertainty = NA_character_
  )
  maturity <- tibble::tibble(type = "maturity_at_age", fleet = NA_character_, age = ages,
    timing = NA_real_, observed = s$biology$maturity, unit = "proportion", uncertainty = NA_character_)
  data <- dplyr::bind_rows(observations, weights, maturity)
  frame <- backend$FIMSFrame(data)
  F <- s$fleet$annual_fishing_mortality
  if (any(F <= 0)) .fims_spec_error("$.fleet.annual_fishing_mortality", "Grant native first slice requires strictly positive prescribed F; exact zero F is not lowered")
  parameters <- dplyr::bind_rows(
    backend$setup_default_parameters_template(0),
    row("Recruitment", "log_rzero", log(initial("R0")), "BevertonHolt", estimation_type = "fixed_effects"),
    row("Recruitment", "logit_steep", log((fixed("steepness") - .2) / (1 - fixed("steepness"))), "BevertonHolt"),
    row("Recruitment", "log_devs", 0, "BevertonHolt", timing = years[-1], estimation_type = "random_effects", distribution_type = "process", distribution = "Dnorm"),
    row("Recruitment", "log_sd", log(fixed("process_sd")), "BevertonHolt", distribution_type = "process", distribution = "Dnorm"),
    backend$setup_default_Maturity(data = frame, module_type = "Empirical"),
    row("Selectivity", "fraction_at_age", s$fleet$selectivity, "Empirical", fleet = "fishery", age = ages),
    row("Selectivity", "fraction_at_age", s$observations$index$selectivity, "Empirical", fleet = "survey", age = ages),
    row("Catchability", "log_q", log(initial("catchability")), "Linear", fleet = "survey", estimation_type = "fixed_effects"),
    row("Catchability", "log_q", 0, "Linear", fleet = "fishery"),
    row("Fleet", "log_Fmort", log(F), fleet = "fishery", timing = years),
    row("Fleet", "Fmort_multiplier", 1, fleet = "fishery"),
    row("Fleet", "log_Fmort", -200, fleet = "survey", timing = years),
    row("NaturalMortality", "log_M", log(fixed("mortality")), "AgeSpecific", age = rep(ages, length(years)), timing = rep(years, each = length(ages))),
    row("InitialNumbers", "log_init_rzero_offset", 0, "UnfishedEquilibrium"),
    row("Population", "proportion_female", .5),
    row("Population", "spawning_fraction", s$timing$spawning_fraction),
    backend$setup_default_Growth(data = frame, module_type = "EWAA")
  )
  contract <- list(
    version = "0.1.0", reproductive_measure = "all_mature_biomass",
    recruitment_mean = "arithmetic", fixed_process_sd = fixed("process_sd")
  )
  list(parameters = parameters, data = frame, scientific_contract = contract, lowering = lowered)
}

.fims_initialize_grant_native <- function(inputs, backend = asNamespace("FIMS")) {
  initialized <- backend$initialize_fims(inputs$parameters, inputs$data,
    core = "schedule", scientific_contract = inputs$scientific_contract
  )
  plan <- inputs$lowering$plan
  roles <- plan$graph$parameter_roles
  table <- initialized$parameter_table
  trace <- lapply(plan$coordinates, function(coordinate) {
    native <- if (coordinate$scientific_id == roles$R0) "Recruitment.log_rzero" else "Catchability.survey.log_q"
    rows <- table[table$name == native, ]
    stopifnot(nrow(rows) == 1L)
    c(coordinate, list(backend_name = native, rtmb_name = rows$rtmb_name, rtmb_level = rows$rtmb_level))
  })
  latent <- table[table$name == "Recruitment.log_devs", ]
  latent <- latent[order(latent$timing), ]
  stopifnot(identical(as.character(latent$timing), names(plan$initial$u)))
  factor_trace <- lapply(plan$graph$factors, function(f) {
    density_label <- if (f$kind == "process") "Recruitment.log_devs" else if (f$prediction == "catch.baranov") "fishery_catch" else "survey_index"
    density_index <- which(vapply(initialized$model_data$densities, function(d) d$nll_label == density_label, logical(1)))
    stopifnot(length(density_index) == 1L)
    list(
      scientific_id = f$id, source_path = f$source_path, measure = f$measure,
      density_label = density_label, density_index = density_index,
      position = match(f$year, plan$graph$model$dimensions$years) - as.integer(f$kind == "process")
    )
  })
  native_manifest <- inputs$lowering$manifest
  native_manifest$backend_revision <- "e83663a4448e7baac252a806592de9fd415c8040"
  initialized$scientific_provenance <- list(
    manifest = native_manifest,
    native_interface = "initialize_fims / fit_fims", backend_extension = "scientific_contract_v0.1.0",
    native_coordinates = trace, native_latent_coordinates = latent, native_factors = factor_trace,
    units = plan$graph$model$units, scientific_contract = inputs$scientific_contract
  )
  initialized
}
