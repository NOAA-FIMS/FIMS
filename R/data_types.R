# Observations: data types and data components
#
# A data component is the data rows that 1 likelihood scores: 1 fleet, 1
# data type and 1 level on each axis (NA sums over the axis). With no axes
# it is 1 fleet's data of 1 type.

# Data types ------------------------------------------------------------------
#
# A data type is the `type` of the data rows the model fits, such as
# "index". Each has its own file, R/data_type_<type>.R, with the function
# that reads it and, below that function, its entry, `<type>_data_type`.
# The entries of its retained and discarded data sets, such as
# `age_comp_retained`, are in the same file. The model reads the entry, not
# the type's name. observation_types() lists the entries, and
# check_observation_types() checks them. A new data type is 1 file and 1
# line in observation_types(). Also add it to data-raw/fims_input_types.R,
# the list of data types users see.
#
# Catch and composition rows can also give a `disposition`, the part of the
# catch they measure: "retained", the catch kept, or "discarded", the catch
# returned to the water, alive or dead. NA is all of the catch. The rows of
# 1 fleet, type and disposition are 1 data set, whose type is the `type`
# with the disposition after it, such as "catch_retained" or
# "age_comp_discarded" (data_set_type()). A catch row with a disposition and
# a unit in `share_units` is a share of the catch, such as the share
# discarded, and its data set type ends in "_proportion", such as
# "catch_discarded_proportion".
#
# Each data set type has its entry here, so entries such as catch_retained,
# age_comp_discarded and catch_discarded_proportion are for rows with a
# disposition. Users never give those names as a `type`, and FIMSFrame()
# stops for them. The steps to add
# a disposition are in "Adding a data type" in
# vignettes/adding-new-module.Rmd.
#
# Each entry has these fields:
# - `label`: its label in nll_components, after the fleet.
# - `source`: where the expected values read numbers on the schedule core.
#   "survey" is an observe event at the time of the data set in each year
#   (0 for a bare year), reading q * selectivity * numbers. Fleets with
#   "survey" data estimate q by default. "catch" is the catch the fleet
#   takes over its fishing window of the year. "fleet" is "catch" for a
#   fleet with catch data, of any disposition, and "survey" otherwise, so a
#   fishery's compositions come from its catch. Compositions of the
#   retained or discarded catch are "catch", as only catch has those parts.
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
#   in R/core_model.R). OSA residuals are by year, so the layout must be "year".
# - `keys`: NULL, or the names of data columns besides `data_columns`
#   (R/setup_partition.R) that its rows need, such as the birth year of a kin
#   pair. FIMSFrame() stops when a row of the type has no value in one. A key is
#   never an axis, and rows of other types can hold NA in it. Only a "keyed"
#   layout has keys, as the others have 1 value per year, age or length bin.
# - `read`: the function that reads 1 fleet's data set. It takes `data` (a
#   FIMSFrame), `fleet`, `data_type` and `fleet_data` (the fleet's entry from
#   initialize_fleet()). It returns a list with `observed` (a vector, or a
#   matrix with 1 row per year, or per year and length bin for conditional
#   age-at-length), `rows` (the data rows, in the order the uncertainty
#   column is read) and `positions` (where each row's value falls in
#   `c(t(observed))`, year by year). simulate_fims() and get_estimates()
#   find each value's row with them.
# - `expected`: NULL when the model's fleet predictions already make its
#   expected values, as for the types in FIMS. Otherwise the
#   function that makes them (data_type_predictions()).
# - `quantities`: NULL without `expected`. Otherwise the name and dimension
#   of each quantity `expected` returns, as in quantity_dimensions
#   (R/output_report.R). The dimension "observations" has 1 value per
#   observation, labeled with the year, age and length of its row. A likelihood
#   on the log scale reads `log_<name>`. Return `<name>` on the natural scale
#   too, and get_estimates() puts the data on its rows, as it does for the
#   index.

