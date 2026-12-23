# Discarded conditional age-at-length data: conditional_age_at_length rows
# with the disposition "discarded", the ages in 1 length bin of 1 year,
# compared with the expected ages of the fish a fleet discards, alive or dead,
# in that bin (retained_and_discarded_compositions()).

# The rules of discarded conditional age-at-length data, the data set type
# "conditional_age_at_length_discarded". See "Data types" in
# R/observations.R.
conditional_age_at_length_discarded_data_type <- list(
  label = "conditional_age_at_length_discarded",
  source = "catch",
  layout = "keyed",
  composition = TRUE,
  osa = FALSE,
  keys = NULL,
  read = read_conditional_age_at_length,
  expected = NULL,
  quantities = NULL
)
