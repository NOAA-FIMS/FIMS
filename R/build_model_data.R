# Model data: what the model reads besides parameters
#
# The data are read with the FIMSFrame helpers (resolve_*(),
# parse_data_distribution()) and the reader of each data type
# (R/data_type_<type>.R), so the rules for missing values, units and length
# bins are kept in 1 place. They are stored by population and by fleet:
# - `populations`: module types, and the growth, natural mortality and
#   maturity inputs. The model has 1 population.
# - `fleets`: per fleet, its selectivity type, data units, observed
#   compositions, length bins, age-to-length key or the edges a key from
#   growth is read at, and ageing error.
# - `likelihoods`: 1 entry per data set, by name, in the order of the data
#   components of nll_components, added by schedule_model_data().

#' Read the data and module types the model needs
#'
#' @param parameters The parameter tibble.
#' @param data A FIMSFrame.
#' @param axes The axes of the partition. Each fleet's settings, such as its
#'   units and length bins, come from all its rows. Its observations come
#'   from its rows with no axis levels (pooled_frame()), which the
#'   fleet-level quantities in the report are compared with. With no axes,
#'   these are all its rows.
#' @return The model data list (the `model_data` element of initialize_fims()).
#' @noRd
initialize_model_data <- function(parameters, data, axes = character(0)) {
  fleet_names <- parameters |>
    dplyr::pull(.data[["fleet"]]) |>
    unique() |>
    stats::na.omit() |>
    as.character()
  growth_type <- module_type(parameters, "Growth")
  if (is.null(growth_modules[[growth_type]])) {
    cli::cli_abort(c(
      "x" = "There is no growth module {.val {growth_type}}.",
      "i" = "The growth modules are {.val {names(growth_modules)}}.",
      "i" = "Check the {.var module_type} column with
      {.code dplyr::distinct(parameters, module_name, module_type)}."
    ))
  }
  model_type <- get_model_type(data)
  population_bins <- population_length_bins(get_data(data))
  # When growth models length, fleets' age-to-length keys come from growth,
  # otherwise from the fixed key in the data. A length-structured model has
  # a key from its population bins to each fleet's (population_to_fleet_key()).
  growth_models_length <- growth_modules[[growth_type]][["models_length"]] &&
    model_type == "AgeStructured"
  length_bins <- resolve_fleet_length_bins(
    get_data(data),
    allow_global_conversion_fallback = !growth_models_length
  )
  # The edges of each fleet's length bins, where its key from growth is read.
  fleets_with_bins <- Filter(function(bins) length(bins) > 0, length_bins)
  fleet_edges <- Map(
    edges_from_lower_edges, fleets_with_bins, names(fleets_with_bins)
  )
  # An age-structured model reads the population length bins only for its
  # inputs by length, as their mean at age over growth's length at age
  # (mean_at_age_of_bins()), so growth must give length at age. Weight at
  # age from growth reads no bins (add_weight_at_age()), and each fleet's
  # age-to-length key is read at its own bins.
  by_length <- inputs_by_length_read(data, parameters)
  if (model_type == "AgeStructured" && length(by_length) > 0 &&
    !growth_modules[[growth_type]][["models_length"]]) {
    cli::cli_abort(c(
      "x" = "The model reads {.val {by_length}} rows, but growth is
      {.val {growth_type}}, which gives no length at age.",
      "i" = "An age-structured model reads an input by length bin as its mean
      at age over the length at age of growth. Use growth that models length,
      such as {.code setup_default_Growth(data, \"VonBertalanffySchnute\")}.",
      "i" = "Use {.code dplyr::filter(get_data(data), type %in%
      c(\"fecundity_at_length\", \"maturity_at_length\"))} to find the rows."
    ))
  }
  if (model_type == "AgeStructured" && length(population_bins) > 0 &&
    length(by_length) == 0) {
    cli::cli_warn(c(
      "!" = "The population length bins, the {.var length_bin} rows with
      {.code fleet = NA}, are not used.",
      "i" = "An age-structured model reads them only for
      {.var fecundity_at_length} rows and {.val EmpiricalAtLength} maturity.
      Weight at age from growth reads no length bins. Each fleet's
      age-to-length conversion is read at that fleet's own bins.",
      "i" = "Remove the rows, or leave {.arg length_bins} in {.fn FIMSFrame}
      as {.code NULL}.",
      "i" = "Use {.code dplyr::filter(get_data(data), type == 'length_bin',
      is.na(fleet))} to find the rows."
    ))
  }
  # Growth that models length gives the population weight at age and each
  # fleet's age-to-length conversion, so the fleet = NA weight-at-age rows and
  # the fixed conversion rows are not read. A fleet's own weight-at-age rows
  # give its catch and index weight.
  if (growth_models_length) {
    data_rows <- get_data(data)
    has_population_weight <- any(
      data_rows[["type"]] == "weight_at_age" & is.na(data_rows[["fleet"]])
    )
    has_conversion <- any(data_rows[["type"]] == "age_to_length_conversion")
    if (has_population_weight || has_conversion) {
      cli::cli_warn(c(
        "!" = if (has_population_weight) {
          "The population weight-at-age rows ({.var weight_at_age} with
          {.code fleet = NA}) are not used because growth is
          {.val {growth_type}}, which gives weight at age."
        },
        "!" = if (has_conversion) {
          "The {.var age_to_length_conversion} rows are not used because
          growth is {.val {growth_type}}, which gives each fleet's
          age-to-length conversion."
        },
        "i" = if (has_population_weight) {
          "To read them, use EWAA growth:
          {.code setup_default_Growth(data, module_type = \"EWAA\")}."
        },
        "i" = "Use {.code dplyr::count(get_data(data), type, fleet)} to find
        the rows."
      ))
    }
  }
  recruitment_labels <- parameters |>
    dplyr::filter(.data[["module_name"]] == "Recruitment") |>
    dplyr::pull(.data[["label"]])

  growth_inputs <- growth_modules[[growth_type]][["inputs"]](data, parameters)
  populations <- list(population = list(
    # The recruitment process is a choice of Recruitment, not a module type.
    module_types = c(
      owned_module_types(parameters, "population"),
      list(recruitment_process = recruitment_process_type(recruitment_labels))
    ),
    growth_inputs = growth_inputs,
    natural_mortality_inputs = natural_mortality_inputs(
      parameters, get_ages(data), growth_inputs
    ),
    maturity_inputs = maturity_inputs(
      data, module_type(parameters, "Maturity")
    ),
    fleets = fleet_names
  ))
  observations <- pooled_frame(data, axes)
  fleets <- lapply(stats::setNames(fleet_names, fleet_names), function(fleet) {
    initialize_fleet(
      data, parameters, fleet, length_bins[[fleet]],
      derived_key_edges = if (growth_models_length) fleet_edges[[fleet]],
      observations = observations,
      bin_key = if (model_type == "LengthStructured" &&
        length(length_bins[[fleet]]) > 0) {
        population_to_fleet_key(population_bins, length_bins[[fleet]])
      }
    )
  })
  # The population's bins, which the year step and the forms read: the
  # ages, or the midpoints of the population length bins. `bin_labels` name
  # the bins in parameter rows and in get_estimates(): the ages, or the
  # lower edges of the length bins.
  if (model_type == "LengthStructured") {
    bins <- length_bin_midpoints(population_bins)
    bin_labels <- population_bins
  } else {
    bins <- get_ages(data)
    bin_labels <- get_ages(data)
  }
  list(
    n_years = get_n_years(data),
    start_year = get_start_year(data),
    ages = get_ages(data),
    n_ages = get_n_ages(data),
    bins = bins,
    bin_labels = bin_labels,
    populations = populations,
    fleets = fleets,
    # Report settings, which fit_fims() sets from its arguments.
    adreport = FALSE,
    report_age_to_length_conversion_derived_tensor = FALSE
  )
}

#' The form of a module type (and fleet) in the parameter tibble
#'
#' @param parameters The parameter tibble.
#' @param module_name The module type, such as "Selectivity".
#' @param fleet The fleet, or NA for population modules.
#' @noRd
module_type <- function(parameters, module_name, fleet = NA) {
  rows <- dplyr::filter(parameters, .data[["module_name"]] == .env[["module_name"]])
  if (!is.na(fleet)) {
    rows <- dplyr::filter(rows, .data[["fleet"]] %in% .env[["fleet"]])
  }
  unique(stats::na.omit(rows[["module_type"]]))
}

#' The form of each module type of a fleet or of the population
#'
#' The module types are those the declarations give the owner (see "Module
#' declarations" in R/module_registry.R).
#'
#' @param parameters The parameter tibble.
#' @param owner "fleet" or "population".
#' @param fleet The fleet, or NA for the population.
#' @return A list of forms, such as "Logistic", named by `module_name` in
#'   snake case, such as `selectivity`, as the model code reads them.
#' @noRd
owned_module_types <- function(parameters, owner, fleet = NA) {
  module_names <- module_names_owned_by(owner)
  module_types <- lapply(module_names, function(module_name) {
    module_type(parameters, module_name, fleet)
  })
  stats::setNames(module_types, pascal_to_snake(module_names))
}

#' The recruitment process: log_devs or log_r
#'
#' When the tibble has both, the model uses log_devs and says so.
#'
#' @param recruitment_labels The labels of the Recruitment rows.
#' @noRd
recruitment_process_type <- function(recruitment_labels) {
  process <- intersect(names(recruitment_process_functions), recruitment_labels)
  if (all(c("log_devs", "log_r") %in% process)) {
    cli::cli_warn(c(
      "!" = "Both {.val log_devs} and {.val log_r} are in the Recruitment
      rows, but there can be only 1 recruitment process. The model uses
      {.val log_devs}.",
      "i" = "When fitting an AR1 to recruitment, use {.val log_r} for
      improved performance. {.code add_process(log_r ~ (1 | year),
      module_name = \"Recruitment\", data = data)} replaces the
      {.val log_devs} rows with {.val log_r} rows.",
      "i" = "Remove the unused rows. Find them with
      {.code dplyr::filter(parameters, label %in% c(\"log_devs\",
      \"log_r\"))}."
    ))
    process <- "log_devs"
  }
  process
}

# Fleets ------------------------------------------------------------------------

#' 1 fleet's data and settings
#'
#' @param data A FIMSFrame.
#' @param parameters The parameter tibble.
#' @param fleet The fleet name.
#' @param length_bins The fleet's length bins (lower edges), or NULL.
#' @param derived_key_edges The fleet's length bin edges when its key comes
#'   from growth, otherwise NULL.
#' @param observations The FIMSFrame the fleet's observations are read from.
#'   Its settings, such as its units and key, come from all its rows in
#'   `data`.
#' @param bin_key In a length-structured model, the key from the population
#'   length bins to the fleet's length bins (population_to_fleet_key()),
#'   otherwise NULL.
#' @return A list of the fleet's module types, units, observations and key.
#' @noRd
initialize_fleet <- function(data, parameters, fleet, length_bins,
                             derived_key_edges, observations = data,
                             bin_key = NULL) {
  fleet_rows <- dplyr::filter(get_data(data), .data[["fleet"]] %in% .env[["fleet"]])
  data_types <- unique(data_set_type(fleet_rows))
  observed_rows <- dplyr::filter(
    get_data(observations), .data[["fleet"]] %in% .env[["fleet"]]
  )
  observed_types <- unique(data_set_type(observed_rows))
  check_composition_sizes(fleet_rows, fleet)
  fleet_data <- list(
    module_types = owned_module_types(parameters, "fleet", fleet),
    has_catch = "catch" %in% fleet_rows[["type"]],
    observed_catch_units = fleet_units(fleet_rows, "catch"),
    observed_index_units = fleet_units(fleet_rows, "index"),
    length_bins = length_bins
  )
  # The curves an age-structured model reads by length, such as
  # "selectivity" (fleet_length_curves()). Only these fleets have them, so
  # the model data of other fleets do not change.
  if (get_model_type(data) == "AgeStructured") {
    by_length <- parameters[["fleet"]] %in% fleet &
      parameters[["dimension"]] %in% "length"
    curves <- unique(parameters[["module_name"]][by_length])
    if (length(curves) > 0) {
      fleet_data[["curves_by_length"]] <- pascal_to_snake(curves)
    }
  }
  # Only a fleet with retained or discarded catch data, or shares, predicts
  # them, so the report of other fleets does not change.
  for (data_type in intersect(
    c(setdiff(catch_amount_types, "catch"), catch_share_types), data_types
  )) {
    units_name <- paste0("observed_", data_type, "_units")
    fleet_data[[units_name]] <- fleet_units(fleet_rows, data_type)
  }
  if ("weight_at_age" %in% data_types) {
    fleet_data[c("weight_at_age", "has_weight_at_age")] <-
      read_fleet_weight_at_age(data, fleet)
  }
  # The cores scale the expected compositions to the observed total of each
  # year, and predict conditional age-at-length for the years and length
  # bins with data, so the fleet keeps these observations. Compositions of
  # the retained or discarded catch are kept by their data set type, such as
  # "age_comp_retained".
  for (data_type in intersect(
    c("age_comp", "age_comp_retained", "age_comp_discarded"), observed_types
  )) {
    fleet_data[[data_type]] <- read_age_comp(
      data = observations, fleet = fleet, data_type = data_type,
      fleet_data = fleet_data
    )[["observed"]]
  }
  # Age compositions and conditional age-at-length give read ages, so these
  # fleets use ageing error.
  row_types <- unique(fleet_rows[["type"]])
  if (any(c("age_comp", "conditional_age_at_length") %in% row_types)) {
    fleet_data[["ageing_error"]] <- ageing_error_matrices(data, fleet)
  }
  warn_length_rows_outside_bins(observed_rows, fleet, length_bins)
  for (data_type in intersect(
    c("length_comp", "length_comp_retained", "length_comp_discarded"),
    observed_types
  )) {
    fleet_data[[data_type]] <- read_length_comp(
      data = observations, fleet = fleet, data_type = data_type,
      fleet_data = fleet_data
    )[["observed"]]
  }
  for (data_type in intersect(
    c(
      "conditional_age_at_length", "conditional_age_at_length_retained",
      "conditional_age_at_length_discarded"
    ),
    observed_types
  )) {
    fleet_data[[data_type]] <- read_conditional_age_at_length(
      data = observations, fleet = fleet, data_type = data_type,
      fleet_data = fleet_data
    )[c("observed", "year", "length_bin")]
  }
  # A fleet with length compositions or length_bin rows needs an
  # age-to-length key, and so does conditional age-at-length. The key comes
  # from growth when growth models length, read at the fleet's own edges,
  # otherwise from the fixed key in the data.
  has_length_bins <- any(
    c(data_types_with("layout", "year_length"), "length_bin") %in% data_types
  )
  has_fixed_key <- any(get_data(data)[["type"]] == "age_to_length_conversion")
  needs_key <- has_length_bins || "conditional_age_at_length" %in% row_types
  if (needs_key && !is.null(bin_key)) {
    fleet_data[["population_to_fleet_key"]] <- bin_key
  } else if (needs_key && !is.null(derived_key_edges)) {
    fleet_data[["derived_key_edges"]] <- derived_key_edges
  } else if (needs_key && has_fixed_key) {
    fleet_data[["age_to_length_conversion"]] <- age_to_length_conversion_fixed(
      data, fleet, length_bins
    )
  } else if (needs_key) {
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} has length data but no age-to-length
      conversion.",
      "i" = "Length data need an age-to-length key. It comes from
      {.val age_to_length_conversion} rows in the data, or from a growth
      module that models length, such as {.val VonBertalanffySchnute}.",
      "i" = "Check the data types of each fleet with
      {.code dplyr::count(get_data(data), fleet, type)}."
    ))
  }
  fleet_data
}

#' The key from the population length bins to a fleet's length bins
#'
#' In a length-structured model, each population bin falls in 1 fleet bin:
#' the one whose lower edge is the largest at or below the population bin's.
#' FIMSFrame() checked that each fleet edge is a population edge
#' (validate_length_structured_data()). The fleet's first bin also holds the
#' population bins below it, and its last bin every larger bin, as they hold
#' all shorter and longer fish in an age-structured model.
#'
#' @param population_bins The lower edges of the population length bins.
#' @param fleet_bins The lower edges of the fleet's length bins.
#' @return A [population bin, fleet bin] matrix of 0 and 1, whose rows sum
#'   to 1.
#' @noRd
population_to_fleet_key <- function(population_bins, fleet_bins) {
  # The fleet edges as the population edges they are near, so the exact
  # comparison of findInterval() puts each population bin in its fleet bin.
  fleet_bins <- vapply(fleet_bins, function(edge) {
    population_bins[dplyr::near(edge, population_bins)][1]
  }, numeric(1))
  fleet_bin <- pmax(findInterval(population_bins, fleet_bins), 1)
  key <- matrix(0, length(population_bins), length(fleet_bins))
  key[cbind(seq_along(population_bins), fleet_bin)] <- 1
  key
}

#' 1 likelihood entry per data set of a fleet
#'
#' Data sets are in the order of observation_types() (R/data_types.R):
#' index, catch, retained catch, discarded catch, age composition, length
#' composition, then conditional age-at-length. A data set is the rows of 1
#' data set type (data_set_type()), so a fleet's catch rows with no
#' disposition and those with the disposition "retained" are 2 data sets.
#' The data components of nll_components follow this order. Each data set is
#' read by its data type's reader. Each entry has the
#' observations, their data rows and the position of each row's value, the
#' likelihood family and its parameters from the data's uncertainty column,
#' and the name of the predicted quantity it is compared with (`link`).
#'
#' @param data A FIMSFrame.
#' @param fleet The fleet name.
#' @param fleet_data The fleet's entry from initialize_fleet().
#' @noRd
initialize_likelihoods <- function(data, fleet, fleet_data) {
  fleet_rows <- dplyr::filter(get_data(data), .data[["fleet"]] %in% .env[["fleet"]])
  types <- observation_types()
  data_types <- intersect(names(types), unique(data_set_type(fleet_rows)))
  lapply(data_types, function(data_type) {
    observations <- types[[data_type]][["read"]](
      data = data, fleet = fleet, data_type = data_type,
      fleet_data = fleet_data
    )
    observed <- observations[["observed"]]
    uncertainty <- parse_data_distribution(
      observations[["rows"]][["uncertainty"]]
    )
    likelihood_family <- unique(stats::na.omit(uncertainty[["family"]]))
    families <- data_families()
    if (is.null(families[[likelihood_family]])) {
      cli::cli_abort(c(
        "x" = "There is no likelihood for family {.val {likelihood_family}}
        ({.val {fleet}} {data_type}).",
        "i" = "The families are {.val {names(families)}}.",
        "i" = "Check the {.var uncertainty} column with
        {.code dplyr::distinct(get_data(data), fleet, type, uncertainty)}."
      ))
    }
    # values() reads the formulas of 1 data set without its name, so its
    # errors and warnings are given the fleet and data type here.
    values <- families[[likelihood_family]][["formula"]][["values"]]
    parameters <- withCallingHandlers(
      values(uncertainty),
      error = function(error) {
        cli::cli_abort(
          c("x" = "The {.val {fleet}} {data_type} formulas cannot be used."),
          parent = error
        )
      },
      warning = function(warning) {
        cli::cli_warn(
          c("!" = "Check the {.val {fleet}} {data_type} formulas."),
          parent = warning
        )
        invokeRestart("muffleWarning")
      }
    )
    list(
      # Its density reads the observations by this name, and simulate_fims()
      # matches simulated values to rows by it.
      name = make.names(paste(fleet, data_type, sep = "_")),
      fleet = fleet,
      data_type = data_type,
      family = likelihood_family,
      link = unique(stats::na.omit(uncertainty[["link"]])),
      observed = observed,
      # The family's own parameters, by the names its log density uses. A
      # Data row in the parameter tibble can replace them
      # (data_density_specs()).
      parameters = shape_like_observed(parameters, observed),
      # simulate_fims() puts simulated values back on these rows, and
      # get_estimates() labels the "observations" dimension with them.
      rows = observations[["rows"]],
      positions = observations[["positions"]]
    )
  })
}

#' Shape a likelihood's parameters like its observations
#'
#' Compositions are a years-by-ages (or bins) matrix, while a parameter with
#' 1 value per data row, such as a normal sd for each cell, comes in data row
#' order: by year, then age or bin. Each such parameter is made a matrix
#' filled by row, so its values pair with their own cells.
#'
#' @param parameters A named list of the family's parameters.
#' @param observed The observations, a vector or a matrix.
#' @return The parameters, with each 1-per-observation parameter shaped like
#'   `observed`.
#' @noRd
shape_like_observed <- function(parameters, observed) {
  if (!is.matrix(observed)) {
    return(parameters)
  }
  lapply(parameters, function(parameter) {
    if (length(parameter) == length(observed)) {
      matrix(parameter, nrow(observed), ncol(observed), byrow = TRUE)
    } else {
      parameter
    }
  })
}

# Readers -----------------------------------------------------------------------

#' Warn about length composition rows outside the fleet's length bins
#'
#' Only rows in the fleet's bins are read (read_length_comp()).
#'
#' @param fleet_rows The fleet's data rows.
#' @param fleet The fleet name.
#' @param length_bins The fleet's length bins (lower edges).
#' @noRd
warn_length_rows_outside_bins <- function(fleet_rows, fleet, length_bins) {
  length_rows <- dplyr::filter(
    fleet_rows,
    .data[["type"]] %in% data_types_with("layout", "year_length")
  )
  # Data with no length compositions can have no length column.
  if (nrow(length_rows) == 0) {
    return(invisible(TRUE))
  }
  out_of_bin <- dplyr::filter(
    length_rows,
    !is.na(.data[["length"]]),
    !(.data[["length"]] %in% length_bins),
    !is.na(.data[["observed"]]),
    .data[["observed"]] != -999
  )
  if (nrow(out_of_bin) == 0) {
    return(invisible(TRUE))
  }
  out_of_bin_types <- unique(out_of_bin[["type"]])
  out_of_bin_lengths <- sort(unique(out_of_bin[["length"]]))
  out_of_bin_years <- sort(unique(out_of_bin[["year"]]))
  cli::cli_warn(c(
    "!" = "Fleet {.val {fleet}} has {.val {nrow(out_of_bin)}}
    {.val {out_of_bin_types}} row{?s} outside its resolved length bins, at
    lengths {.val {out_of_bin_lengths}} in years {.val {out_of_bin_years}}.",
    "i" = "Only rows in the fleet's length bins are used.",
    "i" = "Find the rows with {.code dplyr::filter(get_data(data),
    type == \"{out_of_bin_types[1]}\", fleet == \"{fleet}\")}."
  ))
  invisible(TRUE)
}

#' Stop when compositions given as proportions have no sample size
#'
#' Proportions are turned into counts with the `size` in the uncertainty
#' column. Without it the counts would be NA, and the rows would add nothing
#' to the likelihood.
#'
#' @param fleet_rows The fleet's data rows.
#' @param fleet The fleet name.
#' @noRd
check_composition_sizes <- function(fleet_rows, fleet) {
  proportions <- dplyr::filter(
    fleet_rows,
    .data[["type"]] %in% data_types_with("composition"),
    .data[["unit"]] != "number",
    .data[["observed"]] != -999
  )
  if (nrow(proportions) == 0) {
    return(invisible(TRUE))
  }
  size <- unlist(
    parse_data_distribution(proportions[["uncertainty"]])[["size"]],
    use.names = FALSE
  )
  if (length(size) != nrow(proportions) || anyNA(size)) {
    no_size <- if (length(size) == nrow(proportions)) {
      proportions[is.na(size), ]
    } else {
      proportions
    }
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} has {.val {unique(no_size[['type']])}}
      rows given as proportions with no {.var size} in the uncertainty
      column.",
      "i" = "Proportions become counts with the multinomial sample size, as
      in {.code ~ dmultinom(prob = agecomp_proportion, size = 200)}. For
      another likelihood, give the compositions as counts, with
      {.var unit} {.val number}.",
      "i" = "Find the rows with {.code dplyr::filter(get_data(data),
      fleet == \"{fleet}\", unit != \"number\")}."
    ))
  }
  invisible(TRUE)
}

#' Stop when compositions do not have 1 value per year and age or bin
#'
#' Without this check, R would recycle the values to fill the years-by-ages
#' matrix, moving them to the wrong years and ages.
#'
#' @param values The composition values, by year then age or bin.
#' @param years The model years.
#' @param n_columns The number of ages or bins.
#' @param data_type "age_comp" or "length_comp".
#' @param fleet The fleet name.
#' @param rows The data rows the values came from, to name the years with
#'   too few or too many.
#' @noRd
check_comp_dimensions <- function(values, years, n_columns, data_type,
                                  fleet, rows) {
  expected_length <- length(years) * n_columns
  if (length(values) == expected_length) {
    return(invisible(values))
  }
  bad_data_years <- rows |>
    dplyr::count(.data[["year"]]) |>
    dplyr::filter(.data[["n"]] != n_columns) |>
    dplyr::pull(.data[["year"]])
  # FIMSFrame() fills a year with no rows. A year can be left out only of a
  # fleet's rows with no axis levels, when other years are given by level.
  years_without_rows <- setdiff(years, rows[["year"]])
  cli::cli_abort(c(
    "x" = "The length of the {.val {data_type}} data for fleet
    {.val {fleet}} does not match the expected dimensions:
    {.val {length(values)}} values, {.val {sum(values == -999)}} of them
    -999, in years {.val {sort(c(bad_data_years, years_without_rows))}}.",
    "i" = "The data need 1 value per year and age or length bin
    ({.val {expected_length}}). Use -999 for a missing value.",
    if (length(years_without_rows) > 0) {
      c("i" = "The compositions summed over sex or area have no rows in
      {length(years_without_rows)} year{?s}. Give them by sex or area in
      every year, or summed over sex or area in every year.")
    },
    "i" = "Count the rows in each year with
    {.code dplyr::count(get_data(data), fleet, type, year)}."
  ))
}

#' A fleet's own weight at age, for its catch and index weight
#'
#' Rows with a `timing` give that year, and rows with `timing = NA` give the
#' other model years. A year with neither uses the population weight at age
#' (fleet_weight_at_age()), from rows with `fleet = NA` or from growth. The
#' year after the last model year has no fleet predictions, so it is not read.
#' validate_at_age_input() has checked that each set of rows has 1 row per
#' model age.
#'
#' @param data A FIMSFrame.
#' @param fleet The fleet name.
#' @return A list of `weight_at_age`, a years by ages matrix that is 0 in the
#'   years without the fleet's rows, and `has_weight_at_age`, 1 in the years
#'   with them and 0 in the others.
#' @noRd
read_fleet_weight_at_age <- function(data, fleet) {
  fleet_rows <- get_data(data) |>
    dplyr::filter(
      .data[["type"]] == "weight_at_age",
      .data[["fleet"]] %in% .env[["fleet"]]
    ) |>
    dplyr::arrange(.data[["age"]])
  weight_in_year <- function(year) {
    year_rows <- dplyr::filter(
      fleet_rows, .data[["year"]] %in% .env[["year"]]
    )
    if (NROW(year_rows) == 0) {
      year_rows <- dplyr::filter(fleet_rows, is.na(.data[["year"]]))
    }
    year_rows[["observed"]]
  }
  weight_by_year <- lapply(
    get_start_year(data):get_end_year(data), weight_in_year
  )
  has_rows <- lengths(weight_by_year) > 0
  weight_at_age <- matrix(0, length(weight_by_year), get_n_ages(data))
  weight_at_age[has_rows, ] <- do.call(rbind, weight_by_year[has_rows])
  list(
    weight_at_age = weight_at_age,
    has_weight_at_age = as.numeric(has_rows)
  )
}

#' Stop when weight at age does not have 1 value per year and age
#'
#' Without this check, R would recycle the values to fill the years-by-ages
#' matrix.
#'
#' @param values The population weight at age, by year then age.
#' @param n_years The number of years: the model years and the year after the
#'   last model year.
#' @param n_ages The number of ages.
#' @noRd
check_weight_at_age_dimensions <- function(values, n_years, n_ages) {
  if (length(values) == n_years * n_ages) {
    return(invisible(values))
  }
  cli::cli_abort(c(
    "x" = "Weight at age for the population has {.val {length(values)}}
    values, which is not 1 per year and age.",
    "i" = "Give 1 weight for each of the {.val {n_ages}} ages in each year.",
    "i" = "Count the weight-at-age rows in each year with
    {.code dplyr::count(get_data(data), type, fleet, timing)}."
  ))
}

#' FIMSFrame units "mt" and "number" become the model's "weight" and "number"
#'
#' So do the units of a share (`share_units`), "proportion_mt" and
#' "proportion_number", which say whether the share is of weight or numbers.
#'
#' @param fleet_rows The data rows of 1 fleet.
#' @param data_type A data set type (data_set_type()), such as
#'   "catch_retained".
#' @noRd
fleet_units <- function(fleet_rows, data_type) {
  unit <- unique(fleet_rows[["unit"]][data_set_type(fleet_rows) == data_type])
  if (length(unit) == 0) {
    return("weight")
  }
  model_unit <- c(
    mt = "weight", number = "number",
    proportion_mt = "weight", proportion_number = "number"
  )[unit]
  # A unit with no rule here would otherwise be fit as the wrong quantity.
  if (anyNA(model_unit)) {
    cli::cli_abort(c(
      "x" = "Fleet {.val {unique(fleet_rows[['fleet']])}} has the catch or
      index unit {.val {unit[is.na(model_unit)]}}, which the model cannot
      use.",
      "i" = "Catch and index units must be {.val mt} (weight) or
      {.val number}.",
      "i" = "Check the units with
      {.code dplyr::count(get_data(data), fleet, type, unit)}."
    ))
  }
  unname(model_unit)
}

#' Missing data are marked with -999
#' @noRd
missing_to_na <- function(x) {
  x[x == -999] <- NA
  x
}

#' Fixed age-to-length key for 1 fleet, ages by length bins
#'
#' Read with resolve_age_to_length_conversion(): 1 matrix if the key has no
#' timing, otherwise 1 per model year.
#' @noRd
age_to_length_conversion_fixed <- function(data, fleet, length_bins) {
  ages <- get_ages(data)
  years <- get_start_year(data):get_end_year(data)
  key <- get_data(data) |>
    resolve_age_to_length_conversion(
      years = years, fleet = fleet, lengths = length_bins
    ) |>
    dplyr::mutate(
      age_order = match(.data[["age"]], ages),
      length_order = match(.data[["length"]], length_bins)
    ) |>
    dplyr::arrange(.data[["timing"]], .data[["age_order"]], .data[["length_order"]])
  one_matrix <- function(values) {
    matrix(values, length(ages), length(length_bins), byrow = TRUE)
  }
  if (all(is.na(key[["timing"]]))) {
    return(one_matrix(key[["value"]]))
  }
  lapply(years, function(year) one_matrix(key[["value"]][key[["timing"]] == year]))
}

#' A fleet's ageing-error matrices, true age (rows) by read age (columns)
#'
#' Read with resolve_ageing_error(): 1 matrix if the same in every year,
#' otherwise 1 per model year. NULL if the fleet has no ageing error.
#' @noRd
ageing_error_matrices <- function(data, fleet) {
  ages <- get_ages(data)
  years <- get_start_year(data):get_end_year(data)
  rows <- resolve_ageing_error(
    get_data(data),
    fleets = fleet, ages = ages, years = years
  )
  if (NROW(rows) == 0) {
    return(NULL)
  }
  # Rows are sorted by timing, true age, then read age.
  one_matrix <- function(values) {
    matrix(values, length(ages), length(ages), byrow = TRUE)
  }
  if (all(is.na(rows[["timing"]]))) {
    return(one_matrix(rows[["observed"]]))
  }
  lapply(years, function(year) one_matrix(rows[["observed"]][rows[["timing"]] == year]))
}
