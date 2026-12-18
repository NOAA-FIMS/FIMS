# Helpers for the tests of retention ----

# The 2 cores, each run by the tests of retention.
cores <- c("catch_at_age", "schedule")

#' A parameter tibble with Retention rows for fleet1
#'
#' The form is logistic with inflection point 4 and slope 1.5, so retention
#' at age is inv_logit(logit_asymptote) * plogis(1.5 * (age - 4)).
#'
#' @param parameters A parameter tibble with no Retention rows.
#' @param data A FIMSFrame.
#' @param logit_asymptote,discard_mortality The values of these labels.
#' @param module_type The retention form.
#' @return The parameter tibble.
with_retention <- function(parameters, data, logit_asymptote = 20,
                           discard_mortality = 1, module_type = "Logistic") {
  retention <- setup_default_Retention(data, "fleet1", module_type) |>
    dplyr::mutate(value = dplyr::case_when(
      label == "logit_asymptote" ~ logit_asymptote,
      label == "discard_mortality" ~ discard_mortality,
      label == "inflection_point" ~ 4,
      label == "slope" ~ 1.5,
      .default = value
    ))
  dplyr::bind_rows(parameters, retention)
}

#' The report of a model at its starting values
#'
#' Every value is treated as fixed.
#'
#' @param parameters A parameter tibble.
#' @param data A FIMSFrame.
#' @param core The core, "catch_at_age" or "schedule".
#' @return The report.
model_report <- function(parameters, data, core = "catch_at_age") {
  withr::local_options(fims.core = core)
  input <- initialize_fims(parameters, data)
  input[["random"]] <- character(0)
  obj <- get_obj(fit_fims(input, optimize = FALSE))
  obj[["report"]](obj[["par"]])
}

#' A quantity of the report by year and age as a matrix, years by ages
#'
#' The report lists it by year, then age.
#'
#' @param values The quantity of 1 fleet or population.
#' @param n_ages The number of ages.
by_year_age <- function(values, n_ages) {
  matrix(values, ncol = n_ages, byrow = TRUE)
}

#' A parameter tibble with fleet1's retention form partly estimated
#'
#' The inflection point and logit_asymptote are estimated. The slope stays
#' constant, as in the fit test, so the tape tests estimate the same values.
#'
#' @param parameters A parameter tibble from with_retention().
#' @return The parameter tibble.
estimate_retention <- function(parameters) {
  dplyr::mutate(parameters, estimation_type = dplyr::if_else(
    module_name %in% "Retention" &
      label %in% c("inflection_point", "logit_asymptote"),
    "fixed_effects", estimation_type
  ))
}
