# Retained catch data: catch rows with the disposition "retained", 1 value
# per year, the catch a fleet keeps, compared with retention times the
# Baranov catch (retained_and_discarded_expected()).

# The rules of retained catch data, the data set type "catch_retained". See
# "Data types" in R/observations.R.
catch_retained_data_type <- list(
  label = "catch_retained",
  source = "catch",
  layout = "year",
  composition = FALSE,
  osa = TRUE,
  keys = NULL,
  read = read_catch,
  expected = NULL,
  quantities = NULL
)
