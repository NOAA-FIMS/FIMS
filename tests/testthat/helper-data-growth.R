# Helper data for tests of growth that models length ----
# Used by the tests of models with von Bertalanffy growth.
# The data without the rows that such growth does not read: the population
# weight at age and the fixed age-to-length conversion. Growth gives both, and
# initialize_fims() warns on these rows.
without_growth_rows <- function(data) {
  dplyr::filter(
    data,
    !(type == "weight_at_age" & is.na(fleet)),
    type != "age_to_length_conversion"
  )
}
data_big_growth <- without_growth_rows(FIMS::data_big)
