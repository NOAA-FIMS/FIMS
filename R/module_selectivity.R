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

#' Double normal selectivity
#'
#' The double normal with a plateau of Methot and Wetzel (2013), size pattern
#' 24 and age pattern 20 in Stock Synthesis. A normal ascending limb rises
#' from selectivity_first at first_bin to 1 at peak, selectivity is 1 from
#' peak to top, and a normal descending limb falls to selectivity_last at
#' last_bin:
#'   top = peak + bin_width +
#'     plateau_fraction (0.99 last_bin - peak - bin_width),
#'   ascending = selectivity_first + (1 - selectivity_first)
#'     (exp(-(x - peak)^2 / width_asc) - a_first) / (1 - a_first),
#'   descending = 1 + (selectivity_last - 1)
#'     (exp(-(x - top)^2 / width_desc) - 1) / (d_last - 1),
#' where a_first and d_last are the 2 normals at first_bin and last_bin.
#' Logistic joins j(t) = 1 / (1 + exp(-20 t / (1 + |t|))) pass from 1 piece
#' to the next:
#'   S(x) = ascending (1 - j(x - peak)) +
#'     j(x - peak) ((1 - j(x - top)) + j(x - top) descending).
#' Each join is about 1 unit of x wide, so the curve with the same values
#' matches Stock Synthesis only in its length unit, usually cm. Below
#' first_bin, selectivity is its value at first_bin times (x / first_bin)^2,
#' so it keeps falling to 0 at 0 rather than staying at selectivity_first
#' for the smallest fish. Above last_bin, it keeps its value at
#' last_bin. The codes of Stock Synthesis that turn off the scaling of an end
#' are not used.
#'
#' @param x The value of each bin: the age, or the midpoint of a length
#'   bin.
#' @param peak The x where the plateau starts.
#' @param plateau_fraction Where the plateau ends, as a share of the x from
#'   peak + bin_width to 0.99 last_bin.
#' @param width_asc,width_desc The widths of the ascending and descending
#'   normals, in x units squared: 2 times their variance.
#' @param selectivity_first,selectivity_last Selectivity at first_bin and at
#'   last_bin.
#' @param first_bin,last_bin The x where selectivity_first and
#'   selectivity_last apply.
#' @param bin_width The shortest plateau.
#' @references Methot, R.D., and Wetzel, C.R. 2013. Stock synthesis: a
#'   biological and statistical framework for fish stock assessment and
#'   fishery management. Fisheries Research 142: 86-99.
#'   \doi{10.1016/j.fishres.2012.10.012}
#' @noRd
double_normal_selectivity <- function(x, peak, plateau_fraction, width_asc,
                                      width_desc, selectivity_first,
                                      selectivity_last, first_bin, last_bin,
                                      bin_width) {
  # Hold x between first_bin and last_bin. pmax() and pmin() stop on AD
  # values, such as a length at age (test-lint-model-code.R), so abs() gives
  # the same max and min with their derivatives.
  above_first <- (x + first_bin + abs(x - first_bin)) / 2
  inside <- (above_first + last_bin - abs(above_first - last_bin)) / 2
  top <- peak + bin_width +
    plateau_fraction * (0.99 * last_bin - peak - bin_width)
  ascending_at_first <- exp(-(first_bin - peak)^2 / width_asc)
  descending_at_last <- exp(-(last_bin - top)^2 / width_desc)
  ascending <- selectivity_first + (1 - selectivity_first) *
    (exp(-(inside - peak)^2 / width_asc) - ascending_at_first) /
    (1 - ascending_at_first)
  descending <- 1 + (selectivity_last - 1) *
    (exp(-(inside - top)^2 / width_desc) - 1) / (descending_at_last - 1)
  join <- function(distance) {
    1 / (1 + exp(-20 * distance / (1 + abs(distance))))
  }
  join_peak <- join(inside - peak)
  join_top <- join(inside - top)
  selectivity <- ascending * (1 - join_peak) +
    join_peak * ((1 - join_top) + join_top * descending)
  # 1e-300 makes the ratio 1, not 0 / 0, above a first_bin of 0, such as age
  # 0, and changes no other ratio.
  below_first <- (x + first_bin - abs(x - first_bin)) / 2
  selectivity * ((below_first + 1e-300) / (first_bin + 1e-300))^2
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
  # A dome on the bins: its peak half way from the first to the last bin, a
  # plateau that ends about half way from there to the last bin, normal
  # limbs whose sqrt(width) is a
  # quarter of the range of the bins, and selectivity 0.01 at the first bin
  # and 0.5 at the last. first_bin, last_bin, and bin_width start at the
  # first and last bins and their median width. They are the user's fixed
  # inputs and are not estimated (check_double_normal_rows()).
  DoubleNormal = fims_form(
    evaluate = double_normal_selectivity,
    parameters = function(data, bins) {
      x <- bins[["x"]]
      first_bin <- x[1]
      last_bin <- x[length(x)]
      width <- ((last_bin - first_bin) / 4)^2
      tibble::tibble(
        label = c(
          "peak", "plateau_fraction", "width_asc", "width_desc",
          "selectivity_first", "selectivity_last", "first_bin", "last_bin",
          "bin_width"
        ),
        value = c(
          (first_bin + last_bin) / 2, 0.5, width, width, 0.01, 0.5,
          first_bin, last_bin, stats::median(diff(x))
        ),
        estimation_type = c(rep("fixed_effects", 6), rep("constant", 3))
      )
    },
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "peak", NA, NA, FALSE, "identity", -Inf, Inf,
      "plateau_fraction", NA, NA, FALSE, "logit", 0, 1,
      "width_asc", NA, NA, FALSE, "log", 0, Inf,
      "width_desc", NA, NA, FALSE, "log", 0, Inf,
      "selectivity_first", NA, NA, FALSE, "logit", 0, 1,
      "selectivity_last", NA, NA, FALSE, "logit", 0, 1,
      "first_bin", NA, "no", FALSE, "identity", -Inf, Inf,
      "last_bin", NA, "no", FALSE, "identity", -Inf, Inf,
      "bin_width", NA, "no", FALSE, "log", 0, Inf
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
