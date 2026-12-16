# Observations: data types and data components
#
# A data component is the data rows that 1 likelihood scores: 1 fleet, 1
# data type and 1 level on each axis (NA sums over the axis). With no axes
# it is 1 fleet's data of 1 type, as in the catch-at-age model.

# Data types ------------------------------------------------------------------
#
# A data type is the `type` of the data rows the model fits, such as
# "index". Each has its own file, R/data_type_<type>.R, with the function
# that reads it and, at the bottom, its entry, `<type>_data_type`. The model
# reads the entry, not the type's name. observation_types() lists the
# entries, and check_observation_types() checks them. A new data type is 1
# file and 1 line in observation_types(). Also add it to
# data-raw/fims_input_types.R, the list of data types users see.
#
# Each entry has these fields:
# - `label`: its label in nll_components, after the fleet.
# - `source`: where the expected values read numbers on the schedule core.
#   "survey" is an observe event at the component's fraction of the year (0
#   when the data give none), reading q * selectivity * numbers. Fleets with
#   "survey" data estimate q by default. "catch" is the catch the fleet
#   takes over the year. "fleet" is "catch" for a fleet with catch data and
#   "survey" otherwise, as in the catch-at-age model, where a fishery's
#   compositions come from its catch.
# - `layout`: "year" for 1 value per year, "year_age" for 1 per year and age,
#   and "year_length" for 1 per year and length bin. FIMSFrame() and
#   component_frame() fill the missing values of these with -999. "keyed" is
#   any other layout, such as conditional age-at-length by year and length
#   bin, and its missing values are left out.
# - `composition`: TRUE for counts, or proportions of a total, such as an age
#   composition. FIMSFrame() checks their units, and that proportions by year
#   sum to 1. Proportions need a sample size, and simulated values are given
#   back as proportions of the simulated total. A composition has more than 1
#   value per year, so its layout is not "year".
# - `osa`: TRUE to mark its observations for OSA residuals (osa_observations()
#   in R/model.R). OSA residuals are by year, so the layout must be "year".
# - `read`: the function that reads 1 fleet's data set. It takes `data` (a
#   FIMSFrame), `fleet`, `data_type` and `fleet_data` (the fleet's entry from
#   initialize_fleet()). It returns a list with `observed` (a vector, or a
#   matrix with 1 row per year, or per year and length bin for conditional
#   age-at-length), `rows` (the data rows, in the order the uncertainty
#   column is read) and `positions` (where each row's value falls in
#   `c(t(observed))`, year by year). simulate_fims() and get_estimates()
#   find each value's row with them.

#' The data types the model fits, by data type
#'
#' Each entry is at the bottom of its file, R/data_type_<type>.R. The order
#' is the order of a fleet's data components in nll_components.
#'
#' @return A list of entries named by data type.
#' @noRd
observation_types <- function() {
  list(
    index = index_data_type,
    catch = catch_data_type,
    age_comp = age_comp_data_type,
    length_comp = length_comp_data_type,
    conditional_age_at_length = conditional_age_at_length_data_type
  )
}

#' The data types with a value of 1 field of their entry
#'
#' @param field A field of the entries, such as "layout".
#' @param values The values to keep, such as "year". The default keeps the
#'   types whose field is TRUE, such as `composition`.
#' @return The names of those data types, in the order of
#'   observation_types().
#' @noRd
data_types_with <- function(field, values = TRUE) {
  types <- observation_types()
  is_kept <- vapply(types, function(entry) {
    isTRUE(entry[[field]] %in% values)
  }, logical(1))
  names(types)[is_kept]
}

#' The data rows of 1 fleet and 1 data type
#'
#' @param data A FIMSFrame.
#' @param fleet The fleet name.
#' @param data_type The data type.
#' @return The rows, in the order of the data.
#' @noRd
data_type_rows <- function(data, fleet, data_type) {
  dplyr::filter(
    get_data(data),
    .data[["fleet"]] %in% .env[["fleet"]],
    .data[["type"]] == .env[["data_type"]]
  )
}

