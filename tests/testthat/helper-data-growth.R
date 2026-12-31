# Helper data for tests of growth that models length ----
# Used by the tests of models with von Bertalanffy growth.
# The data without the rows that such growth does not read: the population
# weight at age and the fixed age-to-length conversion. Growth gives both, and
# initialize_fims() warns on these rows.
without_growth_rows <- function(data) {
  dplyr::filter(
    data,
    !(type == "weight_at_age" & is.na(fleet)),
    type != "age_to_length_conversion"
  )
}
data_big_growth <- without_growth_rows(FIMS::data_big)

# The default von Bertalanffy growth of data_big_growth
# (setup_default_Growth()): L1 = 275 mm at age 1, L2 = 725 mm at age 12,
# k = 0.18, W = 2.5e-11 L^3, and SDs of 28 and 73 mm.

#' Mean and SD of length at exact ages by hand
#'
#' The curve through L1 at age 1 and L2 at age 12, and the SD linear in mean
#' length up to age 12 and held at sd2 after.
#'
#' @param age Exact ages, from 1.
default_vonb_length <- function(age) {
  mu <- 275 + 450 * (1 - exp(-0.18 * (age - 1))) / (1 - exp(-0.18 * 11))
  sigma <- dplyr::if_else(age >= 12, 73, 28 + 45 * (mu - 275) / 450)
  list(mu = mu, sigma = sigma)
}

#' Mean weight at exact ages by hand
#'
#' The mean weight over the normal length at age is alpha (mu^3 + 3 mu
#' sigma^2) for beta = 3, within 1e-9 for the smooth positive part of length
#' (expected_at_length()).
#'
#' @param age Exact ages, from 1.
default_vonb_weight <- function(age) {
  length_at_age <- default_vonb_length(age)
  mu <- length_at_age[["mu"]]
  2.5e-11 * (mu^3 + 3 * mu * length_at_age[["sigma"]]^2)
}
