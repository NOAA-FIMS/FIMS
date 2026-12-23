# The share of a fleet's catch that it discards: catch rows with the
# disposition "discarded" and a unit in `share_units` (R/observations.R), 1
# value per year from 0 to 1. By weight, it is compared with the sum over
# ages of (1 - retention) times the catch weight, over the catch weight,
# and by numbers the same in numbers (retained_and_discarded_expected()).

# The rules of the share discarded, the data set type
# "catch_discarded_proportion". See "Data types" in R/observations.R. OSA
# residuals are left out, as osa_residuals() tells data sets apart by type
# and disposition, and a share and an amount of 1 disposition have the same
# type and disposition.
# TODO: Give shares OSA residuals once the table of osa_residuals() has a
# `unit` column, which tells a share from an amount.
catch_discarded_proportion_data_type <- list(
  label = "catch_discarded_proportion",
  source = "catch",
  layout = "year",
  composition = FALSE,
  osa = FALSE,
  keys = NULL,
  read = read_catch_share,
  expected = NULL,
  quantities = NULL
)
