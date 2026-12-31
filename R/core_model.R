# The objective function
#
# fims_model() is what RTMB tapes. It puts the parameters into module groups,
# calls the model's predictions (schedule_model(), looked up in
# model_functions), adds the negative log-likelihood of priors, processes and
# data, and reports.

#' Joint negative log-likelihood of a FIMS model
#'
#' @param parameters The flat RTMB parameter list ("module.fleet.label").
#' @param model_data The `model_data` element of initialize_fims().
#' @return The joint negative log-likelihood.
#' @noRd
fims_model <- function(parameters, model_data) {
  model <- model_predictions(parameters, model_data)
  likelihood <- model_likelihood(model[["parameters"]], model_data, model)
  report_model(model_data, model, likelihood)
  likelihood[["jnll"]]
}

#' Everything the model predicts from a set of parameter values
#'
#' Used by fims_model() (with RTMB AD values), and by get_estimates() and
#' simulate_fims() (with ordinary numbers).
#'
#' @inheritParams fims_model
#' @return A list with the flat `parameters` (split parameters put back
#'   together) and the model's predictions (`biology`, `population` and
#'   `fleets`).
#' @noRd
model_predictions <- function(parameters, model_data) {
  parameters <- assemble_split_parameters(
    parameters, model_data[["split_parameters"]]
  ) |>
    derive_parameters(model_data) |>
    natural_parameters(model_data)
  # Prior, process and likelihood parameters are read by their densities,
  # by flat name, so they have no path and are not passed to the modules.
  # Nor are the working values of transformed parameters, as the forms read
  # natural values.
  module_parameters <- group_parameters(
    parameters, model_data[["module_parameter_paths"]]
  )
  predictions <- model_functions[[model_data[["model_type"]]]](
    module_parameters, model_data
  )
  c(list(parameters = parameters), predictions)
}

# Model types, by `model_type` in the model data, the type given to
# FIMSFrame(). Both run the year step of a schedule of events
# (R/core_schedule_step_year.R). An age-structured model counts fish by age,
# and a length-structured model by population length bin. The function is
# looked up when called, as R/core_schedule_step_year.R is loaded after this
# file.
model_functions <- list(
  AgeStructured = function(module_parameters, model_data) {
    schedule_model(module_parameters, model_data)
  },
  LengthStructured = function(module_parameters, model_data) {
    schedule_model(module_parameters, model_data)
  }
)

# The population's bins in each model type: the column that names a bin in
# data, parameter, and get_estimates() rows, the event that moves fish
# between bins at the year boundary (R/core_schedule_events.R), and whether
# a fish's bin value grows within the year. Fish age by 1 year at the
# boundary, and their age at time t of the year is the age plus t, which
# maturity and transitions read. In a length-structured model fish grow at
# the boundary, by the growth matrix of their category and year, and keep
# their bin until then. `curve_dimensions` are the bins a fleet's
# selectivity or retention curve can read, named by the `dimension` of its
# rows (check_dimension_rows()). An age-structured model reads a curve by
# length through the length at age of growth (R/core_length_curves.R). A
# length-structured model has no ages.
model_bins <- list(
  AgeStructured = list(
    column = "age", boundary_event = "ageing", grows_within_year = TRUE,
    curve_dimensions = c("age", "length")
  ),
  LengthStructured = list(
    column = "length", boundary_event = "growth", grows_within_year = FALSE,
    curve_dimensions = "length"
  )
)

