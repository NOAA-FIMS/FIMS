# Densities: log densities for data, priors and processes
#
# Every density is 1 entry of density_functions at the bottom of this file.
# Its log density takes (observed, expected, ...): the values it scores, their
# expected values, then its own parameters (e.g., log_sd) by name.
# R/densities.R finds where each comes from, and model_likelihood() negates
# the sum.
#
# A density with a `formula` can score data. It can also score a prior whose
# rows give its own parameters, as dnorm and dlnorm do with log_sd. It
# returns 1 value per observation, so each can be reported, and 0 for a
# missing (NA) observation. Which observations are missing is data, so
# skipping them does not branch on an estimated value. A prior or process
# scores parameters, which are never NA (check_finite_values()), so it scores
# every value. A process structure (AR1, random walk) has no `formula` and
# returns 1 total, because its values are not independent.
# The normal and lognormal also take `osa_observed`, the non-missing
# observations (their logs for the lognormal) that model_likelihood() marks
# for OSA residuals.
#
# RTMB::dnorm() and the other RTMB:: densities are written out in full: they
# work on both AD values and ordinary numbers, while stats::dnorm() fails on
# AD values.
#
# To add a density, write its log density and draw functions here and add 1
# entry to density_functions.

#' Stop unless there is 1 expected value per observation, and each family
#' parameter has 1 value or 1 per observation
#'
#' Recycling a vector of another length would compare observations with the
#' wrong expected values, with no error. Expected values come from the model,
#' such as the expected growth increments from a growth module, so each
#' observation needs its own. A family parameter, such as the sd, can be 1
#' value shared by all observations.
#'
#' @param n_observations Number of observations.
#' @param ... The expected values first, by the name the family uses (such
#'   as `log_expected`), then the family's own parameters by name (such as
#'   `log_sd`).
#' @noRd
check_density_lengths <- function(n_observations, ...) {
  input_lengths <- vapply(list(...), length, integer(1))
  # The first input is the expected values, which need 1 per observation.
  is_wrong <- c(
    input_lengths[1] != n_observations,
    !input_lengths[-1] %in% c(1L, n_observations)
  )
  if (any(is_wrong)) {
    cli::cli_abort(c(
      "x" = "{.val {names(input_lengths)[is_wrong]}} {?has/have} length{?s}
      {.val {input_lengths[is_wrong]}} for {.val {n_observations}}
      observation{?s}.",
      "i" = "Expected values need 1 value per observation. The family's
      parameters, such as the standard deviation, need 1 value, or 1 per
      observation.",
      "i" = "Check that the model gives 1 expected value per data row. Count
      the rows by fleet and type with
      {.code dplyr::count(get_data(data), fleet, type)}."
    ))
  }
  invisible(n_observations)
}

#' Normal log density for data
#'
#' @param observed Observed values.
#' @param expected Expected values, same length as `observed`.
#' @param log_sd Log standard deviation, same length as `observed` or length 1.
#' @param osa_observed The non-missing observations, in the order of
#'   `observed[!is.na(observed)]`. model_likelihood() passes them marked with
#'   RTMB::OBS(), for OSA residuals (osa_residuals()).
#' @noRd
normal_lpdf <- function(observed, expected, log_sd,
                        osa_observed = observed[!is.na(observed)]) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector.
  "[<-" <- RTMB::ADoverload("[<-")
  n_observations <- length(observed)
  check_density_lengths(n_observations, expected = expected, log_sd = log_sd)
  standard_deviation <- rep_len(exp(log_sd), n_observations)
  # `osa_observed` has only the non-missing observations, so the missing ones
  # are found from `observed`.
  is_observed <- !is.na(observed)
  log_density <- numeric(n_observations)
  log_density[is_observed] <- RTMB::dnorm(
    osa_observed, expected[is_observed],
    standard_deviation[is_observed],
    log = TRUE
  )
  # Compositions keep their years-by-ages (or bins) shape, so each cell's log
  # density stays with its year in the report.
  if (is.matrix(observed)) {
    log_density <- RTMB::matrix(log_density, nrow(observed), ncol(observed))
  }
  log_density
}

