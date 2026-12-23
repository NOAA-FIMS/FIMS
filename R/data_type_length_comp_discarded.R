# Discarded length composition data: length_comp rows with the disposition
# "discarded", by year and the fleet's length bins, compared with the expected
# age composition of the catch a fleet discards, alive or dead, moved to
# length by the fleet's age-to-length key
# (retained_and_discarded_compositions()).

# The rules of discarded length composition data, the data set type
# "length_comp_discarded". See "Data types" in R/observations.R.
length_comp_discarded_data_type <- list(
  label = "lengthcomp_discarded",
  source = "catch",
  layout = "year_length",
  composition = TRUE,
  osa = FALSE,
  keys = NULL,
  read = read_length_comp,
  expected = NULL,
  quantities = NULL
)
