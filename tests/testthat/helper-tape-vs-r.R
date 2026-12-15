# Helpers for test-integration-tape-vs-r.R and test-seeded-errors.R, which
# compare the RTMB tape of fims_model() with the same function run in plain R.
#
# RTMB records fims_model() once, with parameters as AD values, and replays
# that tape at every other point. R code that turns an estimated value into
# an ordinary number, or a path chosen from one, is kept on the tape as a
# constant. Plain R runs the code again at each point, so it has no such
# constant. Where the 2 differ, the tape is wrong.
#
# fit_fims() gives RTMB::MakeADFun() the function
# `function(parameters) fims_model(parameters, model_data)`. RTMB calls it
# with the flat parameter list ("module.fleet.label", and "name|random" and
# "name|fixed" for a split parameter), with the map applied: a constant value
# stays at its starting value, and values that share 1 estimate get the same
# value. `obj$env$parList(par = x)` builds that list from a vector `x` of the
# estimated values, so plain R gets what the tape gets.
#
# With random effects, obj$fn() is the Laplace approximation of the marginal
# likelihood, not fims_model(). So the tape is evaluated with obj$env$f(),
# the tape of fims_model() itself: the joint negative log-likelihood of the
# fixed and random effects that the Laplace approximation integrates. Without
# random effects, obj$fn() and obj$gr() call obj$env$f() too.

#' Record a model as fit_fims() does, with the matching plain-R objective
#'
#' @param parameters A parameter tibble.
#' @param data A FIMSFrame.
#' @return A list with the objective from fit_fims() (`obj`), random effects
#'   kept, and `plain_r`, fims_model() in plain R as a function of a vector of
#'   the fixed and random effects.
record_tape_and_plain_r <- function(parameters, data) {
  # rtmb_objective() is in helper-integration-tests-cpp-reference.R.
  model <- rtmb_objective(parameters, data, laplace = TRUE)
  obj <- model[["obj"]]
  # fit_fims() sets these 2 for the tape. They only choose what is reported,
  # not the likelihood.
  model_data <- model[["input"]][["model_data"]]
  model_data[["adreport"]] <- FALSE
  model_data[["report_age_to_length_conversion_derived_tensor"]] <- FALSE
  plain_r <- function(x) {
    FIMS:::fims_model(obj[["env"]][["parList"]](par = x), model_data)
  }
  list(obj = obj, plain_r = plain_r)
}

