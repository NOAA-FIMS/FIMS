# Discarded catch data: catch rows with the disposition "discarded", 1
# value per year, the catch a fleet discards, alive or dead, compared with
# (1 - retention) times the Baranov catch (retained_and_discarded_expected()).

# The rules of discarded catch data, the data set type "catch_discarded".
# See "Data types" in R/observations.R.
catch_discarded_data_type <- list(
  label = "catch_discarded",
  source = "catch",
  layout = "year",
  composition = FALSE,
  osa = TRUE,
  keys = NULL,
  read = read_catch,
  expected = NULL,
  quantities = NULL
)
