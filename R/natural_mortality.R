# Natural mortality modules
#
# Natural mortality (M) is a module of the population. Each form returns the
# annual instantaneous rate M at age in 1 year, on the same scale as F, so
# Z = M + F. The model calls the form for every model year
# (natural_mortality_at_age()).

#' Age-specific natural mortality
#'
#' 1 value of log M for each age in the year, or 1 value for all ages.
#'
#' @param age Ages in years.
#' @param log_M Natural mortality on the log scale: 1 value per age, or 1
#'   value for all ages.
#' @return M at age.
#' @noRd
age_specific_natural_mortality <- function(age, log_M) {
  if (length(log_M) == 1) {
    log_M <- log_M[rep(1, length(age))]
  }
  exp(log_M)
}

#' Weight-based natural mortality
#'
#' M is a power of weight relative to the weight at a reference age:
#' log M(a) = log_M_ref + weight_exponent * log(W(a) / W(a_ref)).
#' WHAM's weight-at-age M is the same curve,
#' written as log M = a - b log W. The Lorenzen form of Stock Synthesis uses
#' length, not weight.
#'
#' @param age Ages in years.
#' @param weight_at_age Weight at age in the year, in the units of the data.
#' @param reference_age The age at which M is exp(log_M_ref), read by
#'   natural_mortality_inputs().
#' @param log_M_ref Natural mortality at the reference age, on the log scale.
#' @param weight_exponent The power of weight relative to the weight at the
#'   reference age.
#' @return M at age.
#' @noRd
weight_based_natural_mortality <- function(age, weight_at_age, reference_age,
                                           log_M_ref, weight_exponent) {
  reference_weight <- weight_at_age[age == reference_age]
  exp(log_M_ref + weight_exponent * log(weight_at_age / reference_weight))
}

# Forms, by the `module_type` in the parameter tibble: each form's function,
# its default parameter rows and their rules (see R/forms.R). Every row is
# constant, as M is in most assessments. Each form returns M at every age, so
# both cores read a years-by-ages matrix of M (natural_mortality_at_age()).
natural_mortality_forms <- list(
  # 1 M of 0.2 for every age and year. It varies by age or year only when
  # the user gives rows by age or year, or adds a process (add_process()).
  # log_M takes 1 row for all ages, or 1 row per age.
  AgeSpecific = fims_form(
    evaluate = age_specific_natural_mortality,
    parameters = function(data) {
      tibble::tibble(
        label = "log_M",
        value = log(0.2),
        estimation_type = "constant"
      )
    },
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category,
      "log_M", "each_or_all", NA, FALSE
    )
  ),
  # M of 0.2 at the oldest age, rising for lighter fish with Lorenzen's
  # exponent. reference_age is 1 value for all years, read when the model is
  # built (natural_mortality_inputs()), so it is not an RTMB parameter.
  WeightBased = fims_form(
    evaluate = weight_based_natural_mortality,
    parameters = function(data) {
      tibble::tibble(
        label = c("log_M_ref", "weight_exponent", "reference_age"),
        value = c(log(0.2), -0.288, max(get_ages(data))),
        estimation_type = "constant"
      )
    },
    inputs = c("age", "weight_at_age", "reference_age"),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category,
      "log_M_ref", NA, NA, FALSE,
      "weight_exponent", NA, NA, FALSE,
      "reference_age", NA, "no", FALSE
    )
  )
)

# The rules of the NaturalMortality labels. The columns are described in
# "Module declarations" in R/modules.R.
# - log_M: 1 row for all ages, or 1 row per age, in all years or in each
#   year. Each form returns M at every age, so both cores read a
#   years-by-ages matrix of M (natural_mortality_at_age()).
# - reference_age: 1 value for all years, read when the model is built
#   (natural_mortality_inputs()), so it is not an RTMB parameter. is_input is
#   FALSE because the schedule does not read it.
natural_mortality_declaration <- list(
  forms = "natural_mortality_forms",
  owner = "population",
  required = TRUE,
  by_year = TRUE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~schedule_only, ~is_input,
    "log_M", "each_or_all", NA, FALSE, FALSE, FALSE,
    "reference_age", NA, "no", FALSE, FALSE, FALSE
  )
)