#' Compare the tape with plain R at random points near the starting values
#'
#' Each point moves every fixed and random effect from its starting value by
#' a uniform amount between -0.2 and 0.2, on the scale it is estimated on.
#' The joint negative log-likelihood is compared at every point. The
#' gradient is compared with central differences of plain R at the first
#' `n_gradient_points` points. A gradient below 1e-6 * max(|f|, 1) in plain
#' R, where `f` is the objective, is near 0. Its relative error is not
#' checked, but the tape's gradient must be within that bound of it, so a
#' derivative on the tape that plain R does not have is still found. The
#' bound is above the noise in central differences, about 2e-11 * |f| from
#' rounding and up to about 0.02 from the staircase below. A derivative
#' smaller than the bound that is lost on the tape is not found.
#'
#' Central differences are only as good as the objective is smooth. Where
#' plain R subtracts 2 numbers that are nearly equal, such as the cumulative
#' normal probabilities at the 2 edges of a length bin far above the mean,
#' the objective is a fine staircase. The slope of each stair can differ from
#' the slope of the formula, which is the AD gradient. A central difference
#' with a step of 1e-5 gives the slope of 1 stair or a few. So a value whose
#' gradient differs is compared again with a step of 1e-3, which spans many
#' stairs, and fails only if it differs at both steps. A derivative that is
#' wrong on the tape differs at any step.
#'
#' @param parameters A parameter tibble.
#' @param data A FIMSFrame.
#' @param n_points Number of points.
#' @param n_gradient_points Number of points, from the first, where the
#'   gradient is compared.
#' @param seed The seed for the points. Point k is the starting values plus
#'   row k of `withr::with_seed(seed, matrix(stats::runif(n_points * n, -0.2,
#'   0.2), n_points))`, where n is the number of fixed and random effects.
#' @return A list. `value_failures` has 1 line per point where the objective
#'   differs by more than 1e-10 relative or is not finite. `gradient_failures`
#'   has 1 line per point and value whose gradient fails the check above,
#'   giving the point, the value's name and position, its value, and the
#'   gradient on the tape and in plain R. Both are empty when the tape matches
#'   plain R. `larger_step_only` lists, the same way, the values that match
#'   only with the step of 1e-3. `n_gradient_values` is the number of
#'   gradient values checked.
compare_tape_with_plain_r <- function(parameters, data, n_points = 20,
                                      n_gradient_points = n_points,
                                      seed = 1) {
  model <- record_tape_and_plain_r(parameters, data)
  taped <- model[["obj"]][["env"]][["f"]]
  plain_r <- model[["plain_r"]]
  start <- model[["obj"]][["env"]][["par"]]
  # RTMB repeats a parameter's name for each of its values, so each value is
  # named by its position too, such as "InitialNumbers.log_init_naa[3]".
  value_names <- paste0(
    names(start), "[",
    stats::ave(seq_along(start), names(start), FUN = seq_along), "]"
  )
  moves <- withr::with_seed(seed, matrix(
    stats::runif(n_points * length(start), -0.2, 0.2), n_points
  ))
  central_difference <- function(x, index, step_size) {
    plus <- replace(x, index, x[[index]] + step_size)
    minus <- replace(x, index, x[[index]] - step_size)
    (plain_r(plus) - plain_r(minus)) / (2 * step_size)
  }
  value_failures <- character(0)
  gradient_failures <- character(0)
  larger_step_only <- character(0)
  for (point in seq_len(n_points)) {
    x <- start + moves[point, ]
    point_label <- paste0(
      "point ", point, " of ", n_points, " (seed ", seed, ")"
    )
    taped_value <- taped(x, order = 0)
    plain_value <- plain_r(x)
    if (!is.finite(taped_value) || !is.finite(plain_value) ||
      abs(taped_value - plain_value) > 1e-10 * abs(plain_value)) {
      value_failures <- c(value_failures, paste0(
        point_label, ": objective on the tape ", signif(taped_value, 10),
        ", in plain R ", signif(plain_value, 10)
      ))
    }
    if (point > n_gradient_points) {
      next
    }
    taped_gradient <- as.vector(taped(x, order = 1))
    plain_gradient <- vapply(seq_along(x), function(index) {
      central_difference(x, index, step_size = 1e-5)
    }, numeric(1))
    near_zero_scale <- 1e-6 * max(abs(plain_value), 1)
    is_near_zero <- abs(plain_gradient) < near_zero_scale
    error <- abs(taped_gradient - plain_gradient)
    fails <- !is.finite(taped_gradient) | !is.finite(plain_gradient) |
      (is_near_zero & error > near_zero_scale) |
      (!is_near_zero & error > 1e-4 * abs(plain_gradient))
    matches_larger_step <- rep(FALSE, length(x))
    for (index in which(fails & !is_near_zero & is.finite(plain_gradient))) {
      larger_step <- central_difference(x, index, step_size = 1e-3)
      matches_larger_step[index] <- abs(taped_gradient[index] - larger_step) <=
        1e-4 * abs(larger_step)
    }
    describe <- function(is_listed) {
      paste0(
        point_label, ": ", value_names[is_listed], " = ",
        signif(x[is_listed], 6), ", gradient on the tape ",
        signif(taped_gradient[is_listed], 6), ", in plain R ",
        signif(plain_gradient[is_listed], 6)
      )
    }
    if (any(fails & !matches_larger_step)) {
      gradient_failures <- c(
        gradient_failures, describe(fails & !matches_larger_step)
      )
    }
    if (any(matches_larger_step)) {
      larger_step_only <- c(larger_step_only, describe(matches_larger_step))
    }
  }
  list(
    value_failures = value_failures,
    gradient_failures = gradient_failures,
    larger_step_only = larger_step_only,
    n_gradient_values = length(start) * min(n_points, n_gradient_points)
  )
}
