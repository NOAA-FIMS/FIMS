# Densities: priors, processes and data, by name
#
# initialize_fims() builds the densities in 2 steps:
# 1. initialize_densities() writes 1 spec per prior and process from the
#    parameter tibble, and data_density_specs() 1 per data set. A spec names
#    what the density scores (`target`), its expected values (`expected`)
#    and its own parameters (`hyperparameters`). A character value is a name
#    and a number is a constant.
# 2. resolve_densities() looks up each name at setup, in the table from
#    density_name_table(): a parameter, a population quantity, a fleet
#    prediction or a data set. So fims_model() only reads values by name
#    (density_inputs() in R/model.R), as C++ FIMS links each density to the
#    fields of a module when the model is set up.
#
# Densities are in the order of nll_components: priors, processes, then data
# sets.

#' 1 density spec per parameter with a prior or a process
#'
#' Priors come first, as they are first in nll_components.
#'
#' @param parameter_table The `parameter_table` from initialize_parameters().
#' @return A list of density specs, each with its type, nll_components label,
#'   family, target, positions, expected values and hyperparameters, by flat
#'   name.
#' @noRd
initialize_densities <- function(parameter_table) {
  c(prior_densities(parameter_table), process_densities(parameter_table))
}

#' 1 density spec per prior
#'
#' A prior is its rows with distribution_type "prior" and the target's name
#' in the model in `target_label`. The row labeled expected_mean is the mean.
#' Each other row is a parameter of the density, by its label, such as
#' log_sd. add_priors() writes expected_mean and log_sd. The density is named
#' in the `distribution` column (prior_family()). The target's own
#' rows are not changed, so a prior can be put on any parameter, including a
#' process's own sd. A prior on a constant value is still scored, so a
#' likelihood profile, which holds the profiled parameter constant, includes
#' the prior in its objective.
#' @noRd
prior_densities <- function(parameter_table) {
  prior_rows <- dplyr::filter(
    parameter_table,
    .data[["distribution_type"]] %in% "prior",
    !is.na(.data[["target_label"]])
  )
  groups <- dplyr::distinct(
    prior_rows, .data[["module_name"]], .data[["fleet"]], .data[["target_label"]]
  )
  lapply(seq_len(nrow(groups)), function(group) {
    module_name <- groups[["module_name"]][group]
    fleet <- groups[["fleet"]][group]
    target_label <- groups[["target_label"]][group]
    target <- if (is.na(fleet)) {
      paste(module_name, target_label, sep = ".")
    } else {
      paste(module_name, fleet, target_label, sep = ".")
    }
    target_rows <- dplyr::filter(parameter_table, .data[["name"]] == target)
    if (nrow(target_rows) == 0) {
      cli::cli_abort(c(
        "x" = "The prior on {.val {target}} has no target in the model.",
        "i" = "A prior's {.var target_label} names a parameter of the same
        module and fleet. {.fn add_priors} writes priors and checks the name.",
        "i" = "Find the prior rows with {.code dplyr::filter(parameters,
        distribution_type == \"prior\")}."
      ))
    }
    # Values that share 1 estimate (time blocks, a process mean) are scored
    # once, and each constant value is scored too. Positions are in the
    # parameter's own order (by column).
    shared_key <- dplyr::if_else(
      target_rows[["estimation_type"]] == "constant",
      paste0("row_", seq_len(nrow(target_rows))),
      paste(target_rows[["rtmb_name"]], target_rows[["rtmb_level"]])
    )
    positions <- value_position(target_rows, shape_parameter(target_rows))
    rows <- dplyr::filter(
      prior_rows,
      .data[["module_name"]] == .env[["module_name"]],
      .data[["fleet"]] %in% .env[["fleet"]],
      .data[["target_label"]] == .env[["target_label"]]
    )
    name_of <- function(label) rows[["name"]][rows[["label"]] == label][1]
    check_density_parameter_rows(rows, target_rows, target)
    hyperparameter_labels <- setdiff(unique(rows[["label"]]), "expected_mean")
    list(
      distribution_type = "prior",
      nll_label = target,
      family = prior_family(rows, target),
      target = target,
      positions = positions[!duplicated(shared_key)],
      expected = name_of("expected_mean"),
      hyperparameters = lapply(
        stats::setNames(hyperparameter_labels, hyperparameter_labels),
        name_of
      ),
      fleet = NA_character_
    )
  })
}

