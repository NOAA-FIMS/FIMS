# Retained length composition data: length_comp rows with the disposition
# "retained", by year and the fleet's length bins, compared with the expected
# age composition of the catch a fleet keeps, moved to length by the fleet's
# age-to-length key (retained_and_discarded_compositions()).

# The rules of retained length composition data, the data set type
# "length_comp_retained". See "Data types" in R/observations.R.
length_comp_retained_data_type <- list(
  label = "lengthcomp_retained",
  source = "catch",
  layout = "year_length",
  composition = TRUE,
  osa = FALSE,
  keys = NULL,
  read = read_length_comp,
  expected = NULL,
  quantities = NULL
)