#' M at age in every model year
#'
#' @param module_type The NaturalMortality form.
#' @param parameters The NaturalMortality parameters by label, or 1 set of
#'   them with axes.
#' @param ages Ages in years.
#' @param n_years Number of model years.
#' @param weight_at_age Weight at age, years (n_years + 1) by ages.
#' @param inputs The inputs read when the model is built
#'   (natural_mortality_inputs()).
#' @return Matrix, years by ages.
#' @noRd
natural_mortality_at_age <- function(module_type, parameters, ages, n_years,
                                     weight_at_age, inputs) {
  available <- c(
    list(weight_at_age = weight_at_age[seq_len(n_years), , drop = FALSE]),
    inputs
  )
  form_inputs <- setdiff(
    natural_mortality_forms[[module_type]][["inputs"]], "age"
  )
  evaluate_by_year(
    natural_mortality_forms, module_type, ages, parameters, n_years,
    inputs = available[form_inputs]
  )
}

#' The NaturalMortality inputs read when the model is built
#'
#' The reference age of weight-based M is a whole age, so it has no
#' derivative and cannot be estimated. It is left out of the RTMB parameters
#' (initialize_parameters()).
#'
#' @param parameters The parameter tibble.
#' @param ages The model ages.
#' @param growth_inputs The inputs of the growth module. Weight at age from
#'   the data must be positive, since M reads its log. Weight from length is
#'   positive.
#' @return A list with `reference_age`, or an empty list when the form has
#'   none.
#' @noRd
natural_mortality_inputs <- function(parameters, ages, growth_inputs) {
  rows <- parameters[
    parameters[["module_name"]] %in% "NaturalMortality" &
      parameters[["label"]] %in% "reference_age",
  ]
  if (nrow(rows) == 0) {
    return(list())
  }
  find_rows <- "Find the rows with {.code dplyr::filter(parameters,
    module_name == \"NaturalMortality\", label == \"reference_age\")}."
  if (nrow(rows) > 1) {
    cli::cli_abort(c(
      "x" = "{.var parameters} has {.val {nrow(rows)}} NaturalMortality
      {.val reference_age} rows.",
      "i" = "Give 1 reference age for all years and categories.",
      "i" = find_rows
    ))
  }
  if (!rows[["estimation_type"]] %in% c("constant", NA)) {
    cli::cli_abort(c(
      "x" = "The NaturalMortality {.val reference_age} is
      {.val {rows[['estimation_type']]}}.",
      "i" = "The reference age is a whole age, so it has no derivative and
      cannot be estimated. Set its {.var estimation_type} to {.val constant}.",
      "i" = find_rows
    ))
  }
  if (!rows[["value"]] %in% ages) {
    cli::cli_abort(c(
      "x" = "The NaturalMortality {.val reference_age} is
      {.val {rows[['value']]}}, which is not a model age.",
      "i" = "The model ages are {.val {ages}}.",
      "i" = find_rows
    ))
  }
  weight_at_age <- growth_inputs[["weight_at_age"]]
  if (!is.null(weight_at_age) && any(weight_at_age <= 0)) {
    cli::cli_abort(c(
      "x" = "The weight-at-age data have values of 0 or less.",
      "i" = "Weight-based natural mortality reads the log of weight at age,
      so every weight must be positive. Give positive weights, or use
      {.val AgeSpecific} natural mortality.",
      "i" = "Find the rows with {.code dplyr::filter(get_data(data), type ==
      \"weight_at_age\", observed <= 0)}."
    ))
  }
  list(reference_age = rows[["value"]])
}
