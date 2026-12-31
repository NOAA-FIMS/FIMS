# Selectivity modules
#
# Each function returns selectivity at each bin, a value between 0 and 1, for
# 1 fleet. `x` is the value of each bin, the age, such as 1:12, or the midpoint
# of a length bin, not an index (bin_inputs in R/core_forms.R). A curve read by
# length in an age-structured model gets the lengths of the fish of each age
# as `x` (R/core_length_curves.R), so every form can be read by length.
# Parameters are named as in the `label` column of the parameter tibble, on
# the natural scale. Selectivity is not rescaled to a maximum of 1, so a dome
# may peak below 1.
# The functions work on ordinary numbers, so they can be called and plotted at
# the console, and on RTMB AD values inside the model.

#' Logistic selectivity
#'
#' S(x) = 1 / (1 + exp(-slope * (x - inflection_point)))
#'
#' @param x The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param inflection_point The x at which selectivity is 0.5.
#' @param slope Steepness of the curve at the inflection point.
#' @noRd
logistic_selectivity <- function(x, inflection_point, slope) {
  logistic(inflection_point, slope, x)
}

#' Double logistic (dome-shaped) selectivity
#'
#' An ascending logistic times a descending one:
#' S(x) = 1 / (1 + exp(-slope_asc (x - inflection_point_asc))) *
#'        1 / (1 + exp(slope_desc (x - inflection_point_desc)))
#'
#' @param x The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param inflection_point_asc,slope_asc Ascending limb.
#' @param inflection_point_desc,slope_desc Descending limb.
#' @noRd
double_logistic_selectivity <- function(x, inflection_point_asc, slope_asc,
                                        inflection_point_desc, slope_desc) {
  ascending <- logistic(inflection_point_asc, slope_asc, x)
  descending <- logistic(inflection_point_desc, -slope_desc, x)
  ascending * descending
}

#' Age-specific selectivity
#'
#' 1 value per age, between 0 and 1, estimated on the logit scale. 1 value
#' can also be given for all ages.
#'
#' @param x The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param sel_at_age Selectivity: 1 value per age, or 1 value for all ages.
#' @noRd
age_specific_selectivity <- function(x, sel_at_age) {
  if (length(sel_at_age) == 1) {
    sel_at_age <- sel_at_age[rep(1, length(x))]
  }
  if (length(sel_at_age) != length(x)) {
    cli::cli_abort(c(
      "x" = "Age-specific selectivity has {.val {length(sel_at_age)}}
      value{?s} of {.var sel_at_age}.",
      "i" = "It needs 1 value per age ({.val {length(x)}}), or 1 for all
      ages.",
      "i" = "Count the values with {.code dplyr::count(parameters, fleet,
      label, timing)}."
    ))
  }
  sel_at_age
}

# Forms, by the `module_type` in the parameter tibble: each form's function,
# its default parameter rows and their rules (see R/core_forms.R). To add a
# form, write its function above and add 1 entry here.
selectivity_forms <- list(
  Logistic = fims_form(
    evaluate = logistic_selectivity,
    parameters = function(data, bins) {
      tibble::tibble(
        label = c("inflection_point", "slope"),
        value = length_curve_start(bins) %||% c(2, 1),
        estimation_type = "fixed_effects"
      )
    },
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "inflection_point", NA, NA, FALSE, "identity", -Inf, Inf,
      "slope", NA, NA, FALSE, "identity", -Inf, Inf
    )
  ),
  DoubleLogistic = fims_form(
    evaluate = double_logistic_selectivity,
    parameters = function(data, bins) {
      tibble::tibble(
        label = c(
          "inflection_point_asc", "slope_asc", "inflection_point_desc",
          "slope_desc"
        ),
        # TODO: Determine if inflection_point_desc should really be 4?
        value = c(
          length_curve_start(bins, 1 / 3), length_curve_start(bins, 2 / 3)
        ) %||% c(2, 1, 4, 1),
        estimation_type = "fixed_effects"
      )
    },
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "inflection_point_asc", NA, NA, FALSE, "identity", -Inf, Inf,
      "slope_asc", NA, NA, FALSE, "identity", -Inf, Inf,
      "inflection_point_desc", NA, NA, FALSE, "identity", -Inf, Inf,
      "slope_desc", NA, NA, FALSE, "identity", -Inf, Inf
    )
  ),
  # A logistic curve with inflection point 2 and slope 1, so selectivity at
  # ages 10 and older is effectively 1, or the Logistic defaults on length
  # bins (length_curve_start()). Following recommended practice for
  # age-specific selectivity, the oldest age is constant. It has 1 value per
  # bin, between 0 and 1.
  AgeSpecific = fims_form(
    evaluate = age_specific_selectivity,
    parameters = function(data, bins) {
      # The Logistic defaults: the inflection point, then the slope.
      start <- length_curve_start(bins) %||% c(2, 1)
      # Capped at plogis(20), 1 - 2e-9, because plogis() rounds to 1 above
      # age 38, which is on the upper bound.
      value <- stats::plogis(pmin(start[2] * (bins[["x"]] - start[1]), 20))
      n_bins <- length(value)
      dplyr::bind_cols(
        tibble::tibble(label = "sel_at_age"),
        bins[["rows"]],
        tibble::tibble(
          value = value,
          estimation_type = c(rep("fixed_effects", n_bins - 1), "constant")
        )
      )
    },
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "sel_at_age", "each", NA, FALSE, "logit", 0, 1
    )
  )
)

# The module types whose form is a selectivity form, read by age or by length
# as the `dimension` of their rows says (check_dimension_rows()).
dimension_module_names <- c("Selectivity", "Retention")

# The Selectivity module type. Its labels are those of its forms, whose rules
# sit with each form. See "Module declarations" in R/module_registry.R.
selectivity_declaration <- list(
  forms = "selectivity_forms",
  owner = "fleet",
  required = TRUE,
  labels = NULL
)
