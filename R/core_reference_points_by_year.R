# Reference points by year: each year's spawning output and F over each
# reference point, and dynamic B0
#
# reference_points_by_year() runs after reference_points()
# (R/core_reference_points.R), on the same tape, and adds its rows to theirs.
# Each of its rows has the model year it is of, and the equilibrium rows
# have none. The ratios find each reference point by its rows, not by its
# name, so a new kind of reference point gets its ratios with no code here.
# Only the unfished point, whose F is 0, has no F ratio.
# The ratios follow build_stock_status() of the dev-rp-investigation branch
# of FIMS by Matthew Supernaw and Jon Brodziak, which gives spawning biomass
# and F of each year over those at MSY, with only the biomass ratio in the
# year after the last.

#' Each year's F in the measure of `f_basis`
#'
#' F at age is the report's mortality_F: removal F, pooled over categories
#' by numbers at the start of the year, with the youngest age replaced by the
#' year's recruits (schedule_reported_biology()). With more than 1 category,
#' only the bins with fish are read, as reference_points() pools them. The sum
#' of the fleets' Fmort is pooled over categories by the same numbers, summed
#' over bins.
#'
#' @param mortality_F The report's mortality_F, [year, bin].
#' @param biology The output of schedule_biology().
#' @param fished The records of the fished history (run_history()).
#' @param bins_with_fish TRUE for each bin with fish (reference_points()).
#' @param model_data The `model_data` element of initialize_fims().
#' @return A vector with 1 F per model year.
#' @noRd
year_f <- function(mortality_F, biology, fished, bins_with_fish, model_data) {
  # RTMB: lets c() and `x[i] <- value` keep AD values.
  "c" <- RTMB::ADoverload("c")
  "[<-" <- RTMB::ADoverload("[<-")
  settings <- model_data[["reference_points"]]
  years <- seq_len(model_data[["n_years"]])
  n_categories <- length(biology[["categories"]])
  bins <- model_data[["bins"]]
  f_at_age <- mortality_F[years, , drop = FALSE]
  if (n_categories > 1) {
    f_at_age <- f_at_age[, bins_with_fish, drop = FALSE]
    bins <- bins[bins_with_fish]
  }
  if (settings[["f_basis"]] == "apical") {
    return(do.call(c, lapply(years, function(year) max(f_at_age[year, ]))))
  }
  if (settings[["f_basis"]] == "mean") {
    f_ages <- settings[["f_ages"]]
    return(RTMB::rowSums(
      f_at_age[, match(f_ages, bins), drop = FALSE]
    ) / length(f_ages))
  }
  fishing_fleets <- names(
    biology[["by_year"]][[1]][["fishing_mortality_at_age"]]
  )
  fmort <- lapply(seq_len(n_categories), function(category) {
    Reduce(`+`, lapply(fishing_fleets, function(fleet) {
      by_year <- biology[["fleets"]][[fleet]][["fmort"]][[category]]
      if (is.null(by_year)) 0 else by_year[years]
    }))
  })
  if (n_categories == 1) {
    return(fmort[[1]])
  }
  numbers <- lapply(seq_len(n_categories), function(category) {
    at_age <- fished[["numbers_at_age"]][[category]][years, , drop = FALSE]
    if (is.null(biology[["recruit_size"]])) {
      at_age[, 1] <-
        fished[["expected_recruitment_by_category"]][[category]][years]
    }
    RTMB::rowSums(at_age)
  })
  Reduce(`+`, Map(`*`, fmort, numbers)) / Reduce(`+`, numbers)
}

#' The records of the history of dynamic B0 from the stock-recruit curve
#'
#' The history has no fishing. It starts from the unfished numbers times the
#' recruitment deviation of each cohort in the first-year numbers, as the
#' fit's initial numbers do when their form reads them
#' (initial_numbers_reads_cohort_devs()). The fit's offset on log R0 of the
#' initial numbers stands in for fishing before the first year, so it is
#' left out. The first year's recruits are the youngest age of those
#' numbers, as in the fit, or R0 in a length-structured model, where the
#' fit's are R0 times the offset (schedule_biology()). Each later year's
#' recruits are the stock-recruit curve at the history's own spawning output
#' times exp(d), with d the model's recruitment deviation of the year: log
#' recruitment of the fished history minus the log of the curve at the
#' fished spawning output. d is the log_devs value under log_devs. Under
#' log_r, the recruits are the model's own recruits scaled by the curve at
#' the 2 spawning outputs. Survival deviations are kept, and states are not
#' (unfished_schedule()).
#'
#' @param biology The output of schedule_biology().
#' @param fished The records of the fished history (run_history()).
#' @param model_data The `model_data` element of initialize_fims().
#' @return The records of the history.
#' @noRd
dynamic_b0_history <- function(biology, fished, model_data) {
  # RTMB: lets `x[i, ] <- value` keep AD values.
  "[<-" <- RTMB::ADoverload("[<-")
  schedule <- model_data[["schedule"]]
  start_numbers <- biology[["unfished_numbers"]]
  initial_form <- model_data[["populations"]][[1]][["module_types"]][[
    "initial_numbers"
  ]]
  if (initial_numbers_reads_cohort_devs(
    initial_form, model_data[["model_type"]]
  )) {
    cohort_devs <- exp(cohort_log_devs(
      biology[["recruitment"]][["initial_devs"]], ncol(start_numbers)
    ))
    for (category in seq_len(nrow(start_numbers))) {
      start_numbers[category, ] <- start_numbers[category, ] * cohort_devs
    }
  }
  # Deviations are by the year the recruits enter, from the 2nd year.
  years <- seq_len(biology[["n_years"]])[-1]
  dynamic <- biology
  # Recruitment from the curve multiplies the curve by exp(process_values)
  # under log_devs, so d is given as log_devs whatever the fit's process.
  dynamic[["recruitment"]][["process"]] <- "log_devs"
  dynamic[["recruitment"]][["process_values"]] <-
    log(fished[["expected_recruitment"]][years]) -
    fished[["log_expected_recruitment"]][years - 1]
  # With no recruits given, run_history() takes the first year's from the
  # youngest age of the start numbers, as in the fit. A length bin holds
  # fish of many ages, so a length-structured model is given R0.
  recruits <- NULL
  if (!is.null(biology[["recruit_size"]])) {
    recruits <- unfished_recruits(biology)
  }
  run_history(
    dynamic, schedule, schedule[["dynamic_b0_events"]], start_numbers,
    recruits
  )[["records"]]
}