#' Composition values as counts
#'
#' Proportions are multiplied by the multinomial `size` in the uncertainty
#' column. Missing values (-999) stay -999.
#'
#' @param rows The data rows of 1 composition data set.
#' @return 1 count per row.
#' @noRd
composition_counts <- function(rows) {
  sample_size <- dplyr::if_else(
    rows[["observed"]] == -999, 1,
    unlist(
      parse_data_distribution(rows[["uncertainty"]])[["size"]],
      use.names = FALSE
    )
  )
  dplyr::if_else(
    rows[["unit"]] == "number", rows[["observed"]],
    rows[["observed"]] * sample_size
  )
}

#' Check the entries of observation_types()
#'
#' Each entry needs the fields described in "Data types" above, with
#' allowed values. A reader takes the arguments `data`, `fleet`, `data_type`
#' and `fleet_data`. Labels must be unique, as nll_components finds them by
#' name.
#'
#' @param types A list of data type entries, named by data type.
#' @noRd
check_observation_types <- function(types = observation_types()) {
  layouts <- c("year", "year_age", "year_length", "keyed")
  problems <- character(0)
  for (data_type in names(types)) {
    entry <- types[[data_type]]
    if (!rlang::is_string(entry[["label"]])) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: {.var label} is not a string."
      ))
    }
    if (!rlang::is_string(entry[["source"]], c("survey", "catch", "fleet"))) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: {.var source} is not {.val survey}, {.val catch} or
        {.val fleet}."
      ))
    }
    if (!rlang::is_string(entry[["layout"]], layouts)) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: {.var layout} is not {.or {.val {layouts}}}."
      ))
    }
    for (field in c("composition", "osa")) {
      if (!rlang::is_bool(entry[[field]])) {
        problems <- c(problems, cli::format_inline(
          "{data_type}: {.var {field}} is not TRUE or FALSE."
        ))
      }
    }
    if (isTRUE(entry[["osa"]]) && !identical(entry[["layout"]], "year")) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: {.var osa} is TRUE, but OSA residuals are by year and
        the layout is not {.val year}."
      ))
    }
    if (isTRUE(entry[["composition"]]) && identical(entry[["layout"]], "year")) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: {.var composition} is TRUE, but a composition has more
        than 1 value per year and the layout is {.val year}."
      ))
    }
    read_arguments <- c("data", "fleet", "data_type", "fleet_data")
    if (!is.function(entry[["read"]]) ||
      !identical(names(formals(entry[["read"]])), read_arguments)) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: {.var read} is not a function with the arguments
        {.arg {read_arguments}}."
      ))
    }
  }
  labels <- unlist(lapply(types, `[[`, "label"))
  repeated <- unique(labels[duplicated(labels)])
  if (length(repeated) > 0) {
    problems <- c(problems, cli::format_inline(
      "The label{?s} {.val {repeated}} {?is/are} used more than once."
    ))
  }
  if (length(problems) > 0) {
    cli::cli_abort(c(
      stats::setNames(problems, rep("x", length(problems))),
      "i" = "See \"Data types\" in {.file R/observations.R}."
    ))
  }
  invisible(TRUE)
}

