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