#' The density of a prior, from its `distribution` column
#'
#' The column names a density with a `formula` (data_families()), matched
#' without case, so "Dnorm" is dnorm. A prior with no distribution is
#' normal.
#'
#' @param rows The prior's own rows.
#' @param target The target's flat name.
#' @noRd
prior_family <- function(rows, target) {
  distribution <- unique(tolower(stats::na.omit(rows[["distribution"]])))
  if (length(distribution) == 0) {
    return("dnorm")
  }
  families <- names(data_families())
  if (length(distribution) > 1 || !distribution %in% families) {
    cli::cli_abort(c(
      "x" = "The prior on {.val {target}} has the distribution
      {.val {unique(stats::na.omit(rows[['distribution']]))}}, which is not
      a FIMS density.",
      "i" = "Use 1 of {.val {families}}. Case is ignored, so {.val Dnorm} is
      {.val dnorm}.",
      "i" = "Check the prior rows with {.code dplyr::filter(parameters,
      distribution_type == \"prior\")}."
    ))
  }
  distribution
}

#' 1 density spec per process
#'
#' Target rows have `distribution_type` "process". Their hyperparameters are
#' rows labeled expected_mean, log_sd and logit_rho with the target's label
#' in `target_label`. The recruitment process rows from
#' setup_default_parameters() have no target_label: their log_sd belongs to
#' log_devs or log_r.
#'
#' An iid process is normal, each value on its own (the dnorm density). An
#' AR1 process or random walk is the density its `re_structure` names. The
#' mean of the density is the expected_mean parameter if there is one.
#' Otherwise it is the population quantity recruitment_process_means names
#' for log_r, or 0 (log_devs, other deviations, random walks).
#'
#' A process whose random effects are shared across rows (add_process())
#' scores its `deviation` rows, with mean 0. Its expected_mean rows are not
#' the mean of the density but part of the target's values
#' (derive_parameters()).
#' @noRd
process_densities <- function(parameter_table) {
  hyperparameter_labels <- c("expected_mean", "log_sd", "logit_rho")
  is_process <- parameter_table[["distribution_type"]] %in% "process"
  targets <- dplyr::filter(
    parameter_table,
    is_process & !.data[["label"]] %in% hyperparameter_labels
  )
  densities <- list()
  owner <- parameter_owner(parameter_table)
  for (target in unique(targets[["name"]])) {
    rows <- dplyr::filter(targets, .data[["name"]] == target)
    is_deviation <- rows[["label"]][1] == "deviation"
    label <- if (is_deviation) rows[["target_label"]][1] else rows[["label"]][1]
    target_owner <- parameter_owner(rows)[1]
    check_estimated_process(rows, target)
    distribution <- unique(stats::na.omit(rows[["distribution"]]))
    if (length(distribution) > 0 && !distribution %in% "Dnorm") {
      cli::cli_abort(c(
        "x" = "The process on {.val {target}} is {.val {distribution}}.",
        "i" = "Only {.val Dnorm} processes are implemented.",
        "i" = "Check the {.var distribution} column with
        {.code dplyr::filter(parameters, distribution_type == \"process\")}."
      ))
    }
    process_structure <- unique(stats::na.omit(rows[["re_structure"]]))
    if (length(process_structure) == 0) {
      process_structure <- "iid"
    }
    # A density with a formula, such as dlnorm, scores data and priors, not
    # processes. An iid process is normal.
    process_structures <- c("iid", names(Filter(
      function(entry) is.null(entry[["formula"]]), density_functions
    )))
    if (length(process_structure) > 1 ||
      !process_structure %in% process_structures) {
      cli::cli_abort(c(
        "x" = "The process on {.val {target}} has the {.var re_structure}
        {.val {process_structure}}, which is not a FIMS process structure.",
        "i" = "Use 1 of {.val {process_structures}}.",
        "i" = "Check the {.var re_structure} column with
        {.code dplyr::filter(parameters, distribution_type == \"process\")}."
      ))
    }
    # A process's own rows name their target in target_label. The 1
    # exception is the default recruitment process from
    # setup_default_parameters(), whose log_sd row has no target_label and
    # belongs to log_devs or log_r.
    is_hyperparameter <- is_process &
      parameter_table[["label"]] %in% setdiff(
        hyperparameter_labels, if (is_deviation) "expected_mean"
      ) &
      parameter_table[["module_name"]] == rows[["module_name"]][1] &
      owner %in% target_owner &
      (parameter_table[["target_label"]] %in% label |
        (is.na(parameter_table[["target_label"]]) &
          parameter_table[["module_name"]] == "Recruitment" &
          label %in% names(recruitment_process_means)))
    check_density_parameter_rows(
      dplyr::filter(parameter_table, is_hyperparameter),
      dplyr::filter(parameter_table, .data[["name"]] == target),
      target
    )
    hyperparameters <- parameter_table |>
      dplyr::filter(is_hyperparameter) |>
      dplyr::distinct(.data[["label"]], .data[["name"]])
    hyperparameter_name <- stats::setNames(
      hyperparameters[["name"]], hyperparameters[["label"]]
    )
    if (is.na(hyperparameter_name["log_sd"])) {
      cli::cli_abort(c(
        "x" = "The process on {.val {target}} has no {.val log_sd} row.",
        "i" = "Every process needs a {.val log_sd} row whose
        {.var target_label} is the target. {.fn add_process} adds it.",
        "i" = "Find the process rows with {.code dplyr::filter(parameters,
        distribution_type == \"process\")}."
      ))
    }
    if (process_structure == "ar1" && is.na(hyperparameter_name["logit_rho"])) {
      cli::cli_abort(c(
        "x" = "The AR1 process on {.val {target}} has no {.val logit_rho}
        row.",
        "i" = "An AR1 process needs a {.val logit_rho} row whose
        {.var target_label} is the target. {.fn add_process} adds it.",
        "i" = "Find the process rows with {.code dplyr::filter(parameters,
        distribution_type == \"process\")}."
      ))
    }
    expected <- if (!is.na(hyperparameter_name["expected_mean"])) {
      hyperparameter_name[["expected_mean"]]
    } else if (!is.null(recruitment_process_means[[label]]) &&
      recruitment_process_means[[label]] != "zero") {
      recruitment_process_means[[label]]
    } else {
      0
    }
    densities[[length(densities) + 1]] <- list(
      distribution_type = "process",
      nll_label = target,
      family = if (process_structure == "iid") "dnorm" else process_structure,
      target = target,
      positions = NULL,
      expected = expected,
      hyperparameters = as.list(hyperparameter_name[intersect(
        c("log_sd", "logit_rho"), names(hyperparameter_name)
      )]),
      fleet = NA_character_
    )
  }
  densities
}

#' Stop when a process has no estimated values
#'
#' With every value constant, the process informs only its own
#' hyperparameters. When the values equal the mean, e.g., deviations fixed at
#' 0, an estimated sd goes to 0 and the objective is unbounded.
#' @noRd
check_estimated_process <- function(rows, target) {
  if (all(rows[["estimation_type"]] == "constant")) {
    cli::cli_abort(c(
      "x" = "The process on {.val {target}} has no estimated values.",
      "i" = "A process needs estimated values ({.val random_effects} or
      {.val fixed_effects}). On constant values it cannot inform the
      estimates, and an estimated process sd can go to 0. Estimate the
      values or remove the process.",
      "i" = "Check the estimation types with
      {.code dplyr::distinct(parameters, module_name, fleet, label,
      estimation_type)}."
    ))
  }
}

#' Stop unless a prior's or process's own parameter has 1 value or 1 per
#' target value
#'
#' A mean or sd with more than 1 value is read value by value with the
#' target's values, so it needs the target's rows: the same timing and, for a
#' target by age and year, the same age. Rows of any other length would be
#' recycled and read with the value of another year or age.
#'
#' @param rows The density's own rows (expected_mean, log_sd, logit_rho), in
#'   the parameter table's order (by timing, then age).
#' @param target_rows Every row of the target, in the same order.
#' @param target The target's flat name.
#' @noRd
check_density_parameter_rows <- function(rows, target_rows, target) {
  for (name in unique(rows[["name"]])) {
    parameter_rows <- dplyr::filter(rows, .data[["name"]] == .env[["name"]])
    is_matched <- nrow(parameter_rows) == 1 ||
      (identical(
        as.numeric(parameter_rows[["timing"]]),
        as.numeric(target_rows[["timing"]])
      ) &&
        identical(
          as.numeric(parameter_rows[["age"]]),
          as.numeric(target_rows[["age"]])
        ))
    if (is_matched) {
      next
    }
    target_years <- unique(stats::na.omit(target_rows[["timing"]]))
    target_timing <- if (length(target_years) == 0) {
      "It has no values by year."
    } else {
      cli::format_inline(
        "Its values are for the years {.val {min(target_years)}} to
        {.val {max(target_years)}}."
      )
    }
    cli::cli_abort(c(
      "x" = "{.val {name}} has {.val {nrow(parameter_rows)}} rows that do not
      match the {.val {nrow(target_rows)}} value{?s} of {.val {target}} by
      year and age.",
      "i" = "A process or prior mean, sd or rho needs 1 row, or 1 row for
      each value of its target with the same {.var timing} and {.var age}.
      {target_timing}",
      "i" = "Compare the rows by year with {.code dplyr::filter(parameters,
      module_name == \"{parameter_rows[['module_name']][1]}\") |>
      dplyr::count(fleet, label, timing)}."
    ))
  }
  invisible(TRUE)
}

#' 1 density spec per data set
#'
#' A data set's density scores its observations (`target` is the data set's
#' name) against the predicted quantity named in its uncertainty formula
#' (`expected`, the `link`). Its own parameters (e.g., log_sd) come from the
#' uncertainty column, unless the parameter tibble has a row with
#' module_name "Data", the fleet, and label "<data type>_<parameter>" (e.g.,
#' "index_log_sd"), which replaces it so it can be estimated.
#'
#' @param likelihoods The `likelihoods` element of the model data.
#' @param parameter_names The flat parameter names.
#' @noRd
data_density_specs <- function(likelihoods, parameter_names) {
  # The labels of the data components of nll_components.
  data_type_labels <- c(
    catch = "catch", index = "index", age_comp = "agecomp",
    length_comp = "lengthcomp",
    conditional_age_at_length = "conditional_age_at_length"
  )
  lapply(unname(likelihoods), function(likelihood) {
    hyperparameters <- likelihood[["parameters"]]
    for (name in names(hyperparameters)) {
      flat_name <- paste(
        "Data", likelihood[["fleet"]],
        paste(likelihood[["data_type"]], name, sep = "_"),
        sep = "."
      )
      if (flat_name %in% parameter_names) {
        hyperparameters[[name]] <- flat_name
      }
    }
    list(
      distribution_type = "data",
      # A data component of the schedule core has its own label
      # (observation_components()).
      nll_label = if (utils::hasName(likelihood, "nll_label")) {
        likelihood[["nll_label"]]
      } else {
        paste(
          likelihood[["fleet"]], data_type_labels[[likelihood[["data_type"]]]],
          sep = "_"
        )
      },
      family = likelihood[["family"]],
      target = likelihood[["name"]],
      positions = NULL,
      expected = likelihood[["link"]],
      hyperparameters = hyperparameters,
      fleet = likelihood[["fleet"]],
      component = likelihood[["name"]]
    )
  })
}

#' Every name a density can read, and where it is
#'
#' Parameters by flat name ("Fleet.survey1.log_q"), the population quantities
#' and fleet predictions the model type declares (model_quantities in
#' R/model.R), and the data sets by name ("fleet1_catch"). A fleet prediction
#' is named "<fleet>.<prediction>" ("survey1.log_index_expected").
#'
#' @param parameter_names The flat parameter names.
#' @param model_type The model type, e.g., "CatchAtAge".
#' @param fleets The fleet names.
#' @param data_sets The data set names.
#' @param components The data components of the schedule core, by name
#'   (observation_components()), or NULL. Each makes the fleet predictions
#'   for its own categories and time of year, read as the "observation"
#'   kind ("survey1_index_female.log_index_expected").
#' @return A tibble with 1 row per name: `name`, `kind` ("parameter",
#'   "population", "fleet", "observation" or "data"), `fleet` (of a fleet
#'   prediction or a data component), `quantity` (the name the model reads
#'   it by) and `component` (of an observation).
#' @noRd
density_name_table <- function(parameter_names, model_type, fleets,
                               data_sets, components = NULL) {
  quantities <- model_quantities[[model_type]]
  fleet_quantities <- expand.grid(
    quantity = quantities[["fleet"]], fleet = fleets,
    stringsAsFactors = FALSE
  )
  observation_quantities <- expand.grid(
    quantity = quantities[["fleet"]], component = names(components),
    stringsAsFactors = FALSE
  )
  observation_fleets <- vapply(
    components[observation_quantities[["component"]]], `[[`, character(1),
    "fleet"
  )
  dplyr::bind_rows(
    tibble::tibble(
      name = parameter_names, kind = "parameter", fleet = NA_character_,
      quantity = parameter_names
    ),
    tibble::tibble(
      name = quantities[["population"]], kind = "population",
      fleet = NA_character_, quantity = quantities[["population"]]
    ),
    tibble::tibble(
      name = paste(
        fleet_quantities[["fleet"]], fleet_quantities[["quantity"]],
        sep = "."
      ),
      kind = "fleet", fleet = fleet_quantities[["fleet"]],
      quantity = fleet_quantities[["quantity"]]
    ),
    tibble::tibble(
      name = paste(
        observation_quantities[["component"]],
        observation_quantities[["quantity"]],
        sep = "."
      ),
      kind = "observation", fleet = unname(observation_fleets),
      quantity = observation_quantities[["quantity"]],
      component = observation_quantities[["component"]]
    ),
    tibble::tibble(
      name = data_sets, kind = "data", fleet = NA_character_,
      quantity = data_sets
    )
  )
}

#' Look up each name of each density spec at setup
#'
#' Each name must be in the name table exactly once. In a data set's
#' density, a name with no fleet, such as "log_catch_expected", is also its
#' own fleet's prediction. A number is a constant. A prior's positions are
#' those of its 1 target. A density on several parameters has no positions
#' and scores every value.
#'
#' @param specs Density specs, from initialize_densities() and
#'   data_density_specs().
#' @param name_table The output of density_name_table().
#' @return The densities for `model_data$densities`. Each has its
#'   `distribution_type`, `nll_label` and `family` (its name in
#'   density_functions), and its `observed`, `expected` and `hyperparameters`
#'   as lists of sources. A source has a `kind` ("parameter", "population",
#'   "fleet", "data" or "constant"), a `name`, a `fleet` (of a fleet
#'   prediction), a `value` (of a constant) and `positions` (the values a
#'   prior scores, NULL for every value).
#' @noRd
resolve_densities <- function(specs, name_table) {
  densities <- lapply(specs, function(spec) {
    check_density_arguments(spec)
    list(
      distribution_type = spec[["distribution_type"]],
      nll_label = spec[["nll_label"]],
      family = spec[["family"]],
      observed = resolve_sources(
        spec[["target"]], "target", spec, name_table, spec[["positions"]]
      ),
      expected = resolve_sources(
        spec[["expected"]], "expected value", spec, name_table
      ),
      hyperparameters = Map(
        function(value, name) resolve_sources(value, name, spec, name_table),
        spec[["hyperparameters"]], names(spec[["hyperparameters"]])
      )
    )
  })
  check_shared_expected_rows(densities)
  densities
}

#' The sources of 1 value of a density spec
#'
#' @param value Names, or a number for a constant.
#' @param role What the value is to the density, for error messages.
#' @inheritParams resolve_densities
#' @param spec The density spec.
#' @param positions The positions to read, or NULL for every value.
#' @return A list of sources, 1 per name.
#' @noRd
resolve_sources <- function(value, role, spec, name_table, positions = NULL) {
  if (is.numeric(value)) {
    return(list(list(
      kind = "constant", name = NA_character_, fleet = NA_character_,
      value = value, positions = positions
    )))
  }
  lapply(value, function(name) {
    # In a data component's density, a name with no fleet is the component's
    # own prediction when the model has components, otherwise its fleet's.
    is_observation <- name_table[["kind"]] %in% "observation" &
      name_table[["component"]] %in% spec[["component"]] &
      name_table[["quantity"]] %in% name
    is_fleet <- name_table[["kind"]] == "fleet" &
      name_table[["fleet"]] %in% spec[["fleet"]] &
      name_table[["quantity"]] %in% name
    is_match <- name_table[["name"]] %in% name |
      (if (any(is_observation)) is_observation else is_fleet)
    matches <- name_table[is_match, ]
    if (nrow(matches) != 1) {
      abort_density_name(name, role, spec, matches)
    }
    list(
      kind = matches[["kind"]], name = matches[["quantity"]],
      fleet = matches[["fleet"]],
      component = if (utils::hasName(matches, "component")) {
        matches[["component"]]
      } else {
        NA_character_
      },
      value = NULL, positions = positions
    )
  })
}

#' Stop for a name that is not in the model, or that names more than 1 thing
#' @noRd
abort_density_name <- function(name, role, spec, matches) {
  if (nrow(matches) == 0) {
    cli::cli_abort(c(
      "x" = "The {spec[['distribution_type']]} density
      {.val {spec[['nll_label']]}} reads {.val {name}} as its {role}, which
      is not in the model.",
      "i" = "A name can be a parameter's flat name
      ({.val Fleet.survey1.log_q}), a population quantity
      ({.val spawning_biomass}), a fleet prediction
      ({.val survey1.log_index_expected}, or {.val log_index_expected} in a
      survey1 data set) or a data set ({.val fleet1_catch}). The model's
      quantities are listed in {.code FIMS:::model_quantities}.",
      "i" = density_hint(spec)
    ))
  }
  cli::cli_abort(c(
    "x" = "The {spec[['distribution_type']]} density
    {.val {spec[['nll_label']]}} reads {.val {name}} as its {role}, which
    names {nrow(matches)} things in the model: {.val {matches[['kind']]}}.",
    "i" = "Each name a density reads must name 1 parameter, population
    quantity, fleet prediction or data set. Rename the fleet or the data set
    that repeats it.",
    "i" = density_hint(spec)
  ))
}

#' Where to look for a density's names: the data's uncertainty column, or
#' the prior and process rows of the parameter tibble
#' @noRd
density_hint <- function(spec) {
  if (spec[["distribution_type"]] == "data") {
    "Check the uncertainty column with {.code dplyr::distinct(get_data(data),
    fleet, type, uncertainty)}."
  } else {
    "Check the prior and process rows with {.code dplyr::filter(parameters,
    !is.na(distribution_type))}."
  }
}