#' The data types the model fits, by data type
#'
#' Each entry is in the file of its type, R/data_type_<type>.R. The order
#' is the order of a fleet's data components in nll_components.
#'
#' @return A list of entries named by data type.
#' @noRd
observation_types <- function() {
  list(
    index = index_data_type,
    catch = catch_data_type,
    catch_retained = catch_retained_data_type,
    catch_discarded = catch_discarded_data_type,
    catch_retained_proportion = catch_retained_proportion_data_type,
    catch_discarded_proportion = catch_discarded_proportion_data_type,
    age_comp = age_comp_data_type,
    age_comp_retained = age_comp_retained_data_type,
    age_comp_discarded = age_comp_discarded_data_type,
    length_comp = length_comp_data_type,
    length_comp_retained = length_comp_retained_data_type,
    length_comp_discarded = length_comp_discarded_data_type,
    conditional_age_at_length = conditional_age_at_length_data_type,
    conditional_age_at_length_retained =
      conditional_age_at_length_retained_data_type,
    conditional_age_at_length_discarded =
      conditional_age_at_length_discarded_data_type
  )
}

#' The values of `disposition` each data type takes, besides NA
#'
#' NA is all of the catch. A data type not listed takes NA only.
#' @noRd
data_dispositions <- list(
  catch = c("retained", "discarded"),
  age_comp = c("retained", "discarded"),
  length_comp = c("retained", "discarded"),
  conditional_age_at_length = c("retained", "discarded")
)

#' The units of a share of the catch
#'
#' A catch row with a disposition and 1 of these units is the share of the
#' catch its disposition names, from 0 to 1, such as the share discarded:
#' of the catch weight ("proportion_mt") or of the fish caught
#' ("proportion_number").
#' @noRd
share_units <- c("proportion_mt", "proportion_number")

#' The data set type of each data row
#'
#' The row's `type`, with its `disposition` after it when it has one, such
#' as "catch_retained" for catch rows with the disposition "retained", and
#' "_proportion" after that for a share (`share_units`), such as
#' "catch_retained_proportion". The rows of 1 fleet and 1 data set type are
#' 1 data set.
#'
#' @param rows Data rows, with `type` and `unit` columns and optionally a
#'   `disposition` column.
#' @return A character vector, 1 value per row.
#' @noRd
data_set_type <- function(rows) {
  disposition <- rows[["disposition"]]
  if (is.null(disposition)) {
    return(rows[["type"]])
  }
  is_share <- !is.na(disposition) & rows[["unit"]] %in% share_units
  dplyr::case_when(
    is.na(disposition) ~ rows[["type"]],
    is_share ~ paste(rows[["type"]], disposition, "proportion", sep = "_"),
    .default = paste(rows[["type"]], disposition, sep = "_")
  )
}

#' Where the expected value of each data row comes from: "catch" or "survey"
#'
#' The `source` of its data set type (observation_types()), with "fleet" read
#' as "catch" for a fleet with catch rows and "survey" otherwise, as
#' new_component() reads it. Rows that are not observations give NA.
#'
#' @param rows Data rows.
#' @param data The data the rows come from, to find the fleets with catch
#'   rows.
#' @noRd
row_sources <- function(rows, data) {
  types <- observation_types()
  set_types <- data_set_type(rows)
  sources <- vapply(set_types, function(set_type) {
    if (set_type %in% names(types)) {
      types[[set_type]][["source"]]
    } else {
      NA_character_
    }
  }, character(1), USE.NAMES = FALSE)
  catch_fleets <- unique(data[["fleet"]][data[["type"]] %in% "catch"])
  has_catch <- rows[["fleet"]] %in% catch_fleets
  dplyr::case_when(
    sources %in% "fleet" & has_catch ~ "catch",
    sources %in% "fleet" ~ "survey",
    .default = sources
  )
}

#' The time of data rows within their year, as a fraction of the year
#'
#' `timing` minus `year`, rounded to 10 decimal places. In floating point,
#' 2000.3 - 2000 is 0.2999999999999545, and a survey at the same time each
#' year should read at the same fraction each year.
#'
#' @param timing,year Columns of FIMSFrame data.
#' @noRd
fraction_of_year <- function(timing, year) {
  round(timing - year, 10)
}

