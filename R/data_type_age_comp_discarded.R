# Discarded age composition data: age_comp rows with the disposition
# "discarded", by year and age, compared with the expected age composition of
# the catch a fleet discards, alive or dead
# (retained_and_discarded_compositions()).

# The rules of discarded age composition data, the data set type
# "age_comp_discarded". See "Data types" in R/observations.R.
age_comp_discarded_data_type <- list(
  label = "agecomp_discarded",
  source = "catch",
  layout = "year_age",
  composition = TRUE,
  osa = FALSE,
  keys = NULL,
  read = read_age_comp,
  expected = NULL,
  quantities = NULL
)
