# Helpers for the tests of data types (R/observations.R) ----
# A data type that is not in FIMS, as a developer would add one: survey
# biomass, the survey's index in weight summed over ages. The index of
# data_big is in weight, so survey biomass data are the index under another
# type, and a model must give the index's objective.

survey_biomass_data_type <- list(
  label = "biomass",
  source = "survey",
  layout = "year",
  composition = FALSE,
  osa = TRUE,
  # Read as an index is read.
  read = FIMS:::read_index
)

# The data types in FIMS, kept before a test replaces observation_types().
fims_observation_types <- FIMS:::observation_types()