#' Lognormal log density for data
#'
#' log(observed) ~ Normal(log_expected, sd), as the density of the observation
#' itself: dlnorm(x) = dnorm(log(x)) - log(x). So it includes the -log(x)
#' Jacobian term. For data the term does not depend on the parameters, so it
#' changes the objective but not the estimates. For a prior, x is the
#' parameter's value, so the term changes the estimates too.
#'
#' @param observed Observed values on the natural scale.
#' @param log_expected Expected values on the log scale.
#' @param log_sd Log of the standard deviation of log(observed).
#' @param osa_observed log() of the non-missing observations, in the order of
#'   `observed[!is.na(observed)]`. model_likelihood() passes them marked with
#'   RTMB::OBS(), for OSA residuals (osa_residuals()).
#' @noRd
lognormal_lpdf <- function(observed, log_expected, log_sd,
                           osa_observed = log(observed[!is.na(observed)])) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector.
  "[<-" <- RTMB::ADoverload("[<-")
  n_observations <- length(observed)
  check_density_lengths(
    n_observations,
    log_expected = log_expected, log_sd = log_sd
  )
  standard_deviation <- rep_len(exp(log_sd), n_observations)
  # `osa_observed` has only the non-missing observations, so the missing ones
  # are found from `observed`.
  is_observed <- !is.na(observed)
  log_density <- numeric(n_observations)
  # dnorm(log(x)) - log(x), as RTMB::dlnorm() computes it. The log
  # observations are marked because they are normal, which the fullGaussian
  # OSA method needs. The -log(x) Jacobian uses the data, not the marked
  # values, so the marked log values keep a normal density.
  log_density[is_observed] <- RTMB::dnorm(
    osa_observed, log_expected[is_observed],
    standard_deviation[is_observed],
    log = TRUE
  ) - log(observed[is_observed])
  # Compositions keep their years-by-ages (or bins) shape, so each cell's log
  # density stays with its year in the report.
  if (is.matrix(observed)) {
    log_density <- RTMB::matrix(log_density, nrow(observed), ncol(observed))
  }
  log_density
}

#' Multinomial log probability for data
#'
#' log p(x) = lgamma(sum(x) + 1) - sum(lgamma(x + 1)) + sum(x log(prob))
#'
#' Counts are not rounded (stats::dmultinom() rounds them) and `prob` is used
#' as given, so each row should already sum to 1. A row with any missing value
#' is skipped. Each row's value is shared equally among its bins, so the
#' per-bin values in get_estimates() sum to the row's value.
#'
#' @param observed Matrix of observed counts, 1 row per year (or length bin).
#' @param prob Matrix of expected proportions, same shape as `observed`.
#' @return Matrix the same shape as `observed`.
#' @noRd
multinomial_lpmf <- function(observed, prob) {
  # RTMB: lets `x[i, ] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  check_density_lengths(length(observed), prob = prob)
  # Each row of `prob` is read with the same row of `observed`, so a `prob`
  # of the right length but another shape would give each year the wrong
  # proportions with no error.
  if (!identical(dim(prob), dim(observed))) {
    cli::cli_abort(c(
      "x" = "{.var prob} has {.val {NROW(prob)}} row{?s} and
      {.val {NCOL(prob)}} column{?s} for {.val {nrow(observed)}} row{?s} and
      {.val {ncol(observed)}} column{?s} of observed counts.",
      "i" = "Expected proportions need the shape of the observed counts: 1
      row per year (or length bin) and 1 column per bin."
    ))
  }
  log_probability <- matrix(0, nrow(observed), ncol(observed))
  for (row_index in seq_len(nrow(observed))) {
    counts <- observed[row_index, ]
    if (anyNA(counts)) {
      next
    }
    row_value <- lgamma(sum(counts) + 1) - sum(lgamma(counts + 1)) +
      sum(counts * log(prob[row_index, ]))
    log_probability[row_index, ] <- row_value / ncol(observed)
  }
  log_probability
}

# Draws for simulation -----------------------------------------------------
#
# 1 per data family, with the same arguments, returning new observations the
# same shape as `observed` (NA where `observed` is NA). Used by
# simulate_fims(), with ordinary numbers.