#' Stop when a density does not exist, or does not take its parameters
#'
#' Each of the density's own parameters (hyperparameters) must be an
#' argument of its lpdf, and every argument with no default must be given.
#' @noRd
check_density_arguments <- function(spec) {
  density_name <- cli::format_inline(
    "The {spec[['distribution_type']]} density {.val {spec[['nll_label']]}}"
  )
  family_name <- spec[["family"]]
  lpdf <- density_functions[[family_name]][["lpdf"]]
  if (is.null(lpdf)) {
    cli::cli_abort(c(
      "x" = "{density_name} uses {.val {family_name}}, which is not a FIMS
      density.",
      "i" = "The densities are {.val {names(density_functions)}}. A process
      structure is named in {.var re_structure}, such as {.val ar1}.",
      "i" = density_hint(spec)
    ))
  }
  # The first 2 arguments are the values and their expected values.
  # `osa_observed` is not a parameter of the density: model_likelihood()
  # passes the observations marked for OSA residuals.
  arguments <- as.list(formals(lpdf))[-(1:2)]
  arguments <- arguments[names(arguments) != "osa_observed"]
  given <- names(spec[["hyperparameters"]])
  not_taken <- setdiff(given, names(arguments))
  has_no_default <- vapply(
    arguments, function(argument) identical(argument, quote(expr = )),
    logical(1)
  )
  not_given <- setdiff(names(arguments)[has_no_default], given)
  if (length(not_taken) > 0 || length(not_given) > 0) {
    takes <- if (length(arguments) == 0) {
      "no parameters of its own"
    } else {
      cli::format_inline("{.val {names(arguments)}}")
    }
    problems <- c(
      if (length(not_taken) > 0) {
        cli::format_inline(
          "{density_name} gives {.val {family_name}} {.val {not_taken}}, which
          it does not take."
        )
      },
      if (length(not_given) > 0) {
        cli::format_inline(
          "{density_name} leaves out {.val {not_given}}, which
          {.val {family_name}} needs."
        )
      }
    )
    cli::cli_abort(c(
      stats::setNames(problems, rep("x", length(problems))),
      "i" = "{.val {family_name}} takes {takes}. A prior's own parameters are the
      labels of its rows, and a data set's are the names its density's
      {.var formula} gives.",
      "i" = density_hint(spec)
    ))
  }
  invisible(TRUE)
}

