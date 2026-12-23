# Retained age composition data: age_comp rows with the disposition
# "retained", by year and age, compared with the expected age composition of
# the catch a fleet keeps (retained_and_discarded_compositions()).

# The rules of retained age composition data, the data set type
# "age_comp_retained". See "Data types" in R/observations.R.
age_comp_retained_data_type <- list(
  label = "agecomp_retained",
  source = "catch",
  layout = "year_age",
  composition = TRUE,
  osa = FALSE,
  keys = NULL,
  read = read_age_comp,
  expected = NULL,
  quantities = NULL
)
