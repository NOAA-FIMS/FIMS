# Observations: data types and data components
#
# A data component is the data rows that 1 likelihood scores: 1 fleet, 1
# data type and 1 level on each axis (NA sums over the axis). With no axes
# it is 1 fleet's data of 1 type, as in the catch-at-age model.
#
# observation_types (rule 8 of the backend scope) says, for each data type,
# where in the year its expected values read the population and which
# function computes them. A new data type is 1 entry here.

# Each data type's entry:
# - `source`: where the expected values read numbers. "survey" is an observe
#   event at the component's fraction of the year (0 when the data give
#   none), reading q * selectivity * numbers. "catch" is the catch the fleet
#   takes over the year. "fleet" is "catch" for a fleet with catch data and
#   "survey" otherwise, as in the catch-at-age model, where a fishery's
#   compositions come from its catch.
# - `expected`: the quantities its expected values come from. Every
#   component makes the catch, index and composition quantities of its fleet
#   (fleet_totals() and composition_predictions()), and the data's
#   uncertainty column names the one each density reads. FIMSFrame() checks
#   the units of the "composition" types.
# - `likelihood`: the default likelihood, for documentation. The data's
#   uncertainty column names the one used.
# - `reads_as`: the data type whose reader reads its rows (initialize_fleet()
#   and initialize_likelihoods() in R/model_data.R). A new data type with
#   the layout of an existing one reads as that one.
# - `label`: its label in nll_components, after the fleet.
observation_types <- list(
  index = list(
    source = "survey", expected = "catch_and_index", likelihood = "dlnorm",
    reads_as = "index", label = "index"
  ),
  catch = list(
    source = "catch", expected = "catch_and_index", likelihood = "dlnorm",
    reads_as = "catch", label = "catch"
  ),
  age_comp = list(
    source = "fleet", expected = "composition", likelihood = "dmultinom",
    reads_as = "age_comp", label = "agecomp"
  ),
  length_comp = list(
    source = "fleet", expected = "composition", likelihood = "dmultinom",
    reads_as = "length_comp", label = "lengthcomp"
  ),
  conditional_age_at_length = list(
    source = "fleet", expected = "composition", likelihood = "dmultinom",
    reads_as = "conditional_age_at_length",
    label = "conditional_age_at_length"
  )
)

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
    data_types <- intersect(names(observation_types), fleet_rows[["type"]])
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
  source <- observation_types[[data_type]][["source"]]
  if (source == "fleet") {
    source <- if (has_catch) "catch" else "survey"
  }
  fractions <- unique(stats::na.omit(rows[["fraction"]]))
  if (length(fractions) > 1 || (source == "catch" && length(fractions) > 0) ||
    any(fractions < 0 | fractions >= 1)) {
    cli::cli_abort(c(
      "x" = "Fleet {.val {fleet}} {.val {data_type}} data
      {.val {levels}} have the fractions {.val {fractions}}.",
      "i" = "In this version each survey data set is read at 1 fraction of
      the year, from 0 up to but not including 1. Catch and compositions of
      catch are over the whole year and take no fraction.",
      "i" = "Check the rows with {.code dplyr::distinct(get_data(data),
      fleet, type, fraction)}."
    ))
  }
  covered <- categories_covered(categories, key)
  list(
    name = make.names(paste(c(fleet, data_type, levels), collapse = "_")),
    nll_label = paste(
      c(fleet, observation_types[[data_type]][["label"]], levels),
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
  data@data <- rows[!(rows[["type"]] %in% names(observation_types) & has_level), ]
  data
}

#' A component's own data, as a FIMSFrame the data readers take
#'
#' Its rows, with missing years, ages and length bins filled with -999 as
#' FIMSFrame() fills a fleet's data, and every row that is not an
#' observation. Its rows are given the type they read as.
#'
#' @param data A FIMSFrame.
#' @param component 1 data component.
#' @param length_bins The fleet's length bins.
#' @noRd
component_frame <- function(data, component, length_bins) {
  rows <- get_data(data)
  reads_as <- observation_types[[component[["data_type"]]]][["reads_as"]]
  component_rows <- component[["rows"]]
  component_rows[["type"]] <- reads_as
  years <- get_start_year(data):get_end_year(data)
  missing <- switch(reads_as,
    index = ,
    catch = create_missing_data(component_rows, timings = years, types = reads_as),
    age_comp = create_missing_data(
      component_rows,
      bins = get_ages(data), timings = years, column = "age",
      types = "age_comp"
    ),
    length_comp = create_missing_data(
      component_rows,
      bins = length_bins, timings = years, column = "length",
      types = "length_comp"
    ),
    component_rows[0, ]
  )
  for (axis in names(component[["key"]])) {
    missing[[axis]] <- component[["key"]][[axis]]
  }
  sort_order <- intersect(
    c("fleet", "type", "timing", "age", "length"), names(rows)
  )
  data@data <- dplyr::bind_rows(
    rows[!rows[["type"]] %in% names(observation_types), ],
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
