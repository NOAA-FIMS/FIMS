# Catch data: 1 value per year, the catch a fleet takes over the year, in
# weight or numbers, compared with the Baranov catch.

#' Read 1 fleet's catch, 1 value per year
#'
#' Missing values (-999) become NA. A catch of 0 is also left out of the
#' likelihood, because the lognormal is not defined at 0.
#' setup_default_parameters() fixes F near 0 in that year.
#'
#' @inheritParams read_index
#' @return A list with `observed`, `rows` and `positions`, as described in
#'   "Data types" in R/observations.R.
#' @noRd
read_catch <- function(data, fleet, data_type, fleet_data) {
  catch <- read_index(
    data = data, fleet = fleet, data_type = data_type,
    fleet_data = fleet_data
  )
  catch[["observed"]][catch[["observed"]] %in% 0] <- NA
  catch
}

# The rules of catch data. See "Data types" in R/observations.R.
catch_data_type <- list(
  label = "catch",
  source = "catch",
  layout = "year",
  composition = FALSE,
  osa = TRUE,
  keys = NULL,
  read = read_catch,
  expected = NULL,
  quantities = NULL
)