lognormal_draw <- function(observed, log_expected, log_sd) {
  n_observations <- length(observed)
  draws <- exp(stats::rnorm(
    n_observations, rep_len(log_expected, n_observations),
    rep_len(exp(log_sd), n_observations)
  ))
  # rnorm() returns a vector, so rebuild a composition matrix.
  if (is.matrix(observed)) {
    draws <- matrix(draws, nrow(observed), ncol(observed))
  }
  replace(draws, is.na(observed), NA)
}

normal_draw <- function(observed, expected, log_sd) {
  n_observations <- length(observed)
  draws <- stats::rnorm(
    n_observations, rep_len(expected, n_observations),
    rep_len(exp(log_sd), n_observations)
  )
  # rnorm() returns a vector, so rebuild a composition matrix.
  if (is.matrix(observed)) {
    draws <- matrix(draws, nrow(observed), ncol(observed))
  }
  replace(draws, is.na(observed), NA)
}

#' Multinomial draws, 1 row at a time
#'
#' The sample size is the observed row total, rounded. Observed counts are
#' proportions times a sample size, so they need not be whole numbers.
#' @noRd
multinomial_draw <- function(observed, prob) {
  draws <- observed
  for (row_index in seq_len(nrow(observed))) {
    if (anyNA(observed[row_index, ])) {
      next
    }
    draws[row_index, ] <- stats::rmultinom(1, round(sum(observed[row_index, ])), prob[row_index, ])
  }
  draws
}

# Process log densities --------------------------------------------------------
#
# An iid process is scored with normal_lpdf(), each value on its own. The
# AR1 process and the random walk below take `values`, a
# parameter that varies by year or by age, and `expected_mean`, its mean with
# the same shape (or 1 value). They go from each value to the next in the
# vector's order, which is year or age order (initialize_parameters()). The SD is the SD of
# 1 step (the innovation SD). Correlation rho is estimated as logit_rho, with
# rho = 2 / (1 + exp(-logit_rho)) - 1. So rho is between -1 and 1, and
# logit_rho = log(3) gives rho = 0.5.
#
# `steps` is the number of steps from each value to the next, more than 1
# across constant values (process_densities(), process_steps()). NULL means
# 1 step each.

#' Stop unless a process mean and sd have 1 value or 1 per process value
#'
#' Recycling a vector of another length would score a value with the mean or
#' sd of another value, with no error.
#' @noRd
check_process_lengths <- function(n_values, ...) {
  input_lengths <- vapply(list(...), length, integer(1))
  is_wrong <- !input_lengths %in% c(1L, n_values)
  if (any(is_wrong)) {
    cli::cli_abort(c(
      "x" = "{.val {names(input_lengths)[is_wrong]}} {?has/have} length{?s}
      {.val {input_lengths[is_wrong]}} for {.val {n_values}} process
      value{?s}.",
      "i" = "A process mean or sd needs 1 value, or 1 per process value.",
      "i" = "Count the rows of each process and prior with
      {.code dplyr::count(parameters, module_name, fleet, label,
      target_label)}."
    ))
  }
  invisible(n_values)
}

