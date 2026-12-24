# Length composition data: counts, or proportions with a sample size, by year
# and the fleet's length bins, compared with the expected age composition
# moved to length by the fleet's age-to-length key.

#' Read 1 fleet's length compositions, years by the fleet's length bins
#'
#' Rows outside the fleet's length bins are not read
#' (warn_length_rows_outside_bins() warns about them). The rest are ordered
#' by year and bin. Proportions become counts with the multinomial `size` in
#' the uncertainty column.
#' Missing values (-999) become NA. A data type with the layout
#' "year_length" can use this reader with its own `data_type`.
#'
#' @inheritParams read_index
#' @return A list with `observed` (a years by length bins matrix), `rows`
#'   and `positions`, as described in "Data types" in R/observations.R.
#' @noRd
read_length_comp <- function(data, fleet, data_type, fleet_data) {
  n_years <- get_n_years(data)
  length_bins <- fleet_data[["length_bins"]]
  rows <- data_type_rows(data, fleet, data_type) |>
    dplyr::filter(.data[["length"]] %in% length_bins) |>
    dplyr::arrange(.data[["timing"]], match(.data[["length"]], length_bins))
  counts <- composition_counts(rows)
  check_comp_dimensions(
    counts, get_start_year(data):get_end_year(data), length(length_bins),
    data_type, fleet, rows
  )
  list(
    observed = matrix(
      missing_to_na(counts), n_years, length(length_bins),
      byrow = TRUE
    ),
    rows = rows,
    positions = seq_len(nrow(rows))
  )
}

# The rules of length composition data. See "Data types" in
# R/observations.R.
length_comp_data_type <- list(
  label = "lengthcomp",
  source = "fleet",
  layout = "year_length",
  composition = TRUE,
  osa = FALSE,
  keys = NULL,
  read = read_length_comp,
  expected = NULL,
  quantities = NULL
)

# Retained length composition data: length_comp rows with the disposition
# "retained", by year and the fleet's length bins, compared with the expected
# age composition of the catch a fleet keeps, moved to length by the fleet's
# age-to-length key (retained_and_discarded_compositions()). Its data set type
# is "length_comp_retained". See "Data types" in R/observations.R.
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

# Discarded length composition data: length_comp rows with the disposition
# "discarded", by year and the fleet's length bins, compared with the expected
# age composition of the catch a fleet discards, alive or dead, moved to length
# by the fleet's age-to-length key (retained_and_discarded_compositions()). Its
# data set type is "length_comp_discarded". See "Data types" in
# R/observations.R.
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
