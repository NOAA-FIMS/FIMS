# Index data: 1 survey value per year, such as biomass or numbers, compared
# with q * selectivity * numbers at the survey's time of year.

#' Read 1 fleet's index, 1 value per year
#'
#' Missing values (-999) become NA, so they add nothing to the likelihood.
#'
#' @param data A FIMSFrame.
#' @param fleet The fleet name.
#' @param data_type The data type of the rows to read.
#' @param fleet_data The fleet's data and settings (initialize_fleet()).
#' @return A list with `observed`, `rows` and `positions`, as described in
#'   "Data types" in R/observations.R.
#' @noRd
read_index <- function(data, fleet, data_type, fleet_data) {
  rows <- data_type_rows(data, fleet, data_type)
  list(
    observed = missing_to_na(rows[["observed"]]),
    rows = rows,
    positions = seq_len(nrow(rows))
  )
}

# The rules of index data. See "Data types" in R/observations.R.
index_data_type <- list(
  label = "index",
  source = "survey",
  layout = "year",
  composition = FALSE,
  osa = TRUE,
  keys = NULL,
  read = read_index,
  expected = NULL,
  quantities = NULL
)