#' The data components: 1 per fleet, data type and set of axis levels
#'
#' Components are in the order of the catch-at-age model's likelihoods: by
#' fleet, then index, catch, age composition, length composition and
#' conditional age-at-length, then by the first category each covers.
#'
#' @param data A FIMSFrame.
#' @param categories The category table.
#' @param fleet_names The fleets of the model, in order.
#' @return A named list of components. Each has its `name` (the data set
#'   name densities read), `nll_label`, `fleet`, `data_type`, `key` (a 1-row
#'   tibble of levels by axis), `categories` (rows of the category table),
#'   `source` ("catch" or "survey"), `fraction` (NA for catch) and `rows`
#'   (its data rows as given).
#' @noRd
observation_components <- function(data, categories, fleet_names) {
  axes <- names(categories)
  data_rows <- get_data(data)
  for (axis in setdiff(axes, names(data_rows))) {
    data_rows[[axis]] <- NA_character_
  }
  if (!"fraction" %in% names(data_rows)) {
    data_rows[["fraction"]] <- NA_real_
  }
  years <- get_start_year(data):get_end_year(data)
  components <- list()
  for (fleet in fleet_names) {
    fleet_rows <- dplyr::filter(data_rows, .data[["fleet"]] %in% .env[["fleet"]])
    has_catch <- "catch" %in% fleet_rows[["type"]]
    data_types <- intersect(names(observation_types()), fleet_rows[["type"]])
    for (data_type in data_types) {
      rows <- dplyr::filter(fleet_rows, .data[["type"]] == data_type)
      keys <- component_keys(rows, categories)
      for (key_row in seq_len(nrow(keys))) {
        key <- keys[key_row, , drop = FALSE]
        component <- new_component(
          rows, key, fleet, data_type, has_catch, categories, years
        )
        # A name is the levels without their axes, so 2 data sets can share
        # it, and the second would replace the first.
        name <- component[["name"]]
        if (name %in% names(components)) {
          axis_columns <- paste(axes, collapse = ", ")
          cli::cli_abort(c(
            "x" = "Fleet {.val {fleet}} has 2 {.val {data_type}} data sets
            named {.val {name}}, with the levels
            {.val {axis_key(components[[name]][['key']], axes)}} and
            {.val {axis_key(key, axes)}}.",
            "i" = "A data set is named by its levels, without the axis names.
            Give levels on different axes different names, such as
            {.val area_1} and {.val pattern_1}.",
            "i" = "Check the levels with {.code dplyr::distinct(get_data(data),
            fleet, type, {axis_columns})}."
          ))
        }
        components[[name]] <- component
      }
    }
  }
  components
}

#' The distinct sets of axis levels of a fleet's data of 1 type
#'
#' FIMSFrame() fills missing years with -999 rows that have NA on every
#' axis. When the data have levels, those rows belong to no component and
#' are dropped here, and each component fills its own missing years.
#' @noRd
component_keys <- function(rows, categories) {
  axes <- names(categories)
  if (length(axes) == 0) {
    return(tibble::tibble(.rows = 1))
  }
  levels <- rows[axes]
  is_fill <- rows[["observed"]] == -999 &
    rowSums(!is.na(as.matrix(levels))) == 0
  if (any(!is.na(as.matrix(levels)))) {
    levels <- levels[!is_fill, , drop = FALSE]
  }
  keys <- dplyr::distinct(levels)
  first_category <- vapply(seq_len(nrow(keys)), function(row) {
    min(c(categories_covered(categories, keys[row, ]), Inf))
  }, numeric(1))
  keys[order(rowSums(!is.na(as.matrix(keys))), first_category), , drop = FALSE]
}

#' 1 data component
#' @noRd
new_component <- function(rows, key, fleet, data_type, has_catch, categories,
                          years) {
  axes <- names(categories)
  is_key <- rep(TRUE, nrow(rows))
  for (axis in axes) {
    is_key <- is_key & rows[[axis]] %in% key[[axis]]
  }
  rows <- rows[is_key, , drop = FALSE]
  levels <- unlist(key[1, ], use.names = FALSE)
  levels <- levels[!is.na(levels)]
  entry <- observation_types()[[data_type]]
  source <- entry[["source"]]
  if (source == "fleet") {
    source <- if (has_catch) "catch" else "survey"
  }
  fractions <- unique(stats::na.omit(rows[["fraction"]]))
  if (length(fractions) > 1 || (source == "catch" && length(fractions) > 0) ||
    any(fractions < 0 | fractions >= 1)) {
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} {.val {data_type}} data
      {.val {levels}} have the fractions {.val {fractions}}.",
      "i" = "Each survey data set is read at 1 fraction of the year, from 0
      up to but not including 1. Catch and compositions of catch are over the
      whole year and take no fraction.",
      "i" = "Check the rows with {.code dplyr::distinct(get_data(data),
      fleet, type, fraction)}."
    ))
  }
  covered <- categories_covered(categories, key)
  list(
    name = make.names(paste(c(fleet, data_type, levels), collapse = "_")),
    nll_label = paste(
      c(fleet, entry[["label"]], levels),
      collapse = "_"
    ),
    fleet = fleet,
    data_type = data_type,
    key = key,
    categories = covered,
    source = source,
    fraction = if (source == "catch") NA_real_ else c(fractions, 0)[1],
    rows = rows
  )
}