#' The fishing windows the catch rows give
#'
#' A catch row with a value covers its fleet's window: from its `timing` up
#' to its `timing_end`, or the whole year with no `timing_end`. A -999 row
#' gives a window only when it gives a time, a `timing_end` or a `timing`
#' within the year, as a missing catch says nothing about when the fleet
#' fished.
#'
#' @param rows Data rows with `year` and `timing_end`.
#' @return A tibble with 1 row per catch row that gives a window: `fleet`,
#'   `year`, and `start` and `end` as fractions of the year, equal for a
#'   pulse.
#' @noRd
catch_window_rows <- function(rows) {
  amounts <- rows[data_set_type(rows) %in% catch_amount_types, ]
  start <- fraction_of_year(amounts[["timing"]], amounts[["year"]])
  end <- dplyr::coalesce(
    fraction_of_year(amounts[["timing_end"]], amounts[["year"]]), 1
  )
  gives_window <- !amounts[["observed"]] %in% c(-999, NA) | start > 0 |
    !is.na(amounts[["timing_end"]])
  tibble::tibble(
    fleet = amounts[["fleet"]], year = amounts[["year"]],
    start = start, end = end
  )[gives_window, ]
}

#' Each fleet's fishing window in each year with catch data
#'
#' Each year takes the window its catch rows give (catch_window_rows()). A
#' year whose rows give none, such as a year with only -999 catch or a year
#' added with `years` to project, takes the window of the year before, or of
#' the fleet's first year with a window when the gap comes first. So a fleet
#' that fishes in a season keeps it. A fleet with no window in any year
#' fishes the whole year. FIMSFrame() has checked that a fleet's rows give
#' at most 1 window a year, and filled each model year with catch rows.
#'
#' @param rows Data rows with `year` and `timing_end`.
#' @return A tibble with 1 row per fleet and year with catch data (amounts,
#'   shares, or compositions): `fleet`, `year`, `start`, and `end`.
#' @noRd
catch_windows <- function(rows) {
  catch_rows <- rows[row_sources(rows, rows) %in% "catch", ]
  dplyr::distinct(catch_rows, .data[["fleet"]], .data[["year"]]) |>
    dplyr::left_join(
      dplyr::distinct(catch_window_rows(rows)),
      by = c("fleet", "year")
    ) |>
    dplyr::group_by(dplyr::across(dplyr::all_of("fleet"))) |>
    dplyr::arrange(.data[["year"]], .by_group = TRUE) |>
    tidyr::fill(dplyr::all_of(c("start", "end")), .direction = "downup") |>
    dplyr::ungroup() |>
    dplyr::mutate(
      start = dplyr::coalesce(.data[["start"]], 0),
      end = dplyr::coalesce(.data[["end"]], 1)
    )
}

#' A survey data set's time within each model year
#'
#' @param rows The rows of 1 data set, with 1 time a year (validate_timing()).
#' @param years The model years.
#' @return 1 fraction of the year per model year, `timing` minus `year`, or
#'   NA in a year with no rows, which time_years_without_rows() fills.
#' @noRd
survey_times <- function(rows, years) {
  fraction_of_year(rows[["timing"]], rows[["year"]])[
    match(years, rows[["year"]])
  ]
}