#' First-order autoregressive process around the mean (AR1)
#'
#' x_t - m_t = rho (x_(t-1) - m_(t-1)) + e_t, e_t ~ Normal(0, sd). The first
#' value comes from the stationary distribution, x_1 ~ Normal(m_1,
#' sd / sqrt(1 - rho^2)). With rho = 0 this is the iid normal process. Across
#' k steps the correlation is rho^k and the conditional SD is
#' sd * sqrt((1 - rho^(2k)) / (1 - rho^2)), so the density of values with
#' gaps is the AR1 density of those values alone.
#'
#' @param values The process values.
#' @param expected_mean Their mean, the same shape or 1 value.
#' @param log_sd Log of the SD, 1 value.
#' @param logit_rho The correlation on the logit scale.
#'   rho = inv_logit(-1, 1, logit_rho) is between -1 and 1.
#' @param steps Steps from each value to the next, or NULL for 1 each.
#' @noRd
ar1_process_lpdf <- function(values, expected_mean, log_sd, logit_rho,
                             steps = NULL) {
  if (is.matrix(values) && ncol(values) > 1) {
    cli::cli_abort(c(
      "x" = "This parameter has {.val {ncol(values)}} columns (ages), so it
      varies by year and by age.",
      "i" = "An AR1 process varies by year or by age, not both. Use an iid
      process, {.code (1 | age:year)}, for a parameter that varies by age and
      year.",
      "i" = "Check the target rows with {.code dplyr::filter(parameters,
      re_structure == \"ar1\")}."
    ))
  }
  # The first value comes from the stationary distribution, which needs the
  # same sd and rho for every value.
  if (length(log_sd) != 1 || length(logit_rho) != 1) {
    cli::cli_abort(c(
      "x" = "An AR1 process has {.val {length(log_sd)}} sd value{?s} and
      {.val {length(logit_rho)}} rho value{?s}.",
      "i" = "An AR1 process has 1 sd and 1 rho for all its values. Give 1
      {.val log_sd} row and 1 {.val logit_rho} row with no {.var timing},
      as {.fn add_process} does.",
      "i" = "Count the rows with {.code dplyr::filter(parameters,
      label %in% c(\"log_sd\", \"logit_rho\")) |> dplyr::count(module_name,
      fleet, label, target_label)}."
    ))
  }
  check_process_lengths(length(values), expected_mean = expected_mean)
  deviation <- values - rep_len(as.vector(expected_mean), length(values))
  standard_deviation <- exp(log_sd)
  rho <- inv_logit(-1, 1, logit_rho)
  n_values <- length(deviation)
  step_rho <- rho
  step_sd <- standard_deviation
  if (!is.null(steps)) {
    step_rho <- rho^steps
    step_sd <- standard_deviation * sqrt((1 - rho^(2 * steps)) / (1 - rho^2))
  }
  RTMB::dnorm(
    deviation[1], 0, standard_deviation / sqrt(1 - rho^2),
    log = TRUE
  ) +
    sum(RTMB::dnorm(
      deviation[-1], step_rho * deviation[-n_values], step_sd,
      log = TRUE
    ))
}

#' Random walk
#'
#' x_t = x_(t-1) + e_t, e_t ~ Normal(0, sd). Across k steps the SD is
#' sd * sqrt(k). A random walk has no mean, so `expected_mean` is ignored. It
#' is an argument only so every density is called the same way. The first
#' value has no density term because it is a fixed effect (add_process()
#' makes it one).
#'
#' @inheritParams ar1_process_lpdf
#' @noRd
random_walk_process_lpdf <- function(values, expected_mean, log_sd,
                                     steps = NULL) {
  if (is.matrix(values) && ncol(values) > 1) {
    cli::cli_abort(c(
      "x" = "This parameter has {.val {ncol(values)}} columns (ages), so it
      varies by year and by age.",
      "i" = "A random walk varies by year or by age, not both. Use an iid
      process, {.code (1 | age:year)}, for a parameter that varies by age and
      year.",
      "i" = "Check the target rows with {.code dplyr::filter(parameters,
      re_structure == \"rw\")}."
    ))
  }
  # n values have n - 1 steps, so an sd for each value would need a rule for
  # which value each step belongs to.
  if (length(log_sd) != 1) {
    cli::cli_abort(c(
      "x" = "A random walk has {.val {length(log_sd)}} sd values.",
      "i" = "A random walk has 1 sd for every step. Give 1 {.val log_sd} row
      with no {.var timing}, as {.fn add_process} does.",
      "i" = "Count the rows with {.code dplyr::filter(parameters,
      label == \"log_sd\") |> dplyr::count(module_name, fleet,
      target_label)}."
    ))
  }
  n_values <- length(values)
  step_sd <- exp(log_sd)
  if (!is.null(steps)) {
    step_sd <- step_sd * sqrt(steps)
  }
  sum(RTMB::dnorm(values[-1], values[-n_values], step_sd, log = TRUE))
}

# Draws from the process densities, for simulation. Each takes the arguments
# of its log density and returns new values the same shape as `values`.