#' Each year's spawning output and F over each reference point, and
#' dynamic B0
#'
#' B is spawning output or spawning biomass, as `biomass` chooses, in each
#' model year and at the start of the year after the last, as the report
#' gives it. Each reference point with a pooled B row gets `biomass_ratio`,
#' B of the year over B of the point. Each with F but the unfished point,
#' where F is 0, gets `F_ratio`, F of each model year over F of the point in
#' the measure of `f_basis` (year_f()): `"apical"` F, `"mean"` F, or the
#' `"sum"` of Fmort.
#'
#' Dynamic B0 is B by year of a history with no fishing. Under `"rzero"` it
#' is the unfished history, with R0 recruits in every year. Under `"curve"`
#' its recruits come from the stock-recruit curve (dynamic_b0_history()). Its
#' `biomass_ratio` is B of each year over dynamic B0 of the year.
#'
#' A reference point that is not solved has NA values, so its ratios are NA
#' in plain numbers. Which points are NA is fixed when the roots are found,
#' so `is.na()` takes the same branch at every parameter value, and no NA
#' enters the tape's arithmetic.
#'
#' @param points The output of reference_points().
#' @param biology The output of schedule_biology().
#' @param fished,unfished The records of the fished and unfished histories
#'   (run_history()).
#' @param mortality_F The report's mortality_F, [year, bin].
#' @param model_data The `model_data` element of initialize_fims().
#' @return `points`, with the rows by year added to `labels` and `values`,
#'   and a `year` column in `labels`, the model year, NA on equilibrium rows.
#' @noRd
reference_points_by_year <- function(points, biology, fished, unfished,
                                     mortality_F, model_data) {
  # RTMB: lets c() keep AD values.
  "c" <- RTMB::ADoverload("c")
  settings <- model_data[["reference_points"]]
  biomass_name <- settings[["biomass"]]
  biomass <- fished[[biomass_name]]
  labels <- points[["labels"]]
  is_pooled <- is.na(labels[["fleet"]]) & is.na(labels[["category"]])
  # The pooled value of a reference point's quantity, or NULL for none.
  pooled_value <- function(point, quantity) {
    row <- which(
      is_pooled & labels[["reference_point"]] == point &
        labels[["quantity"]] == quantity
    )
    if (length(row) == 1) points[["values"]][row] else NULL
  }
  ratio <- function(by_year, reference) {
    if (length(reference) == 1 && is.na(reference)) {
      return(rep(NA_real_, length(by_year)))
    }
    by_year / reference
  }
  year_rows <- function(point, quantity, values) {
    list(
      label = tibble::tibble(
        reference_point = point, quantity = quantity, fleet = NA_character_,
        category = NA_integer_, year = seq_along(values)
      ),
      value = values
    )
  }
  f_name <- paste0("F_", settings[["f_basis"]])
  f_by_year <- year_f(
    mortality_F, biology, fished, points[["bins_with_fish"]], model_data
  )
  rows <- list()
  for (point in unique(labels[["reference_point"]])) {
    point_biomass <- pooled_value(point, biomass_name)
    if (!is.null(point_biomass)) {
      rows <- c(rows, list(year_rows(
        point, "biomass_ratio", ratio(biomass, point_biomass)
      )))
    }
    point_f <- pooled_value(point, f_name)
    if (point != "unfished" && !is.null(point_f)) {
      rows <- c(rows, list(year_rows(
        point, "F_ratio", ratio(f_by_year, point_f)
      )))
    }
  }
  if (!is.null(settings[["dynamic_b0"]])) {
    history <- if (settings[["dynamic_b0"]] == "curve") {
      dynamic_b0_history(biology, fished, model_data)
    } else {
      unfished
    }
    dynamic_b0 <- history[[biomass_name]]
    rows <- c(rows, list(
      year_rows("dynamic_b0", biomass_name, dynamic_b0),
      year_rows("dynamic_b0", "biomass_ratio", biomass / dynamic_b0)
    ))
  }
  # The year column is added even with no rows by year, so
  # get_reference_points() always has a `year` column.
  by_year_labels <- dplyr::bind_rows(
    tibble::tibble(year = integer(0)), lapply(rows, `[[`, "label")
  )
  points[["labels"]] <- dplyr::bind_rows(labels, by_year_labels)
  points[["values"]] <- do.call(
    c, c(list(points[["values"]]), lapply(rows, `[[`, "value"))
  )
  points
}
