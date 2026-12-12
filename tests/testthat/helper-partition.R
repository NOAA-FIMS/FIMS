# Helpers for the tests of partitions and the schedule core ----
# data_big with an axis column, and parameter tibbles for models with axes.
# The tests run the schedule core with
# withr::local_options(fims.core = "schedule").

#' data_big with an axis column, all NA, and fecundity at age by category
#'
#' Observations are pooled over the axis (NA), so a model with the axis fits
#' the same data as the model without it.
#'
#' @param axis The axis name.
#' @param fecundity A named list with 1 multiplier of weight at age per level:
#'   fecundity at age is weight at age times the multiplier.
#' @return A data frame for FIMSFrame().
data_with_axis <- function(axis = "sex",
                           fecundity = list(female = 1, male = 0)) {
  data <- data_big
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

#' Rows that give every fleet a multiplier of 1 in every category
#'
#' @param parameters The parameter tibble, with a partition.
#' @return The parameter tibble with 1 Fmort_multiplier row per fleet, NA on
#'   every axis.
add_fmort_multipliers <- function(parameters) {
  fleets <- unique(stats::na.omit(
    parameters[["fleet"]][parameters[["label"]] %in% "log_Fmort"]
  ))
  dplyr::bind_rows(parameters, tibble::tibble(
    module_name = "Fleet", fleet = fleets, label = "Fmort_multiplier",
    value = 1, estimation_type = "constant"
  ))
}

#' Rows of a Population parameter by category, from its rows with no axes
#'
#' @param parameters The parameter tibble, with a partition.
#' @param label The Population label, such as "log_init_naa".
#' @param axis The axis.
#' @param change A function of the rows' values and a level that gives the
#'   level's values.
split_population_rows <- function(parameters, label, axis, change) {
  rows <- dplyr::filter(
    parameters, module_name == "Population", label == .env[["label"]]
  )
  levels <- unique(stats::na.omit(
    parameters[[axis]][parameters[["module_name"]] %in% "Partition"]
  ))
  split_rows <- purrr::map(levels, \(level) {
    dplyr::mutate(rows, value = change(value, level), "{axis}" := level)
  }) |>
    dplyr::bind_rows()
  dplyr::filter(
    parameters, !(module_name == "Population" & label == .env[["label"]])
  ) |>
    dplyr::bind_rows(split_rows)
}

#' A 2-level model that is the 1-level model split evenly
#'
#' Each level gets half the recruits and half the initial numbers, the same
#' biology and fleets, and the 1-level model's proportion female. The initial
#' numbers share 1 estimate per age across levels, so the model has the same
#' parameters as the model with no axes.
#'
#' @param parameters The parameter tibble with no partition.
#' @param axis,levels The axis and its 2 levels.
uniform_partition <- function(parameters, axis = "sex",
                              levels = c("female", "male")) {
  shares <- stats::setNames(c(0.5, 0.5), levels)
  parameters |>
    FIMS:::add_process_columns() |>
    add_partition(!!axis := levels) |>
    add_fmort_multipliers() |>
    add_recruitment_split(!!axis := shares) |>
    split_population_rows("log_init_naa", axis, \(value, level) value + log(0.5)) |>
    dplyr::mutate(map_group = dplyr::if_else(
      label %in% "log_init_naa", as.integer(age), map_group
    )) |>
    split_population_rows("proportion_female", axis, \(value, level) value)
}
