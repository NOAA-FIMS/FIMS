# The share of a fleet's catch that it keeps: catch rows with the
# disposition "retained" and a unit in `share_units` (R/observations.R), 1
# value per year from 0 to 1. By weight, it is compared with the sum over
# ages of retention times the catch weight, over the catch weight, and by
# numbers the same in numbers (retained_and_discarded_expected()).

# The rules of the share retained, the data set type
# "catch_retained_proportion". See "Data types" in R/observations.R. OSA
# residuals are left out, as for the share discarded
# (R/data_type_catch_discarded_proportion.R).
catch_retained_proportion_data_type <- list(
  label = "catch_retained_proportion",
  source = "catch",
  layout = "year",
  composition = FALSE,
  osa = FALSE,
  keys = NULL,
  read = read_catch_share,
  expected = NULL,
  quantities = NULL
)