#' Stop when 2 data sets are compared with the same expected values
#'
#' get_estimates() lists each data set's observations on the rows of its
#' expected values. So 2 data sets cannot share them, such as a survey
#' compared with fleet1.log_catch_expected and fleet1's own catch, or 2
#' indices of spawning biomass.
#' @noRd
check_shared_expected_rows <- function(densities) {
  expected_rows <- unlist(lapply(densities, function(density) {
    expected <- density[["expected"]][[1]]
    if (density[["distribution_type"]] == "data" &&
      expected[["kind"]] %in% c("fleet", "population")) {
      # The rows of a log-scale or proportion quantity are those of its
      # natural-scale values (estimate_row_label() in R/output.R).
      row_label <- estimate_row_label(expected[["name"]])
      stats::setNames(
        if (is.na(expected[["fleet"]])) {
          row_label
        } else {
          paste(expected[["fleet"]], row_label, sep = ".")
        },
        density[["nll_label"]]
      )
    }
  }))
  repeated <- unique(expected_rows[duplicated(expected_rows)])
  if (length(repeated) > 0) {
    data_sets <- names(expected_rows)[expected_rows %in% repeated]
    cli::cli_abort(c(
      "x" = "The data sets {.val {data_sets}} are compared with the same
      expected values, {.val {repeated}}.",
      "i" = "{.fn get_estimates} lists a data set's observations on the rows
      of its expected values, so each set of expected values can be compared
      with only 1 data set.",
      "i" = "Check the uncertainty column with {.code
      dplyr::distinct(get_data(data), fleet, type, uncertainty)}."
    ))
  }
  invisible(TRUE)
}