#' Each survey data set's time in the years it has no data
#'
#' A fleet's data sets with no axis levels are reported as the fleet's, so
#' they share 1 time each year, the fleet's time, which sets its primary read
#' (survey_reads()). In each year, it is the time of their data, else of its
#' index by level, from its first level with data where the levels differ.
#' In a year with neither, it is the time of the missing rows, -999 or NA,
#' of its index, then of its other data sets with no levels, such as the
#' -999 rows FIMSFrame() adds. With none, it is the time of the year before,
#' or of the next year with a time when the gap comes first.
#'
#' A data set with no levels takes the fleet's time in each year it has no
#' data, such as a year with no conditional age at length, which FIMSFrame()
#' does not fill. A data set with levels, such as 1 by sex, takes the time of
#' its missing rows in a year with no data, else its time in the year before,
#' or in the next year with a time when the gap comes first.
#'
#' @param components The data components, with NA `fractions` where a survey
#'   data set has no data (survey_times()).
#' @param years The model years.
#' @return The components with a time in each year and the label of their
#'   survey read (survey_read_label()).
#' @noRd
time_years_without_rows <- function(components, years) {
  fill_years <- function(times) {
    times <- tibble::tibble(time = times) |>
      tidyr::fill("time", .direction = "downup")
    dplyr::coalesce(times[["time"]], 0)
  }
  fleets <- vapply(components, `[[`, character(1), "fleet")
  is_survey <- vapply(components, function(component) {
    component[["source"]] == "survey"
  }, logical(1))
  has_levels <- vapply(components, function(component) {
    any(!is.na(unlist(component[["key"]])))
  }, logical(1))
  for (fleet in unique(fleets[is_survey])) {
    fleet_sets <- names(components)[is_survey & fleets == fleet]
    types <- vapply(components[fleet_sets], `[[`, character(1), "data_type")
    index_sets <- fleet_sets[types == "index"]
    pooled_sets <- fleet_sets[!has_levels[fleet_sets]]
    # The pooled index first, as it sets the primary read (survey_reads()).
    pooled_sets <- unique(c(intersect(index_sets, pooled_sets), pooled_sets))
    missing_times <- lapply(components[fleet_sets], function(component) {
      rows <- component[["rows"]]
      is_missing <- rows[["observed"]] %in% c(-999, NA)
      survey_times(rows[is_missing, , drop = FALSE], years)
    })
    data_times <- lapply(components[fleet_sets], `[[`, "fractions")
    # Data come before missing rows, as FIMSFrame() times the -999 rows it
    # adds without knowing the axes (time_survey_fill_rows()). Where 2 data
    # sets differ, the first is taken. schedule_model_inputs() stops when
    # they have no levels, and an index by level keeps its own times.
    fleet_times <- c(
      data_times[pooled_sets], data_times[index_sets],
      missing_times[index_sets], missing_times[pooled_sets]
    ) |>
      purrr::reduce(dplyr::coalesce) |>
      fill_years()
    for (name in fleet_sets) {
      times <- components[[name]][["fractions"]]
      times <- if (name %in% pooled_sets) {
        dplyr::coalesce(times, fleet_times)
      } else {
        dplyr::coalesce(times, missing_times[[name]])
      }
      components[[name]][["fractions"]] <- fill_years(times)
      components[[name]][["read"]] <- survey_read_label(
        fleet, components[[name]][["fractions"]]
      )
    }
  }
  components
}

