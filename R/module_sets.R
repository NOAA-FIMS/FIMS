# Module sets: each module is called once per distinct set of values
#
# Modules are written for 1 category and 1 year, whatever the axes of the
# model. With a partition, the categories that read the same parameter rows
# share 1 set, and the module is called once for the set. So 2 sexes with 1
# selectivity curve evaluate it once, and 2 curves evaluate it twice.
#
# A parameter's sets are found when the model is built (parameter_sets()).
# The model then reads each set's values by position (set_value()), in the
# shape the module expects: a matrix with 1 row per year, or a vector.

#' The sets of each parameter: the rows each category reads
#'
#' A category reads the rows whose levels cover it (NA covers every level),
#' and where 2 rows overlap, the more specific one (category_rows()).
#' Categories that read the same rows share 1 set.
#'
#' @param parameter_table The parameter table from initialize_parameters(),
#'   sorted as the RTMB parameters are.
#' @param categories The category table.
#' @return A named list by flat parameter name. Each has `set` (the set of
#'   each category), and by set `positions` (where its values are in the
#'   parameter, NULL for the whole parameter) and `shape` (the number of
#'   years and ages of a matrix by year, NULL for a vector). A parameter
#'   estimated on a log or logit scale has the same entry under its natural
#'   name too, such as "Selectivity.fleet1.sel_at_age", which the forms read
#'   (natural_parameters()).
#' @noRd
parameter_sets <- function(parameter_table, categories) {
  names <- unique(parameter_table[["name"]])
  sets <- lapply(stats::setNames(names, names), function(name) {
    rows <- parameter_table[parameter_table[["name"]] == name, ]
    rows_of_category <- category_rows(
      rows, categories, value_keys(rows)
    )[["rows"]]
    keys <- vapply(rows_of_category, paste, character(1), collapse = ",")
    set <- match(keys, unique(keys))
    first_category <- match(unique(keys), keys)
    # 1 set that reads every row is the whole parameter, in the shape
    # initialize_parameters() gave it.
    if (length(first_category) == 1 &&
      length(rows_of_category[[1]]) == nrow(rows)) {
      return(list(set = set, positions = list(NULL), shape = list(NULL)))
    }
    position <- value_position(rows, shape_parameter(rows))
    sets <- lapply(rows_of_category[first_category], function(set_rows) {
      bins <- row_bins(rows)
      set_rows <- set_rows[order(rows[["timing"]][set_rows], bins[set_rows])]
      set_table <- rows[set_rows, ]
      has_timing <- length(set_rows) > 0 && all(!is.na(set_table[["timing"]]))
      has_bin <- all(!is.na(bins[set_rows]))
      list(
        positions = position[set_rows],
        shape = if (has_timing) {
          c(
            dplyr::n_distinct(set_table[["timing"]]),
            if (has_bin) dplyr::n_distinct(bins[set_rows]) else 1
          )
        }
      )
    })
    list(
      set = set,
      positions = lapply(sets, `[[`, "positions"),
      shape = lapply(sets, `[[`, "shape")
    )
  })
  renamed <- parameter_table[
    parameter_table[["natural_name"]] != parameter_table[["name"]],
  ]
  renamed <- renamed[!duplicated(renamed[["natural_name"]]), ]
  sets[renamed[["natural_name"]]] <- sets[renamed[["name"]]]
  sets
}

#' The values of 1 set of a parameter, in the shape a module expects
#'
#' @param value The parameter's values.
#' @param sets The parameter's entry of parameter_sets().
#' @param set The set.
#' @noRd
set_value <- function(value, sets, set) {
  positions <- sets[["positions"]][[set]]
  if (is.null(positions)) {
    return(value)
  }
  shape <- sets[["shape"]][[set]]
  value <- value[positions]
  if (is.null(shape)) {
    return(value)
  }
  # Rows are in order of timing, then age, so fill by row (year).
  RTMB::matrix(value, shape[1], shape[2], byrow = TRUE)
}

#' The sets of a module: categories that read the same rows of every
#' parameter of the module
#'
#' @param values The module's parameters by label, such as
#'   `module_parameters$Selectivity$fleet1`.
#' @param prefix The start of their flat names, such as
#'   "Selectivity.fleet1".
#' @param sets The output of parameter_sets().
#' @param n_categories The number of categories.
#' @return A list with `set` (the module set of each category), `values`
#'   (by module set, the parameters by label) and `by_category` (by
#'   category, the parameters by label of its set). A module that is called
#'   once per set reads `values`, and maps its results to the categories with
#'   `set`.
#' @noRd
module_sets <- function(values, prefix, sets, n_categories) {
  flat_names <- paste(prefix, names(values), sep = ".")
  keys <- vapply(seq_len(n_categories), function(category) {
    paste(vapply(flat_names, function(name) {
      sets[[name]][["set"]][category]
    }, numeric(1)), collapse = ",")
  }, character(1))
  set <- match(keys, unique(keys))
  first_category <- match(unique(keys), keys)
  values_by_set <- lapply(first_category, function(category) {
    Map(function(value, name) {
      set_value(value, sets[[name]], sets[[name]][["set"]][category])
    }, values, flat_names)
  })
  list(
    set = set,
    values = values_by_set,
    # The same values, not copies, so no more is recorded on the tape.
    by_category = values_by_set[set]
  )
}
