# Helpers for the tests of partitions and the schedule core ----
# data_big with an axis column, and parameter tibbles for models with axes.
# The tests run the schedule core with
# withr::local_options(fims.core = "schedule").

#' Data with an axis column, all NA, and fecundity at age by category
#'
#' Observations are pooled over the axis (NA), so a model with the axis fits
#' the same data as the model without it.
#'
#' @param axis The axis name.
#' @param fecundity A named list with 1 multiplier of weight at age per level:
#'   fecundity at age is weight at age times the multiplier.
#' @param data A data frame for FIMSFrame() with weight at age.
#' @return A data frame for FIMSFrame().
data_with_axis <- function(axis = "sex",
                           fecundity = list(female = 1, male = 0),
                           data = data_big) {
  data[[axis]] <- NA_character_
  weight_rows <- dplyr::filter(data, type == "weight_at_age")
  fecundity_rows <- purrr::imap(fecundity, \(multiplier, level) {
    weight_rows |>
      dplyr::mutate(
        type = "fecundity_at_age", observed = observed * multiplier,
        "{axis}" := level
      )
  }) |>
    dplyr::bind_rows()
  dplyr::bind_rows(data, fecundity_rows)
}

#' Rows of a population parameter by category, from its rows with no axes
#'
#' @param parameters The parameter tibble, with a partition.
#' @param label The label, such as "init_naa".
#' @param axis The axis.
#' @param change A function of the rows' values and a level that gives the
#'   level's values.
#' @param module_name The module of the label, such as "NaturalMortality" for
#'   "M".
split_population_rows <- function(parameters, label, axis, change,
                                  module_name = "Population") {
  rows <- dplyr::filter(
    parameters, module_name == .env[["module_name"]], label == .env[["label"]]
  )
  levels <- unique(stats::na.omit(
    parameters[[axis]][parameters[["module_name"]] %in% "Partition"]
  ))
  split_rows <- purrr::map(levels, \(level) {
    dplyr::mutate(rows, value = change(value, level), "{axis}" := level)
  }) |>
    dplyr::bind_rows()
  dplyr::filter(
    parameters,
    !(module_name == .env[["module_name"]] & label == .env[["label"]])
  ) |>
    dplyr::bind_rows(split_rows)
}

#' A model that is the 1-level model split evenly across levels
#'
#' Each level gets an equal share of the recruits and the initial numbers,
#' the same biology and fleets, and the 1-level model's proportion female.
#' Free initial numbers share 1 estimate per age across levels, so the model
#' has the same parameters as the model with no axes. Equilibrium initial
#' numbers are split with the recruits, by the unfished numbers of each
#' level.
#'
#' @param parameters The parameter tibble with no partition.
#' @param axis,levels The axis and its levels.
uniform_partition <- function(parameters, axis = "sex",
                              levels = c("female", "male")) {
  n_levels <- length(levels)
  shares <- stats::setNames(rep(1 / n_levels, n_levels), levels)
  parameters |>
    FIMS:::add_process_columns() |>
    add_partition(!!axis := levels) |>
    add_recruitment_split(!!axis := shares) |>
    split_population_rows("init_naa", axis, \(value, level) {
      value / n_levels
    }, module_name = "InitialNumbers") |>
    dplyr::mutate(map_group = dplyr::if_else(
      label %in% "init_naa", as.integer(age), map_group
    )) |>
    split_population_rows("proportion_female", axis, \(value, level) value)
}
