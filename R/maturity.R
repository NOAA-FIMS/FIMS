# Maturity modules
#
# Each function returns the proportion mature at age. `age` is the age in
# years, not an index.

#' Logistic maturity
#'
#' m(a) = 1 / (1 + exp(-slope * (a - inflection_point)))
#'
#' @param age Ages in years.
#' @param inflection_point Age at 50% maturity.
#' @param slope Steepness of the curve at the inflection point.
#' @noRd
logistic_maturity <- function(age, inflection_point, slope) {
  logistic(inflection_point, slope, age)
}

# Forms, by the `module_type` in the parameter tibble: each form's function
# and its default parameter rows. setup_default_Maturity() makes every
# maturity parameter constant.
maturity_forms <- list(
  Logistic = fims_form(
    evaluate = logistic_maturity,
    parameters = function(data) {
      tibble::tibble(
        label = c("inflection_point", "slope"),
        value = c(2, 1),
        estimation_type = "fixed_effects"
      )
    }
  )
)

# The rules of the Maturity labels. No label has a rule of its own. See
# "Module declarations" in R/modules.R.
maturity_declaration <- list(
  forms = "maturity_forms",
  owner = "population",
  required = TRUE,
  by_year = TRUE,
  labels = NULL
)