#' Stop when a density reads a module's parameter as its mean or own
#' parameter
#'
#' A density's mean and own parameters are read by flat name and are not
#' passed to the modules (not_module_parameter_names in initialize_fims()),
#' so the module would no longer get one of its parameters. A density's own
#' rows have a target_label, are Data rows, or are a process's
#' expected_mean, log_sd or logit_rho, such as the recruitment log_sd from
#' setup_default_parameters().
#'
#' @param specs Density specs, from initialize_densities() and
#'   data_density_specs().
#' @param parameter_table The parameter table from initialize_parameters().
#' @noRd
check_density_parameters <- function(specs, parameter_table) {
  is_module_row <- is.na(parameter_table[["target_label"]]) &
    !parameter_table[["module_name"]] %in% "Data" &
    !parameter_table[["label"]] %in% c("expected_mean", "log_sd", "logit_rho")
  module_parameter_names <- parameter_table[["name"]][is_module_row]
  for (spec in specs) {
    names_read <- unlist(Filter(
      is.character, c(list(spec[["expected"]]), spec[["hyperparameters"]])
    ))
    module_parameters <- intersect(names_read, module_parameter_names)
    if (length(module_parameters) > 0) {
      cli::cli_abort(c(
        "x" = "The {spec[['distribution_type']]} density
        {.val {spec[['nll_label']]}} reads {.val {module_parameters}} as its
        expected value or own parameter, but {?it is a parameter/they are
        parameters} of a module.",
        "i" = "A name a density reads as its expected value or own parameter
        is not passed to the modules, so the module would lose that
        parameter. Compare data with a fleet prediction or a population
        quantity.",
        "i" = density_hint(spec)
      ))
    }
  }
  invisible(TRUE)
}

#' The parameters a density scores, by flat name
#'
#' character(0) for a data set's density.
#' @noRd
density_targets <- function(density) {
  observed <- Filter(
    function(density_source) density_source[["kind"]] == "parameter",
    density[["observed"]]
  )
  vapply(
    observed, function(density_source) density_source[["name"]],
    character(1)
  )
}