# The quantities each model type makes, by name, so initialize_fims() can
# find a density's names before the model runs (resolve_densities()). Every
# fleet is declared with the same names, but makes only the ones its data
# need, such as length compositions only with length bins.
# test-density-registry.R checks these names against what the model makes.
age_structured_quantities <- list(
  # log_predicted_numbers_at_age, the mean of the states of numbers at age,
  # only with states. Spawning output is what recruitment reads (fecundity
  # in place of weight).
  population = c(
    "numbers_at_age", "unfished_numbers_at_age", "expected_recruitment",
    "log_expected_recruitment", "spawning_biomass", "biomass",
    "unfished_biomass", "unfished_spawning_biomass",
    "spawning_biomass_ratio", "log_predicted_numbers_at_age",
    "spawning_output"
  ),
  fleet = c(
    "catch_numbers_at_age", "catch_weight_at_age", "index_numbers_at_age",
    "index_weight_at_age", "catch_numbers", "catch_weight",
    "index_numbers", "index_weight", "catch_expected", "index_expected",
    "log_catch_expected", "log_index_expected",
    # retention_quantities(), for a fleet with retention
    "catch_retained_numbers_at_age", "catch_retained_weight_at_age",
    "catch_discarded_numbers_at_age", "catch_discarded_weight_at_age",
    "catch_discarded_dead_numbers_at_age",
    "catch_discarded_dead_weight_at_age",
    "catch_retained_numbers", "catch_retained_weight",
    "catch_discarded_numbers", "catch_discarded_weight",
    "catch_discarded_dead_numbers", "catch_discarded_dead_weight",
    # retained_and_discarded_expected(), for a fleet with retained or
    # discarded catch data
    "catch_retained_expected", "log_catch_retained_expected",
    "catch_discarded_expected", "log_catch_discarded_expected",
    "catch_retained_proportion_expected",
    "catch_discarded_proportion_expected",
    "agecomp_expected",
    "agecomp_proportion", "age_to_length_conversion_derived",
    # For a fleet whose selectivity is by length (fleet_length_curves())
    "age_to_length_conversion_selected",
    "lengthcomp_expected",
    "lengthcomp_proportion", "catch_numbers_at_length",
    "index_numbers_at_length", "conditional_age_at_length_proportion",
    # retained_and_discarded_compositions(), for a fleet with compositions
    # of its retained or discarded catch
    "agecomp_retained_expected", "agecomp_retained_proportion",
    "lengthcomp_retained_expected", "lengthcomp_retained_proportion",
    "conditional_age_at_length_retained_proportion",
    "agecomp_discarded_expected", "agecomp_discarded_proportion",
    "lengthcomp_discarded_expected", "lengthcomp_discarded_proportion",
    "conditional_age_at_length_discarded_proportion"
  )
)

#' Quantities of the year step, by name, as a length-structured model makes
#' them
#'
#' A length-structured model makes the quantities of an age-structured one
#' by length bin, so a name ending in `_at_age` ends in `_at_length`. It
#' leaves out the age compositions, ages at length, the age-to-length keys,
#' the states of numbers at age, and the catch and index at a fleet's own
#' length bins: its catch at length is at the population bins, and its
#' length compositions are at the fleet's bins.
#'
#' @param quantities A named list or vector.
#' @return `quantities` with the names of a length-structured model.
#' @noRd
by_length_bin <- function(quantities) {
  not_made <- grepl(
    "^agecomp_|^conditional_age_at_length_", names(quantities)
  ) |
    names(quantities) %in% c(
      "age_to_length_conversion_derived", "age_to_length_conversion_selected",
      "log_predicted_numbers_at_age", "catch_numbers_at_length",
      "index_numbers_at_length"
    )
  kept <- quantities[!not_made]
  names(kept) <- sub("_at_age$", "_at_length", names(kept))
  kept
}

# A length-structured model makes the same quantities by length bin.
model_quantities <- list(
  AgeStructured = age_structured_quantities,
  LengthStructured = lapply(age_structured_quantities, function(names) {
    names(by_length_bin(stats::setNames(names, names)))
  })
)

# The population quantities by year, with 1 value per model year and 1 more
# for the start of the year after the last. A data set with 1 value per year
# is compared with their model years (resolve_densities()).
# test-density-registry.R checks their lengths against what the model makes.
population_quantities_by_year <- c(
  "expected_recruitment", "spawning_biomass", "biomass", "unfished_biomass",
  "unfished_spawning_biomass", "spawning_biomass_ratio", "spawning_output"
)
# The population quantities by year and age: [year, age] matrices with the
# same rows, 1 per model year and 1 more for the year after the last. A
# penalty on 1 of them reads its values at a year and age
# (quantity_prior_density()).
# test-density-registry.R checks their shapes against what the model makes.
population_quantities_by_year_age <- c(
  "numbers_at_age", "unfished_numbers_at_age"
)

# Likelihood -----------------------------------------------------------------

