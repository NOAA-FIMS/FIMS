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
# - `expected`: the function of the component's numbers at age that gives
#   its expected values (component_predictions() in R/step_year.R).
# - `likelihood`: the default likelihood, for documentation. The data's
#   uncertainty column names the one used.
observation_types <- list(
  index = list(
    source = "survey", expected = "catch_and_index", likelihood = "dlnorm"
  ),
  catch = list(
    source = "catch", expected = "catch_and_index", likelihood = "dlnorm"
  ),
  age_comp = list(
    source = "fleet", expected = "composition", likelihood = "dmultinom"
  ),
  length_comp = list(
    source = "fleet", expected = "composition", likelihood = "dmultinom"
  ),
  conditional_age_at_length = list(
    source = "fleet", expected = "composition", likelihood = "dmultinom"
  )
)

# The labels of the data components of nll_components.
data_type_labels <- c(
  catch = "catch", index = "index", age_comp = "agecomp",
  length_comp = "lengthcomp",
  conditional_age_at_length = "conditional_age_at_length"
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
#'   (its data rows, 1 per year and age or bin, -999 where missing).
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
        components[[component[["name"]]]] <- component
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
      c(fleet, data_type_labels[[data_type]], levels),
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
