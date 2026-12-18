# Helpers for the tests of data types (R/observations.R) ----
# A data type that is not in FIMS, as a developer would add one: survey
# biomass, the survey's index in weight summed over ages. The index of
# data_big is in weight, so survey biomass data are the index under another
# type, and a model must give the index's objective. A test adds it with
# testthat::local_mocked_bindings(observation_types = with_survey_biomass).

#' Survey biomass and its log, 1 value per observation
expected_survey_biomass <- function(data_set, state) {
  survey_biomass <- RTMB::rowSums(state[["fleet"]][["index_weight_at_age"]])
  list(
    survey_biomass_expected = survey_biomass,
    log_survey_biomass_expected = log(survey_biomass)
  )
}

survey_biomass_data_type <- list(
  label = "biomass",
  source = "survey",
  layout = "year",
  composition = FALSE,
  osa = TRUE,
  keys = NULL,
  # Read as an index is read.
  read = FIMS:::read_index,
  expected = expected_survey_biomass,
  quantities = c(
    survey_biomass_expected = "observations",
    log_survey_biomass_expected = "observations"
  )
)

# The data types in FIMS, kept before a test replaces observation_types().
fims_observation_types <- FIMS:::observation_types()

#' The data types in FIMS and survey biomass
with_survey_biomass <- function() {
  c(fims_observation_types, list(survey_biomass = survey_biomass_data_type))
}

#' Data with the survey index given as survey biomass
#'
#' @param data Data for FIMSFrame(), with the index of fleet "survey1".
#' @param sdlog NULL to keep the index's sdlog, or 1 sdlog for every row.
as_survey_biomass <- function(data, sdlog = NULL) {
  is_index <- data[["fleet"]] %in% "survey1" & data[["type"]] == "index"
  uncertainty <- sub(
    "log_index_expected", "log_survey_biomass_expected",
    data[["uncertainty"]]
  )
  if (!is.null(sdlog)) {
    uncertainty[] <- paste0(
      "~ dlnorm(meanlog = log_survey_biomass_expected, sdlog = ", sdlog, ")"
    )
  }
  data[["uncertainty"]][is_index] <- uncertainty[is_index]
  data[["type"]][is_index] <- "survey_biomass"
  data
}

# Helpers for the tests of retained and discarded catch ----
# fleet1's catch in data_big given as any mix of catch, retained catch and
# discarded catch: catch rows with no disposition, or the disposition
# "retained" or "discarded".

#' fleet1's catch rows of data_big with 1 disposition
#'
#' @param disposition NA for all of the catch, "retained" or "discarded".
#' @param years The years of the rows, or NULL for every year.
#' @param share The share of each catch given as `observed`.
#' @param unit "mt" or "number".
#' @param values NULL, or the values of `observed` in place of the catch.
#' @param zero_years The years whose `observed` is 0.
#' @param sdlog The sdlog of the lognormal in the `uncertainty` column.
#' @return A data frame of data rows, compared with the expected value of
#'   their disposition, such as log_catch_retained_expected.
catch_part <- function(disposition, years = NULL, share = 1, unit = "mt",
                       values = NULL, zero_years = NULL, sdlog = 0.1) {
  rows <- dplyr::filter(data_big, type == "catch")
  if (!is.null(years)) {
    rows <- dplyr::filter(rows, timing %in% years)
  }
  data_set <- paste(c("catch", stats::na.omit(disposition)), collapse = "_")
  rows <- dplyr::mutate(
    rows,
    disposition = .env[["disposition"]],
    unit = .env[["unit"]],
    observed = .env[["share"]] * observed,
    uncertainty = paste0(
      "~ dlnorm(meanlog = log_", data_set, "_expected, sdlog = ", sdlog, ")"
    )
  )
  if (!is.null(values)) {
    rows[["observed"]] <- values
  }
  rows[["observed"]][rows[["timing"]] %in% zero_years] <- 0
  rows
}

#' A FIMSFrame of data_big with fleet1's catch rows replaced
#'
#' @param ... Data rows of catch, from catch_part().
with_catch_rows <- function(...) {
  data_big |>
    dplyr::filter(type != "catch") |>
    dplyr::bind_rows(...) |>
    FIMSFrame()
}
