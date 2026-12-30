# Age composition data: counts, or proportions with a sample size, by year
# and age, compared with the expected composition of the fleet's catch, or
# of its index for a fleet with no catch data.

#' Read 1 fleet's age compositions, years by ages
#'
#' Proportions become counts with the multinomial `size` in the uncertainty
#' column. Missing values (-999) become NA. A data type with the layout
#' "year_age" can use this reader with its own `data_type`.
#'
#' @inheritParams read_index
#' @return A list with `observed` (a years by ages matrix), `rows` and
#'   `positions`, as described in "Data types" in R/data_types.R.
#' @noRd
read_age_comp <- function(data, fleet, data_type, fleet_data) {
  n_years <- get_n_years(data)
  n_ages <- length(fleet_read_ages(fleet_data, get_ages(data)))
  rows <- data_type_rows(data, fleet, data_type)
  counts <- composition_counts(rows)
  check_comp_dimensions(
    counts, get_start_year(data):get_end_year(data), n_ages, data_type, fleet,
    rows
  )
  list(
    observed = matrix(missing_to_na(counts), n_years, n_ages, byrow = TRUE),
    rows = rows,
    positions = seq_len(nrow(rows))
  )
}

# The rules of age composition data. See "Data types" in R/data_types.R.
age_comp_data_type <- list(
  label = "agecomp",
  source = "fleet",
  layout = "year_age",
  composition = TRUE,
  osa = FALSE,
  keys = NULL,
  read = read_age_comp,
  expected = NULL,
  quantities = NULL
)

# Retained age composition data: age_comp rows with the disposition "retained",
# by year and age, compared with the expected age composition of the catch a
# fleet keeps (retained_and_discarded_compositions()). Its data set type is
# "age_comp_retained". See "Data types" in R/data_types.R.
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

# Discarded age composition data: age_comp rows with the disposition
# "discarded", by year and age, compared with the expected age composition of
# the catch a fleet discards, alive or dead
# (retained_and_discarded_compositions()). Its data set type is
# "age_comp_discarded". See "Data types" in R/data_types.R.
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