#' The values a density scores, its expected values and its own parameters
#'
#' Each source is read by the kind, name and positions initialize_fims()
#' found for it (resolve_densities()). What is read is set at setup, never by
#' parameter values or lengths, so the tape does not branch on an estimate.
#'
#' @param density 1 entry of `model_data$densities`.
#' @param parameters The flat parameter list.
#' @param model Output of model_predictions(), or NULL when the density reads
#'   no model quantity.
#' @param model_data The `model_data` element of initialize_fims(), or NULL
#'   for a prior or process that reads no data set.
#' @return A list with `observed`, `expected` and `hyperparameters` (by
#'   name).
#' @noRd
density_inputs <- function(density, parameters, model, model_data) {
  # RTMB: lets c(x, value) keep AD values that depend on parameters.
  "c" <- RTMB::ADoverload("c")
  # A source with positions, set by resolve_densities(), is read at them. A
  # prior's or process's target, and a mean or sd with 1 value per target
  # value, are read at the values the density scores. A mean with 1 value is
  # read once for each value. A population quantity by year is read at the
  # model years. A source with no positions is read whole.
  read <- function(density_source) {
    value <- density_source_value(
      density_source, density, parameters, model, model_data
    )
    positions <- density_source[["positions"]]
    if (is.null(positions)) value else value[positions]
  }
  # Values from several sources, such as a prior on 2 parameters, are
  # joined. 1 source keeps its shape (a matrix of compositions, or of a
  # process by age and year).
  join <- function(sources) {
    values <- lapply(sources, read)
    if (length(values) == 1) values[[1]] else do.call(c, unname(values))
  }
  observed <- join(density[["observed"]])
  expected <- join(density[["expected"]])
  hyperparameters <- lapply(density[["hyperparameters"]], join)
  check_density_sizes(density, observed, expected, hyperparameters)
  list(
    observed = observed,
    expected = expected,
    hyperparameters = hyperparameters
  )
}

#' The value of 1 source of a density
#'
#' @inheritParams density_inputs
#' @param density_source 1 source of the density (resolve_densities()).
#' @noRd
density_source_value <- function(density_source, density, parameters, model,
                                 model_data) {
  name <- density_source[["name"]]
  switch(density_source[["kind"]],
    parameter = parameters[[name]],
    population = model_quantity(
      model[["population"]], name, density, NA_character_
    ),
    fleet = model_quantity(
      model[["fleets"]][[density_source[["fleet"]]]], name, density,
      density_source[["fleet"]]
    ),
    observation = model_quantity(
      model[["observations"]][[density_source[["component"]]]], name, density,
      density_source[["fleet"]]
    ),
    data = model_data[["likelihoods"]][[name]][["observed"]],
    constant = density_source[["value"]]
  )
}

#' A model quantity, stopping when the model did not make it
#'
#' The names are declared for the model type (model_quantities), but each
#' fleet makes only the ones its data need.
#'
#' @param fleet The fleet that makes the quantity, or NA for the population.
#' @noRd
model_quantity <- function(quantities, name, density, fleet) {
  if (!utils::hasName(quantities, name)) {
    owner <- if (is.na(fleet)) {
      "the population"
    } else {
      cli::format_inline("fleet {.val {fleet}}")
    }
    cli::cli_abort(c(
      "x" = "The {density[['distribution_type']]} density
      {.val {density[['nll_label']]}} reads {.val {name}}, which {owner} does
      not make.",
      "i" = "A fleet makes its length quantities only with length bins, and
      its conditional age-at-length proportions only with conditional
      age-at-length data.",
      "i" = "Check the data types of each fleet with
      {.code dplyr::count(get_data(data), fleet, type)}."
    ))
  }
  quantities[[name]]
}

