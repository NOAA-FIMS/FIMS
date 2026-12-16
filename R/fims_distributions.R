#' Distribution parameter lookup table
#'
#' The distributions that the `uncertainty` column of the data and
#' [add_priors()] can name, with the argument names of each.
#'
#' @format A data frame with 1 row per distribution and 3 columns:
#'   * `family`: the distribution's name in a formula, such as `"dlnorm"`.
#'   * `central_parameter`: the argument for the expected values, such as
#'     `"meanlog"`.
#'   * `other_parameters`: a list column with the names of its other
#'     arguments, such as `"sdlog"`.
#' @keywords datasets
"fims_distributions"