ar1_process_draw <- function(values, expected_mean, log_sd, logit_rho,
                             steps = NULL) {
  n_values <- length(values)
  standard_deviation <- exp(log_sd)
  rho <- inv_logit(-1, 1, logit_rho)
  step_rho <- rep(rho, n_values - 1)
  step_sd <- rep(standard_deviation, n_values - 1)
  if (!is.null(steps)) {
    step_rho <- rho^steps
    step_sd <- standard_deviation * sqrt((1 - rho^(2 * steps)) / (1 - rho^2))
  }
  deviation <- numeric(n_values)
  deviation[1] <- stats::rnorm(1, 0, standard_deviation / sqrt(1 - rho^2))
  for (value in seq_len(n_values)[-1]) {
    deviation[value] <- step_rho[value - 1] * deviation[value - 1] +
      stats::rnorm(1, 0, step_sd[value - 1])
  }
  values[] <- rep_len(as.vector(expected_mean), n_values) + deviation
  values
}

#' The first value is a fixed effect and keeps its value.
#' @noRd
random_walk_process_draw <- function(values, expected_mean, log_sd,
                                     steps = NULL) {
  n_values <- length(values)
  step_sd <- exp(log_sd)
  if (!is.null(steps)) {
    step_sd <- step_sd * sqrt(steps)
  }
  values[] <- values[1] +
    c(0, cumsum(stats::rnorm(n_values - 1, 0, step_sd)))
  values
}

# Densities --------------------------------------------------------------------
#
# Keyed by name. A data set names its density in its uncertainty formula, e.g.,
# "~ dlnorm(meanlog = log_catch_expected, sdlog = 0.01)", and a prior in its
# `distribution` column (prior_family()). An iid process is normal, and an
# AR1 process or random walk is named by its `re_structure`. Each entry has:
# - lpdf: the log density, called with (observed, expected), then its own
#   parameters by name.
# - draw: the matching draw for simulate_fims(), with the same arguments, or
#   NULL for a density that cannot be simulated.
# - distribution: its name in the get_estimates() table.
# - formula: for a density that data and priors use, the argument names an
#   uncertainty formula uses for it. NULL for a process structure.
#   - expected: the formula's name for the expected values, e.g., "meanlog".
#   - parameters: the formula's names for its own parameters, e.g., "sdlog".
#   - values: turns the parsed uncertainty column (parse_data_distribution())
#     into those parameters by the names lpdf uses, e.g., log_sd.
# - steps: TRUE for a process structure whose values are serially
#   correlated. process_densities() then passes the steps between the values
#   it scores (process_steps()), which its lpdf and draw take as `steps`.
#   Without it, a gap left by constant values would count as 1 step.
# This order sets the column order of parse_data_distribution(). dnorm,
# dlnorm and dmultinom come first, in the order of FIMS::fims_distributions,
# so the columns match that table.
density_functions <- list(
  dnorm = list(
    lpdf = normal_lpdf,
    draw = normal_draw,
    distribution = "normal",
    formula = list(
      expected = "mean",
      parameters = "sd",
      values = function(uncertainty) {
        list(log_sd = log(unlist(uncertainty[["sd"]])))
      }
    )
  ),
  dlnorm = list(
    lpdf = lognormal_lpdf,
    draw = lognormal_draw,
    distribution = "log_normal",
    formula = list(
      expected = "meanlog",
      parameters = "sdlog",
      values = function(uncertainty) {
        list(log_sd = log(unlist(uncertainty[["sdlog"]])))
      }
    )
  ),
  dmultinom = list(
    lpdf = multinomial_lpmf,
    draw = multinomial_draw,
    distribution = "multinomial",
    formula = list(
      expected = "prob",
      parameters = "size",
      values = function(uncertainty) list()
    )
  ),
  # The innovations of an AR1 process and the steps of a random walk are
  # normal, so their sd rows are labeled "normal" in get_estimates().
  ar1 = list(
    lpdf = ar1_process_lpdf,
    draw = ar1_process_draw,
    distribution = "normal",
    formula = NULL,
    steps = TRUE
  ),
  rw = list(
    lpdf = random_walk_process_lpdf,
    draw = random_walk_process_draw,
    distribution = "normal",
    formula = NULL,
    steps = TRUE
  )
)

#' The densities with a `formula`, which data and priors can name
#'
#' Read from density_functions each time, so a density added to it (for
#' example in a test) is found.
#' @noRd
data_families <- function() {
  Filter(function(entry) !is.null(entry[["formula"]]), density_functions)
}