#' Stop unless a density has 1 expected value per value it scores
#'
#' Data need 1 expected value per observation, and so does a prior or
#' process: resolve_densities() reads a mean of 1 row once for each value.
#' The own parameters of a prior or iid process, such as its sd, have 1 value
#' or 1 per value. A density with no `formula`, such as an AR1 process or a
#' random walk, checks the sizes of its own parameters in its lpdf.
#'
#' @inheritParams density_inputs
#' @param observed,expected,hyperparameters The values, their expected
#'   values and the density's own parameters, from density_inputs().
#' @noRd
check_density_sizes <- function(density, observed, expected,
                                hyperparameters) {
  n_values <- length(observed)
  if (density[["distribution_type"]] == "data") {
    if (length(expected) != n_values) {
      cli::cli_abort(c(
        "x" = "The data density {.val {density[['nll_label']]}} has
        {.val {length(expected)}} expected value{?s} for {.val {n_values}}
        observation{?s}.",
        "i" = "Data need 1 expected value per observation. A data set with 1
        value per year reads spawning biomass, biomass and the other
        quantities with a value for the year after the last model year at
        the model years only.",
        "i" = "Check the uncertainty column with {.code
        dplyr::distinct(get_data(data), fleet, type, uncertainty)}."
      ))
    }
    return(invisible(TRUE))
  }
  # A density with a formula scores each value on its own, so each of its
  # parameters is 1 value or 1 per value.
  is_by_value <- !is.null(density_functions[[density[["family"]]]][["formula"]])
  sizes <- unlist(c(
    list(expected = length(expected)),
    if (is_by_value) lapply(hyperparameters, length)
  ))
  is_wrong <- c(sizes[1] != n_values, !sizes[-1] %in% c(1L, n_values))
  if (any(is_wrong)) {
    cli::cli_abort(c(
      "x" = "The {density[['distribution_type']]} density
      {.val {density[['nll_label']]}} has {.val {sizes[is_wrong]}}
      value{?s} of {.val {names(sizes)[is_wrong]}} for {.val {n_values}}
      value{?s}.",
      "i" = "A prior's or process's mean and its sd need 1 row, or 1 row per
      row of its target.",
      "i" = if (density[["family"]] == "dmvnorm") {
        "Each target of a correlated process needs 1 mean row per value, as
        {.fn add_process} writes them."
      },
      "i" = "Count the rows of each process and prior with
      {.code dplyr::count(parameters, module_name, fleet, label,
      target_label)}."
    ))
  }
  invisible(TRUE)
}

#' The log density of the values a density scores
#'
#' @inheritParams density_inputs
#' @param inputs The output of density_inputs(), with 1 expected value per
#'   value scored.
#' @noRd
evaluate_density <- function(density, inputs) {
  arguments <- c(
    list(inputs[["observed"]], inputs[["expected"]]),
    inputs[["hyperparameters"]]
  )
  # The index and catch observations, retained and discarded catch included,
  # marked for OSA residuals (model_likelihood()).
  if (!is.null(inputs[["osa_observed"]])) {
    arguments[["osa_observed"]] <- inputs[["osa_observed"]]
  }
  do.call(density_functions[[density[["family"]]]][["lpdf"]], arguments)
}