#' Data rows with their data set type in `type`
#'
#' For code that sorts a fleet's catch by disposition: `type` becomes the
#' data set type (data_set_type()), such as "catch_retained", and
#' `disposition` is dropped.
#'
#' @param rows Data rows.
#' @noRd
with_data_set_types <- function(rows) {
  rows[["type"]] <- data_set_type(rows)
  rows[["disposition"]] <- NULL
  rows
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

#' The quantities of the data types' own expected values
#'
#' @return A named character vector: the dimension of each quantity, named
#'   by the quantity, or NULL when no data type makes its own.
#' @noRd
data_type_quantities <- function() {
  unlist(unname(lapply(observation_types(), `[[`, "quantities")))
}

#' The key columns of the data types
#'
#' @return The names of the columns in the `keys` of any data type.
#' @noRd
data_type_keys <- function() {
  unique(unlist(lapply(observation_types(), `[[`, "keys")))
}

#' The data rows of 1 fleet and 1 data set type
#'
#' @param data A FIMSFrame.
#' @param fleet The fleet name.
#' @param data_type The data set type (data_set_type()).
#' @return The rows, in the order of the data.
#' @noRd
data_type_rows <- function(data, fleet, data_type) {
  dplyr::filter(
    get_data(data),
    .data[["fleet"]] %in% .env[["fleet"]],
    data_set_type(
      dplyr::pick(dplyr::any_of(c("type", "disposition", "unit")))
    ) == .env[["data_type"]]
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
#' and `fleet_data`, and an expected-value function takes `data_set` and
#' `state`. Labels and the names of the quantities must be unique, as
#' nll_components and the report find them by name.
#'
#' @param types A list of data type entries, named by data type.
#' @noRd
check_observation_types <- function(types = observation_types()) {
  layouts <- c("year", "year_age", "year_length", "keyed")
  dimensions <- c(unique(quantity_dimensions), "observations")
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
    keys <- entry[["keys"]]
    if (!is.null(keys) && (!is.character(keys) ||
      any(keys %in% c(data_columns, partition_reserved_names)))) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: {.var keys} is not a character vector, or names a
        column in {.var data_columns} or {.var partition_reserved_names}."
      ))
    }
    if (!is.null(keys) && !identical(entry[["layout"]], "keyed")) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: {.var keys} is given, but the layout is not
        {.val keyed}."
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
    expected <- entry[["expected"]]
    quantities <- entry[["quantities"]]
    if (!is.null(expected) && (!is.function(expected) ||
      !identical(names(formals(expected)), c("data_set", "state")))) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: {.var expected} is not a function with the arguments
        {.arg data_set} and {.arg state}."
      ))
    }
    if (is.null(expected) != is.null(quantities)) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: only 1 of {.var expected} and {.var quantities} is
        given."
      ))
    }
    if (!is.null(quantities) && (!is.character(quantities) ||
      !rlang::is_named(quantities) || !all(quantities %in% dimensions))) {
      problems <- c(problems, cli::format_inline(
        "{data_type}: {.var quantities} is not a named vector with the
        values {.or {.val {dimensions}}}."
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
  quantity_names <- unlist(lapply(types, function(entry) {
    names(entry[["quantities"]])
  }))
  repeated <- unique(c(
    quantity_names[duplicated(quantity_names)],
    intersect(quantity_names, names(quantity_dimensions))
  ))
  if (length(repeated) > 0) {
    problems <- c(problems, cli::format_inline(
      "The quantit{?y/ies} {.val {repeated}} {?is/are} made more than once."
    ))
  }
  if (length(problems) > 0) {
    cli::cli_abort(c(
      stats::setNames(problems, rep("x", length(problems))),
      "i" = "See \"Data types\" in {.file R/data_types.R}."
    ))
  }
  invisible(TRUE)
}

#' Add a data type's own expected values to the predictions of its data set
#'
#' A data type with an `expected` function makes its own expected values
#' (see "Data types" above). The schedule core calls this for each data set
#' after its fleet predictions. The function is given the data set (1 entry
#' of the model data's `likelihoods`) and `state`, a list with:
#' - `years` and `ages`: the model years and ages. In the matrices below,
#'   rows are years and columns are ages.
#' - `fleet`: catch_numbers_at_age, catch_weight_at_age, index_numbers_at_age
#'   and index_weight_at_age of the data set's fleet, in the model years.
#' - `population`: numbers_at_age, biomass and spawning_biomass, with 1 more
#'   year for the start of the year after the last model year.
#' - `biology`: mortality_M, mortality_F and mortality_Z in the model years,
#'   and proportion_mature_at_age and weight_at_age with 1 more year.
#'   proportion_mature_at_age is at the spawning time and weight_at_age at
#'   the start of the year.
#'
#' The state is that of the data set's categories. A data set with no axis
#' levels covers the whole population. A data set by axis level, such as
#' females, gets the state of its own categories
#' (schedule_data_type_predictions()). Numbers and biomass are sums over its
#' categories, and rates, proportions and weights are means weighted by
#' numbers at age at the start of the year.
#'
#' The function runs on the RTMB tape, so it keeps AD values (no as.numeric()
#' or branching on them).
#'
#' @param predictions The predictions of the data set: those of its
#'   categories.
#' @param data_set 1 entry of the model data's likelihoods.
#' @param model_data The `model_data` element of initialize_fims().
#' @param population,biology The population quantities and the biology of
#'   the data set's categories, with at least the names above.
#' @return `predictions`, with the data type's quantities added by the names
#'   in its `quantities`.
#' @noRd
data_type_predictions <- function(predictions, data_set, model_data,
                                  population, biology) {
  expected <- observation_types()[[data_set[["data_type"]]]][["expected"]]
  if (is.null(expected)) {
    return(predictions)
  }
  state <- list(
    years = model_data[["start_year"]] + seq_len(model_data[["n_years"]]) - 1,
    ages = model_data[["ages"]],
    fleet = predictions[c(
      "catch_numbers_at_age", "catch_weight_at_age", "index_numbers_at_age",
      "index_weight_at_age"
    )],
    population = population[c("numbers_at_age", "biomass", "spawning_biomass")],
    biology = biology[c(
      "mortality_M", "mortality_F", "mortality_Z", "proportion_mature_at_age",
      "weight_at_age"
    )]
  )
  c(predictions, expected(data_set = data_set, state = state))
}

#' The data components: 1 per fleet, data set type and set of axis levels
#'
#' Components are in order by fleet, then by data set type (data_set_type())
#' in the order of observation_types(), then by the first category each
#' covers.
#'
#' @param data A FIMSFrame.
#' @param categories The category table.
#' @param fleet_names The fleets of the model, in order.
#' @return A named list of components. Each has its `name` (the data set
#'   name densities read), `nll_label`, `fleet`, `data_type`, `key` (a 1-row
#'   tibble of levels by axis), `categories` (rows of the category table),
#'   `source` ("catch" or "survey"), `fractions` (its time in each model
#'   year, NULL for catch), `read` (the label of its survey read, NULL for
#'   catch) and `rows`
#'   (its data rows as given).
#' @noRd
observation_components <- function(data, categories, fleet_names) {
  axes <- names(categories)
  data_rows <- get_data(data)
  for (axis in setdiff(axes, names(data_rows))) {
    data_rows[[axis]] <- NA_character_
  }
  years <- get_start_year(data):get_end_year(data)
  components <- list()
  for (fleet in fleet_names) {
    fleet_rows <- dplyr::filter(data_rows, .data[["fleet"]] %in% .env[["fleet"]])
    has_catch <- "catch" %in% fleet_rows[["type"]]
    data_set_types <- data_set_type(fleet_rows)
    data_types <- intersect(names(observation_types()), data_set_types)
    for (data_type in data_types) {
      rows <- dplyr::filter(
        fleet_rows,
        .env[["data_set_types"]] == .env[["data_type"]]
      )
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
  time_years_without_rows(components, years)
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
  # A survey data set is read at its time in each year, which can differ by
  # year. Data of the catch read the fleet's catch over its fishing window.
  # A missing row, -999 or NA, gives its time only in a year with no data.
  # FIMSFrame() times the -999 rows it adds without knowing the axes, so
  # they must not override data. Those years, and the read, are set with the
  # fleet's other data sets (time_years_without_rows()).
  is_missing <- rows[["observed"]] %in% c(-999, NA)
  fractions <- if (source == "survey") {
    survey_times(rows[!is_missing, , drop = FALSE], years)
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
    fractions = fractions,
    read = NULL,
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
#' FIMSFrame() fills a year with no rows of a fleet's data set type
#' (data_set_type()) with -999 and NA on every axis. When the data set is
#' given only by level, such as retained catch by sex in some years, those
#' -999 rows are all its rows with no levels. component_keys() leaves them
#' out of every component. They are left out here too, so the fleet has no
#' data of that type summed over categories, as when every year is given by
#' level.
#'
#' @param data A FIMSFrame.
#' @param axes The axes of the partition.
#' @return The FIMSFrame without the observation rows that have axis levels,
#'   and without a fleet's rows of a data set type given by level when its
#'   rows with no levels are all -999.
#' @noRd
pooled_frame <- function(data, axes) {
  rows <- get_data(data)
  if (length(axes) == 0) {
    return(data)
  }
  has_level <- rowSums(!is.na(as.matrix(rows[intersect(axes, names(rows))]))) > 0
  is_observation <- rows[["type"]] %in% names(observation_types())
  is_fill_only <- dplyr::tibble(
    fleet = rows[["fleet"]], type = data_set_type(rows),
    has_level = has_level, is_missing = rows[["observed"]] %in% -999
  ) |>
    dplyr::mutate(
      is_fill_only = any(.data[["has_level"]]) &
        all(.data[["has_level"]] | .data[["is_missing"]]),
      .by = dplyr::all_of(c("fleet", "type"))
    ) |>
    dplyr::pull("is_fill_only")
  data@data <- rows[!(is_observation & (has_level | is_fill_only)), ]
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
  # The `type` of the rows, such as "catch" for a "catch_retained" data set.
  row_type <- unique(component_rows[["type"]])
  years <- get_start_year(data):get_end_year(data)
  missing <- switch(observation_types()[[data_type]][["layout"]],
    year = create_missing_data(
      component_rows,
      timings = years, types = row_type
    ),
    year_age = create_missing_data(
      component_rows,
      bins = get_ages(data), timings = years, column = "age",
      types = row_type
    ),
    year_length = create_missing_data(
      component_rows,
      bins = length_bins, timings = years, column = "length",
      types = row_type
    ),
    keyed = component_rows[0, ]
  )
  for (axis in names(component[["key"]])) {
    missing[[axis]] <- component[["key"]][[axis]]
  }
  sort_order <- intersect(
    c("fleet", "type", "year", "age", "length"), names(rows)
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
      derived_key_edges = fleet_level[["derived_key_edges"]],
      bin_key = fleet_level[["population_to_fleet_key"]]
    )
    # The fleet's setting, not the component's: the component's data hold
    # 1 type only.
    if (utils::hasName(fleet_level, "has_catch")) {
      fleet_data[["has_catch"]] <- fleet_level[["has_catch"]]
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