# Reading each component's data ------------------------------------------------

#' The data the fleet-level quantities read: rows with no axis levels
#'
#' Each fleet's catch, index and compositions in the report are summed over
#' every category, and are compared with the data rows that have NA on
#' every axis. Rows with levels are read by their own component.
#'
#' @param data A FIMSFrame.
#' @param axes The axes of the partition.
#' @return The FIMSFrame without observation rows that have axis levels.
#' @noRd
pooled_frame <- function(data, axes) {
  rows <- get_data(data)
  if (length(axes) == 0) {
    return(data)
  }
  has_level <- rowSums(!is.na(as.matrix(rows[intersect(axes, names(rows))]))) > 0
  is_observation <- rows[["type"]] %in% names(observation_types())
  data@data <- rows[!(is_observation & has_level), ]
  data
}

#' A component's own data, as a FIMSFrame the data readers take
#'
#' Its rows, with missing years, ages and length bins filled with -999 as
#' FIMSFrame() fills a fleet's data (by the data type's `layout`), and every
#' row that is not an observation.
#'
#' @param data A FIMSFrame.
#' @param component 1 data component.
#' @param length_bins The fleet's length bins.
#' @noRd
component_frame <- function(data, component, length_bins) {
  rows <- get_data(data)
  data_type <- component[["data_type"]]
  component_rows <- component[["rows"]]
  years <- get_start_year(data):get_end_year(data)
  missing <- switch(observation_types()[[data_type]][["layout"]],
    year = create_missing_data(
      component_rows,
      timings = years, types = data_type
    ),
    year_age = create_missing_data(
      component_rows,
      bins = get_ages(data), timings = years, column = "age",
      types = data_type
    ),
    year_length = create_missing_data(
      component_rows,
      bins = length_bins, timings = years, column = "length",
      types = data_type
    ),
    keyed = component_rows[0, ]
  )
  for (axis in names(component[["key"]])) {
    missing[[axis]] <- component[["key"]][[axis]]
  }
  sort_order <- intersect(
    c("fleet", "type", "timing", "age", "length"), names(rows)
  )
  data@data <- dplyr::bind_rows(
    rows[!rows[["type"]] %in% names(observation_types()), ],
    component_rows, missing
  ) |>
    dplyr::arrange(!!!rlang::syms(sort_order))
  data
}

#' Each component's data, read as its fleet's data are read
#'
#' @param components The data components.
#' @param data A FIMSFrame.
#' @param parameters The parameter tibble.
#' @param fleets The fleets' data from initialize_model_data(), read from
#'   the data with no axis levels.
#' @return The components, each with its `fleet_data` (the fleet's settings
#'   with the component's observations) and its `likelihood` (1 entry of
#'   the model data's likelihoods, named by the component).
#' @noRd
read_components <- function(components, data, parameters, fleets) {
  lapply(components, function(component) {
    fleet <- component[["fleet"]]
    fleet_level <- fleets[[fleet]]
    frame <- component_frame(data, component, fleet_level[["length_bins"]])
    fleet_data <- initialize_fleet(
      frame, parameters, fleet, fleet_level[["length_bins"]],
      edges = NULL,
      rebin = if (utils::hasName(fleet_level, "rebin_weights")) {
        fleet_level[["rebin_weights"]]
      }
    )
    # The fleet's settings, not the component's: the component's data hold
    # 1 type only.
    for (setting in c("has_catch", "length_bin_midpoints")) {
      if (utils::hasName(fleet_level, setting)) {
        fleet_data[[setting]] <- fleet_level[[setting]]
      }
    }
    likelihood <- initialize_likelihoods(frame, fleet, fleet_data)[[1]]
    likelihood[["name"]] <- component[["name"]]
    likelihood[["data_type"]] <- component[["data_type"]]
    likelihood[["nll_label"]] <- component[["nll_label"]]
    component[["fleet_data"]] <- fleet_data
    component[["likelihood"]] <- likelihood
    component
  })
}