#' Negative log-likelihood: priors, then processes (random effects), then
#' data
#'
#' The order is the order of `nll_components`, which label_nll_components()
#' names. With `model_data$jacobian` TRUE (fit_fims()), a prior on a natural
#' value, such as M, subtracts the log Jacobian of its values from its
#' component (prior_log_jacobian()), so the posterior is a density of the
#' working values the model samples. A prior on a working value needs none.
#'
#' @param parameters The flat parameter list. Densities name their parameters
#'   by flat name ("Catchability.survey1.log_q").
#' @param model_data The `model_data` element of initialize_fims().
#' @param model Output of model_predictions().
#' @return A list with `jnll`, `nll_components` (1 per density, named by
#'   its `nll_label`) and `observation_lpdf` (the log density of each
#'   observation).
#' @noRd
model_likelihood <- function(parameters, model_data, model) {
  # RTMB: lets c(x, value) keep AD values that depend on parameters.
  "c" <- RTMB::ADoverload("c")
  nll_components <- numeric(0)
  observation_lpdf <- numeric(0)
  # RTMB::oneStepPredict() computes OSA residuals (osa_residuals()) for the
  # observations marked with RTMB::OBS(). OBS() keys the marked data by the
  # name of the variable it is given. On the tape, a second call with the same
  # name gets the first call's values back. So the marked observations of all
  # data sets go into 1 variable.
  osa <- osa_observations(model_data[["likelihoods"]])
  osa_observed <- osa[["values"]]
  osa_observed <- RTMB::OBS(osa_observed)
  # Priors, processes, then data sets (initialize_fims() keeps this order).
  # Each data set is compared with the quantity named in the data's
  # `uncertainty` column. For example "~ dlnorm(meanlog = log_catch_expected,
  # sdlog = 0.01)" compares catch with log_catch_expected.
  for (density in model_data[["densities"]]) {
    inputs <- density_inputs(density, parameters, model, model_data)
    if (density[["distribution_type"]] == "data") {
      # A data density reads 1 data set, by name.
      data_set <- density[["observed"]][[1]][["name"]]
      positions <- osa[["positions"]][[data_set]]
      if (!is.null(positions)) {
        inputs[["osa_observed"]] <- osa_observed[positions]
      }
    }
    log_density <- evaluate_density(density, inputs)
    if (!is.null(density[["jacobian"]]) && model_data[["jacobian"]]) {
      log_density <- log_density +
        prior_log_jacobian(density, inputs[["observed"]], parameters)
    }
    nll_components <- c(nll_components, -sum(log_density))
    if (density[["distribution_type"]] == "data") {
      # Each observation's log density is reported, and get_estimates()
      # reads them in order, so a data density returns 1 per observation.
      if (length(log_density) != length(inputs[["observed"]])) {
        cli::cli_abort(c(
          "x" = "The data density {.val {density[['nll_label']]}} gives
          {.val {length(log_density)}} log densit{?y/ies} for
          {.val {length(inputs[['observed']])}} observation{?s}.",
          "i" = "A density that data use returns 1 log density per
          observation, and 0 for a missing one.",
          "i" = "Check its {.var lpdf} with
          {.code FIMS:::density_functions[[\"{density[['family']]}\"]]}."
        ))
      }
      observation_lpdf <- c(observation_lpdf, flatten_by_year(log_density))
    }
  }
  # Each component is named by its density, so the report says which prior,
  # process or data set each one is.
  names(nll_components) <- label_nll_components(model_data)
  list(
    jnll = sum(nll_components),
    nll_components = nll_components,
    observation_lpdf = observation_lpdf
  )
}

#' Label negative log-likelihood components
#'
#' Names each value of `nll_components` in the report. The model adds the
#' components in the order priors, processes (random effects), then data
#' ([initialize_fims()] keeps that order in `model_data`). A prior or process
#' is named by its target, such as `"Recruitment.log_devs"`, and a data set by
#' its fleet and type, such as `"fleet1_agecomp"`.
#'
#' @param model_data The `model_data` element of the list from
#'   [initialize_fims()].
#' @return A character vector with 1 label per negative log-likelihood
#'   component.
#' @noRd
label_nll_components <- function(model_data) {
  # Each density's label is set with the density (prior_densities(),
  # process_densities() and data_density_specs()).
  unname(purrr::map_chr(model_data[["densities"]], "nll_label"))
}

#' Observations marked for OSA residuals
#'
#' Data sets whose type has `osa` TRUE in its entry (index, catch, and
#' retained and discarded catch), with a density that has an `osa` function
#' (the normal and lognormal), are marked. Their non-missing observations
#' are joined data set by data set, then by year. Each is on the scale where
#' its density is normal (log for lognormal), which the fullGaussian method
#' of RTMB::oneStepPredict() needs.
#' Compositions are not marked, whatever their density.
#'
#' @param likelihoods The `likelihoods` element of the model data.
#' @return A list with `values`, the marked values, and `positions`, the
#'   positions in `values` of each data set's observations, by data set name
#'   (NULL for a data set that is not marked).
#' @noRd
osa_observations <- function(likelihoods) {
  values <- numeric(0)
  positions <- stats::setNames(
    vector("list", length(likelihoods)), names(likelihoods)
  )
  for (i in seq_along(likelihoods)) {
    component <- likelihoods[[i]]
    observed <- component[["observed"]]
    # The density's `osa` function gives the marked values on the scale where
    # they are normal. A density with none is not marked.
    density_osa <- density_functions[[component[["family"]]]][["osa"]]
    is_marked <- component[["data_type"]] %in% data_types_with("osa") &&
      !is.null(density_osa) &&
      any(!is.na(observed))
    if (!is_marked) {
      next
    }
    observed <- density_osa(observed[!is.na(observed)])
    positions[[i]] <- length(values) + seq_along(observed)
    values <- c(values, observed)
  }
  list(values = values, positions = positions)
}
