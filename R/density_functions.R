# Densities: log densities for data, priors and processes
#
# Every density is 1 entry of density_functions at the bottom of this file.
# Its log density takes (observed, expected, ...): the values it scores, their
# expected values, then its own parameters (e.g., log_sd) by name.
# R/density_terms.R finds where each comes from, and model_likelihood() negates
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
# A density with an `osa` function, as the normal and lognormal have, also
# takes `osa_observed`, the non-missing observations on the scale where they
# are normal (their logs for the lognormal), which model_likelihood() marks
# for OSA residuals.
#
# RTMB::dnorm() and the other RTMB:: densities are written out in full: they
# work on both AD values and ordinary numbers, while stats::dnorm() fails on
# AD values.
#
# To add a density, write its log density and draw functions here and add 1
# entry to density_functions, made by fims_density().

#' Make a density
#'
#' Each entry of density_functions is made by fims_density(), which stops the
#' package build when the entry's draw or formula does not match its log
#' density, as fims_form() does for forms, rather than a model later.
#'
#' @param lpdf The log density, called with (observed, expected), then its
#'   own parameters by name.
#' @param draw The matching draw for simulate_fims(), with the arguments of
#'   `lpdf` other than `osa_observed`, or NULL for a density that cannot be
#'   simulated.
#' @param distribution Its name in the get_estimates() table.
#' @param formula NULL for a process structure. For a density that data and
#'   priors can name, the argument names an uncertainty formula uses for it:
#'   - `expected`: the formula's name for the expected values, such as
#'     "meanlog".
#'   - `parameters`: the formula's names for its own parameters, such as
#'     "sdlog".
#'   - `values`: a function that turns the parsed uncertainty column
#'     (parse_data_distribution()) into those parameters by the names `lpdf`
#'     uses, such as `log_sd`. It may stop or warn, and
#'     initialize_likelihoods() names the data set in its messages.
#'     unfitted_parameters() also calls it, with 1 for each parameter.
#'   - `write`: the reverse of `values`. It takes the parameters by the names
#'     `lpdf` uses and returns them by the formula's names, for the
#'     `fitted_uncertainty` column of get_estimates(). A parameter that is
#'     never fitted, such as the multinomial `size` and offsets, need not be
#'     written, and the formula keeps it as given.
#' @param steps TRUE for a process structure whose values are serially
#'   correlated. process_densities() then passes the steps between the values
#'   it scores (process_steps()), which its lpdf and draw take as `steps`.
#'   Without it, a gap left by constant values would count as 1 step.
#' @param check NULL, or a function of `observed` and `parameters` (the
#'   formula's parameters by its names, each 1 value or 1 per observation)
#'   that returns 1 problem per observation as text, such as "a value of 0
#'   or less", and NA where there is none. `observed` is NA where it is not
#'   known, as when a formula is parsed. parse_data_distribution(),
#'   FIMSFrame(), add_priors() and prior_densities() stop on a problem, so
#'   the objective is not left NaN.
#' @param osa NULL, or a function that returns the non-missing observations
#'   on the scale where the density is normal, such as their logs for the
#'   lognormal. The data sets of a data type with `osa` TRUE that use the
#'   density are then marked for OSA residuals (osa_observations()), and
#'   `lpdf` takes the marked values as `osa_observed`.
#' @param skips NULL, or a function of `observed` that returns TRUE for each
#'   observation `lpdf` scores nothing for although it is not missing, such
#'   as each bin of a multinomial year that has a missing bin. get_estimates()
#'   shows those as missing.
#' @return A list with the arguments, for density_functions.
#' @noRd
fims_density <- function(lpdf, draw, distribution, formula = NULL,
                         steps = FALSE, check = NULL, osa = NULL,
                         skips = NULL) {
  # A short name for the log density, such as normal_lpdf, so an error when
  # the package is built says which density it is about.
  lpdf_name <- rlang::as_label(rlang::enexpr(lpdf))
  lpdf_arguments <- names(formals(lpdf))
  draw_arguments <- setdiff(lpdf_arguments, "osa_observed")
  if (!is.null(draw) && !identical(names(formals(draw)), draw_arguments)) {
    cli::cli_abort(c(
      "x" = "The draw of {.code {lpdf_name}} has the arguments
      {.val {names(formals(draw))}}.",
      "i" = "A draw takes the arguments of its log density other than
      {.arg osa_observed}: {.val {draw_arguments}}."
    ))
  }
  if (!is.null(formula)) {
    if (is.null(formula[["write"]])) {
      cli::cli_abort(c(
        "x" = "The formula of {.code {lpdf_name}} has no {.fn write}.",
        "i" = "A formula needs {.fn write}, the reverse of {.fn values}, for
        the {.var fitted_uncertainty} column of {.fn get_estimates}."
      ))
    }
    # 1 of each of the formula's parameters, as the parser gives them. 0.37
    # rather than 1, which is its own inverse and square, so a write() that
    # misses such a step is found.
    example <- stats::setNames(
      rep(list(list(0.37)), length(formula[["parameters"]])),
      formula[["parameters"]]
    )
    lpdf_values <- formula[["values"]](example)
    if (!all(names(lpdf_values) %in% lpdf_arguments)) {
      cli::cli_abort(c(
        "x" = "The formula of {.code {lpdf_name}} has a {.fn values} that
        gives {.val {names(lpdf_values)}}.",
        "i" = "{.fn values} gives the formula's parameters by the names of
        the log density's arguments, {.val {lpdf_arguments}}."
      ))
    }
    written <- formula[["write"]](lpdf_values)
    if (!all(names(written) %in% formula[["parameters"]]) ||
      !isTRUE(all.equal(unlist(written), unlist(example[names(written)])))) {
      cli::cli_abort(c(
        "x" = "The formula of {.code {lpdf_name}} has a {.fn write} that
        does not give back the parameters {.fn values} was given.",
        "i" = "{.fn write} is the reverse of {.fn values}: it takes the log
        density's arguments and returns the formula's parameters,
        {.val {formula[['parameters']]}}."
      ))
    }
  }
  if (!is.null(osa) && !"osa_observed" %in% lpdf_arguments) {
    cli::cli_abort(c(
      "x" = "{.code {lpdf_name}} has an {.arg osa} function but no
      {.arg osa_observed} argument.",
      "i" = "A log density marked for OSA residuals takes the marked
      values as {.arg osa_observed}."
    ))
  }
  list(
    lpdf = lpdf, draw = draw, distribution = distribution, formula = formula,
    steps = steps, check = check, osa = osa, skips = skips
  )
}

#' The parameters of a density's formula that a fit never changes
#'
#' write() returns the parameters a fit can estimate, such as the normal
#' `sd`. The others, such as the multinomial `size` and offsets, come from
#' the `uncertainty` formulas and keep the values they give. This depends only on the
#' density, so values() and write() are given 1 for each parameter.
#'
#' @param formula The `formula` of a density (fims_density()).
#' @return The names of the parameters write() does not return.
#' @noRd
unfitted_parameters <- function(formula) {
  ones <- lapply(
    stats::setNames(nm = formula[["parameters"]]),
    function(parameter) list(1)
  )
  written <- formula[["write"]](formula[["values"]](ones))
  setdiff(formula[["parameters"]], names(written))
}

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

#' Beta log density for data
#'
#' The beta by its mean and precision: shape1 = mean * precision and
#' shape2 = (1 - mean) * precision, so the variance is
#' mean * (1 - mean) / (1 + precision). The precision is the phi of betareg
#' and glmmTMB's beta_family(). It is not named phi here, as FIMS uses phi_0
#' for unfished spawning biomass per recruit, and RTMB::dautoreg() takes the
#' AR1 correlation as phi.
#'
#' Any mean inside 0 to 1, such as an expected share of the catch, and any
#' precision above 0 give shapes above 0. A mean and an sd would not: the sd
#' must stay below sqrt(mean * (1 - mean)), a bound that moves with the
#' expected value during a fit. When (1 - mean) * precision is below about
#' 0.3, such as a share retained of 0.995 with precision 50, simulate_fims()
#' can draw exactly 1, as a draw that near 1 rounds to 1, and dbeta cannot
#' then fit it. For a share near 1, fit the other part instead, such as a
#' share discarded of 0.005 rather than a share retained of 0.995, because
#' a draw near 1 can round to exactly 1, which dbeta cannot score.
#'
#' @param observed Observed values, each inside 0 to 1.
#' @param expected Expected values inside 0 to 1, same length as `observed`.
#' @param log_precision Log of the precision, same length as `observed` or
#'   length 1.
#' @noRd
beta_lpdf <- function(observed, expected, log_precision) {
  # RTMB: lets `x[i] <- value` store AD values in a plain vector.
  "[<-" <- RTMB::ADoverload("[<-")
  n_observations <- length(observed)
  check_density_lengths(
    n_observations,
    expected = expected, log_precision = log_precision
  )
  precision <- rep_len(exp(log_precision), n_observations)
  is_observed <- !is.na(observed)
  log_density <- numeric(n_observations)
  log_density[is_observed] <- RTMB::dbeta(
    observed[is_observed],
    expected[is_observed] * precision[is_observed],
    (1 - expected[is_observed]) * precision[is_observed],
    log = TRUE
  )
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
#' Before a row is scored, `offset_expected` is added to each expected
#' proportion and `offset_observed` to each observed proportion. Both are
#' rescaled, so `prob` still sums to 1 and the counts to their sample size n.
#' With K bins, expected offset c_e and observed offset c_o:
#'
#' prob_k = (prob_k + c_e) / (1 + K c_e)
#' x_k = (x_k + c_o n) / (1 + K c_o)
#'
#' Offsets of 0 leave both as given. A count of 0 then adds 0, even where its
#' expected proportion is 0, as in stats::dmultinom(). A count above 0 where
#' the expected proportion is 0 makes the row -Inf, so an `offset_expected`
#' above 0 is needed where a selectivity of 0 can give one. With the same
#' value for both offsets, the likelihood is highest when the expected
#' proportions equal the observed ones.
#'
#' Counts are not rounded (stats::dmultinom() rounds them), and each row of
#' `prob` should already sum to 1. A row with any missing value is skipped.
#' Each row's value is shared equally among its bins, so the per-bin values
#' in get_estimates() sum to the row's value.
#'
#' @param observed Matrix of observed counts, 1 row per year (or length bin).
#' @param prob Matrix of expected proportions, same shape as `observed`.
#' @param offset_expected The offset added to each expected proportion, 0 or
#'   more.
#' @param offset_observed The offset added to each observed proportion, 0 or
#'   more.
#' @return Matrix the same shape as `observed`.
#' @noRd
multinomial_lpmf <- function(observed, prob, offset_expected,
                             offset_observed) {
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
  n_bins <- ncol(observed)
  log_probability <- matrix(0, nrow(observed), n_bins)
  for (row_index in seq_len(nrow(observed))) {
    counts <- observed[row_index, ]
    if (anyNA(counts)) {
      next
    }
    counts <- (counts + offset_observed * sum(counts)) /
      (1 + n_bins * offset_observed)
    expected_proportions <- (prob[row_index, ] + offset_expected) /
      (1 + n_bins * offset_expected)
    # With offsets of 0, an expected proportion can be exactly 0, for example
    # a young age in a length bin it cannot reach. A count of 0 there would
    # give 0 * log(0), which is NaN, so bins with a count of 0 are left out.
    # Counts and offsets are data, so `counts != 0` does not branch on AD
    # values.
    is_nonzero <- counts != 0
    row_value <- lgamma(sum(counts) + 1) - sum(lgamma(counts + 1)) +
      sum(counts[is_nonzero] * log(expected_proportions[is_nonzero]))
    log_probability[row_index, ] <- row_value / n_bins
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

beta_draw <- function(observed, expected, log_precision) {
  n_observations <- length(observed)
  expected <- rep_len(expected, n_observations)
  precision <- rep_len(exp(log_precision), n_observations)
  draws <- stats::rbeta(
    n_observations, expected * precision, (1 - expected) * precision
  )
  # rbeta() returns a vector, so rebuild a composition matrix.
  if (is.matrix(observed)) {
    draws <- matrix(draws, nrow(observed), ncol(observed))
  }
  replace(draws, is.na(observed), NA)
}

#' Multinomial draws, 1 row at a time
#'
#' The sample size is the observed row total, rounded. Observed counts are
#' proportions times a sample size, so they need not be whole numbers. The
#' draws use the expected proportions with `offset_expected`, as
#' multinomial_lpmf() scores them. `offset_observed` changes how an
#' observation is scored, not how it arises, so the draws do not use it.
#' @noRd
multinomial_draw <- function(observed, prob, offset_expected,
                             offset_observed) {
  n_bins <- ncol(observed)
  draws <- observed
  for (row_index in seq_len(nrow(observed))) {
    if (anyNA(observed[row_index, ])) {
      next
    }
    expected_proportions <- (prob[row_index, ] + offset_expected) /
      (1 + n_bins * offset_expected)
    draws[row_index, ] <- stats::rmultinom(
      1, round(sum(observed[row_index, ])), expected_proportions
    )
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
      "i" = "An AR1 process varies by year or by age, not both. For a
      parameter that varies by age and year, use {.code (1 | age:year)},
      {.code ar1(0 + age | year)} or {.code ar1(ar1(0 + age | year))}.",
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
      {.val sd} row and 1 {.val rho} row with no {.var timing}, as
      {.fn add_process} does.",
      "i" = "Count the rows with {.code dplyr::filter(parameters,
      label %in% c(\"sd\", \"rho\")) |> dplyr::count(module_name,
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
      "i" = "A random walk varies by year or by age, not both. For a
      parameter that varies by age and year, use {.code (1 | age:year)},
      {.code ar1(0 + age | year)} or {.code ar1(ar1(0 + age | year))}.",
      "i" = "Check the target rows with {.code dplyr::filter(parameters,
      re_structure == \"rw\")}."
    ))
  }
  # n values have n - 1 steps, so an sd for each value would need a rule for
  # which value each step belongs to.
  if (length(log_sd) != 1) {
    cli::cli_abort(c(
      "x" = "A random walk has {.val {length(log_sd)}} sd values.",
      "i" = "A random walk has 1 sd for every step. Give 1 {.val sd} row
      with no {.var timing}, as {.fn add_process} does.",
      "i" = "Count the rows with {.code dplyr::filter(parameters,
      label == \"sd\") |> dplyr::count(module_name, fleet,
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

#' AR1 process across ages and years (2D AR1)
#'
#' The values are a [year, age] matrix. With x = values - expected_mean,
#' x[y, a] = rho_age x[y, a - 1] + rho_year x[y - 1, a] -
#' rho_age rho_year x[y - 1, a - 1] + e, e ~ Normal(0, sd). sd is the
#' innovation sd, the sd of the part of each value that its neighbors do not
#' predict. 2 values k ages and j years apart have correlation
#' rho_age^k rho_year^j, so the covariance of the values by column is scale^2
#' times the Kronecker product of the AR1 correlation matrix by age and the
#' one by year, with scale = sd / sqrt((1 - rho_age^2) (1 - rho_year^2)) the
#' marginal sd of each value. RTMB::dseparable() scores it without the dense
#' covariance.
#'
#' @inheritParams ar1_process_lpdf
#' @param values The process values, a [year, age] matrix.
#' @param logit_rho_age The correlation of neighboring ages in a year, on the
#'   logit scale.
#' @param logit_rho_year The correlation of 1 age in neighboring years, on the
#'   logit scale.
#' @noRd
ar1_age_year_process_lpdf <- function(values, expected_mean, log_sd,
                                      logit_rho_age, logit_rho_year) {
  if (!is.matrix(values) || length(log_sd) != 1 ||
    length(logit_rho_age) != 1 || length(logit_rho_year) != 1) {
    cli::cli_abort(c(
      "x" = "An AR1 process across ages got values that are not a matrix by
      year and age, or more than 1 sd or rho of a kind.",
      "i" = "It scores a [year, age] matrix of values with 1 sd and 1 rho of
      each kind. Give 1 {.val sd} row and 1 row of each rho with no
      {.var timing}, as {.fn add_process} does."
    ))
  }
  check_process_lengths(length(values), expected_mean = expected_mean)
  deviation <- RTMB::matrix(
    values - rep_len(as.vector(expected_mean), length(values)),
    nrow(values), ncol(values)
  )
  rho_age <- inv_logit(-1, 1, logit_rho_age)
  rho_year <- inv_logit(-1, 1, logit_rho_year)
  scale <- exp(log_sd) / sqrt((1 - rho_age^2) * (1 - rho_year^2))
  # The 1st function scores each column (an age across years) and the 2nd
  # each row (a year across ages), each with unit marginal variance.
  separable <- RTMB::dseparable(
    function(by_year) RTMB::dautoreg(by_year, phi = rho_year, log = TRUE),
    function(by_age) RTMB::dautoreg(by_age, phi = rho_age, log = TRUE)
  )
  separable(deviation, scale = scale)
}

#' AR1 process across the ages of each year, with the years independent
#'
#' glmmTMB's ar1(0 + age | year): the 2D AR1 with rho_year = 0, which is
#' logit_rho_year = 0. Its sd is the innovation sd, not glmmTMB's sd of each
#' value.
#'
#' @inheritParams ar1_age_year_process_lpdf
#' @noRd
ar1_age_process_lpdf <- function(values, expected_mean, log_sd,
                                 logit_rho_age) {
  ar1_age_year_process_lpdf(
    values, expected_mean, log_sd, logit_rho_age,
    logit_rho_year = 0
  )
}

#' Multivariate normal process or prior across several targets
#'
#' A process on n targets, such as 2 selectivity parameters, has 1 value per
#' target in each year. Each year's deviations from the means are
#' multivariate normal, x_t - m_t ~ MVN(0, Sigma), independent across years,
#' with Sigma = diag(sd) R diag(sd). Each target has its own sd. R is the
#' correlation matrix RTMB::unstructured() makes from n (n - 1) / 2 free
#' values, so any free values give a valid correlation matrix. With 2
#' targets the correlation is x / sqrt(1 + x^2). With 3 or more, the free
#' values fill the lower triangle, by column, of a lower triangular L with
#' 1s on its diagonal, and R is the correlation matrix of L L'. So a free
#' value is not the correlation of 1 pair: the free values c(1, 1, 0) give
#' the second and third targets a correlation of 0.5.
#' With every free value 0, R is the identity, and this is an iid normal
#' process on each target.
#'
#' A multivariate normal prior gives `draws` and `given` instead
#' (multivariate_prior_draws()). Each row of `draws` is 1 draw of some or all
#' of the targets, scored given the values in the same row of `given`: its
#' log density less the log density of the values it is given, which is the
#' log density of the rest given those.
#'
#' @param values The values of the targets, joined target by target, each
#'   with its values in the same order (density_inputs()).
#' @param expected_mean Their means, the same length, or 1 value.
#' @param log_sd Log of the sd of each target, 1 per target.
#' @param cholesky_correlation The n (n - 1) / 2 free values of R: the lower
#'   triangle, by column, of the Cholesky factor of R with each row divided
#'   by its diagonal value.
#' @param draws,given NULL for a process. For a prior, matrices with 1 row
#'   per draw and 1 column per target: the position in `values` of each
#'   value of the draw and of each value it is given, 0 for none.
#' @noRd
multivariate_normal_process_lpdf <- function(values, expected_mean, log_sd,
                                             cholesky_correlation,
                                             draws = NULL, given = NULL) {
  n_targets <- length(log_sd)
  if (is.null(draws)) {
    check_multivariate_normal_lengths(
      length(values), n_targets, length(cholesky_correlation)
    )
  }
  check_process_lengths(length(values), expected_mean = expected_mean)
  deviation <- values - rep_len(as.vector(expected_mean), length(values))
  standard_deviation <- exp(log_sd)
  correlation <- RTMB::unstructured(n_targets)$corr(cholesky_correlation)
  # diag(sd) R diag(sd), element by element.
  covariance <- correlation * outer(standard_deviation, standard_deviation)
  if (is.null(draws)) {
    # RTMB::dmvnorm() takes 1 draw per row: 1 row per year, 1 column per
    # target.
    return(sum(RTMB::dmvnorm(
      RTMB::matrix(deviation, length(deviation) / n_targets, n_targets),
      0, covariance,
      log = TRUE
    )))
  }
  # The log density of the values at some positions, 1 per target in
  # `is_in`, from those targets' covariance.
  subset_log_density <- function(positions, is_in) {
    RTMB::dmvnorm(
      deviation[positions[is_in]], 0,
      covariance[is_in, is_in, drop = FALSE],
      log = TRUE
    )
  }
  log_density <- 0
  for (draw in seq_len(nrow(draws))) {
    log_density <- log_density +
      subset_log_density(draws[draw, ], draws[draw, ] > 0)
    if (any(given[draw, ] > 0)) {
      log_density <- log_density -
        subset_log_density(given[draw, ], given[draw, ] > 0)
    }
  }
  log_density
}

#' Stop unless a multivariate normal process has 1 sd per target, at least 2
#' targets with the same number of values, and n (n - 1) / 2 correlation
#' values
#'
#' The values are read as a matrix with 1 column per sd, so another number
#' of values would put a value in the wrong target's column.
#' @noRd
check_multivariate_normal_lengths <- function(n_values, n_targets,
                                              n_correlations) {
  if (n_targets >= 2 && n_values %% n_targets == 0 &&
    n_correlations == n_targets * (n_targets - 1) / 2) {
    return(invisible(n_targets))
  }
  cli::cli_abort(c(
    "x" = "A multivariate normal process has {.val {n_values}} value{?s},
    {.val {n_targets}} sd value{?s} and {.val {n_correlations}}
    correlation value{?s}.",
    "i" = "It needs at least 2 targets, 1 sd per target, the same number of
    values for each target, and n (n - 1) / 2 correlation values for n
    targets.",
    "i" = "Count the rows with {.code dplyr::filter(parameters,
    label %in% c(\"sd\", \"cholesky_correlation\")) |>
    dplyr::count(module_name, fleet, label, target_label)}."
  ))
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

#' Draws a [year, age] matrix as L Z U, with Z standard normals, L L' the
#' AR1 correlation by year and U'U the one by age, so its covariance by column
#' is the Kronecker product of the 2.
#' @noRd
ar1_age_year_process_draw <- function(values, expected_mean, log_sd,
                                      logit_rho_age, logit_rho_year) {
  rho_age <- inv_logit(-1, 1, logit_rho_age)
  rho_year <- inv_logit(-1, 1, logit_rho_year)
  scale <- exp(log_sd) / sqrt((1 - rho_age^2) * (1 - rho_year^2))
  ar1_correlation <- function(n, rho) {
    rho^abs(outer(seq_len(n), seq_len(n), "-"))
  }
  standard_normals <- matrix(stats::rnorm(length(values)), nrow(values))
  deviation <- t(chol(ar1_correlation(nrow(values), rho_year))) %*%
    standard_normals %*% chol(ar1_correlation(ncol(values), rho_age))
  values[] <- rep_len(as.vector(expected_mean), length(values)) +
    scale * as.vector(deviation)
  values
}

ar1_age_process_draw <- function(values, expected_mean, log_sd,
                                 logit_rho_age) {
  ar1_age_year_process_draw(
    values, expected_mean, log_sd, logit_rho_age,
    logit_rho_year = 0
  )
}

#' Only processes are redrawn (redraw_random_effects()), so `draws` and
#' `given`, which a prior gives, are NULL here.
#' @noRd
multivariate_normal_process_draw <- function(values, expected_mean, log_sd,
                                             cholesky_correlation,
                                             draws = NULL, given = NULL) {
  n_targets <- length(log_sd)
  standard_deviation <- exp(log_sd)
  correlation <- RTMB::unstructured(n_targets)$corr(cholesky_correlation)
  covariance <- correlation * outer(standard_deviation, standard_deviation)
  # Each row of standard normals times U, the Cholesky factor with
  # U'U = Sigma, has covariance Sigma.
  standard_normals <- matrix(stats::rnorm(length(values)), ncol = n_targets)
  deviation <- standard_normals %*% chol(covariance)
  values[] <- rep_len(as.vector(expected_mean), length(values)) +
    as.vector(deviation)
  values
}

# Checks -----------------------------------------------------------------------
#
# A density's `check` returns 1 problem per observation, as text, and NA
# where there is none (fims_density()). Each problem is what the data or
# prior has, such as "a value of 0 or less", so each caller can say where.

#' The problems of a parameter that must be above 0
#'
#' @param observed The observations, NA where not known.
#' @param value The parameter, 1 value or 1 per observation, as parsed.
#' @param problem The text of the problem, such as "an `sd` of 0 or less".
#' @noRd
positive_parameter_problems <- function(observed, value, problem) {
  value <- rep_len(as.numeric(unlist(value)), length(observed))
  dplyr::if_else(!is.na(value) & value <= 0, problem, NA_character_)
}

#' The problems of normal data or a normal prior: an sd of 0 or less
#' @noRd
normal_check <- function(observed, parameters) {
  positive_parameter_problems(
    observed, parameters[["sd"]], "an `sd` of 0 or less"
  )
}

#' The problems of lognormal data or a lognormal prior
#'
#' The lognormal takes the log of each value, so a value of 0 or less makes
#' the objective NaN.
#' @noRd
lognormal_check <- function(observed, parameters) {
  problems <- positive_parameter_problems(
    observed, parameters[["sdlog"]], "an `sdlog` of 0 or less"
  )
  is_not_positive <- !is.na(observed) & observed <= 0
  dplyr::coalesce(
    problems,
    dplyr::if_else(is_not_positive, "a value of 0 or less", NA_character_)
  )
}

#' The problems of multinomial data: an offset below 0 or not finite
#'
#' An offset the formula leaves out is NA here, and 1e-5 in the model
#' (multinomial_values()). An offset of NaN is written in the formula, so it
#' is checked like any other given value.
#' @noRd
multinomial_check <- function(observed, parameters) {
  problems <- rep(NA_character_, length(observed))
  for (name in c("offset_expected", "offset_observed")) {
    offset <- rep_len(as.numeric(unlist(parameters[[name]])), length(observed))
    is_given <- !is.na(offset) | is.nan(offset)
    is_invalid <- is_given & !(is.finite(offset) & offset >= 0)
    problems <- dplyr::coalesce(
      problems,
      dplyr::if_else(
        is_invalid, sprintf("an `%s` below 0 or not finite", name),
        NA_character_
      )
    )
  }
  problems
}

#' The problems of beta data or a beta prior
#'
#' The beta scores values inside 0 to 1 only. At 0 or 1 its log density is
#' infinite unless a shape is exactly 1, and the shapes move with the
#' expected value during a fit.
#' @noRd
beta_check <- function(observed, parameters) {
  problems <- positive_parameter_problems(
    observed, parameters[["precision"]], "a `precision` of 0 or less"
  )
  is_outside <- !is.na(observed) & (observed <= 0 | observed >= 1)
  dplyr::coalesce(
    problems,
    dplyr::if_else(
      is_outside, "a value of 0 or less, or 1 or more", NA_character_
    )
  )
}

#' The multinomial skips a row (a year, or a year and length bin) with any
#' missing bin (multinomial_lpmf()), so no bin of that row is data.
#' @noRd
multinomial_skips <- function(observed) {
  is_skipped_row <- rowSums(is.na(observed)) > 0
  matrix(is_skipped_row, nrow(observed), ncol(observed))
}

#' The multinomial offsets of a data set's formulas
#'
#' A formula without an offset gives 1e-5 (decisions.md), so by default an
#' expected proportion of 0 where fish are observed does not make the
#' likelihood -Inf. An offset of 0 turns it off. Rows with no formula hold a placeholder of 1
#' (parse_data_distribution()), so they are left out. unfitted_parameters()
#' gives 1 for each parameter and no `family`, so then every value is read.
#' initialize_likelihoods() names the data set in the errors and warnings.
#'
#' @param uncertainty The parsed uncertainty column of 1 data set
#'   (parse_data_distribution()).
#' @return A list of `offset_expected` and `offset_observed`, 1 number each.
#' @noRd
multinomial_values <- function(uncertainty) {
  has_formula <- if (is.null(uncertainty[["family"]])) {
    TRUE
  } else {
    !is.na(uncertainty[["family"]])
  }
  default_offset <- 1e-5
  offsets <- list()
  for (name in c("offset_expected", "offset_observed")) {
    offset <- as.numeric(unlist(uncertainty[[name]], use.names = FALSE))
    offset <- unique(dplyr::coalesce(offset[has_formula], default_offset))
    # multinomial_lpmf() adds 1 offset to every row, so 2 values in 1 data
    # set cannot both be used. call = NULL here and in the warning below
    # leaves out the caller, values(), a name that means nothing to a user.
    if (length(offset) > 1) {
      cli::cli_abort(c(
        "x" = "The {.code dmultinom} formulas give {.val {length(offset)}}
        values of {.var {name}}: {.val {offset}}.",
        "i" = "A fleet's age compositions, length compositions and
        conditional age-at-length data each take 1 {.var {name}}, the same in
        every year, years of -999 included. A formula without it gives
        {.val {default_offset}}.",
        "i" = "Check the formulas with {.code dplyr::distinct(get_data(data),
        fleet, type, uncertainty)}."
      ), call = NULL)
    }
    offsets[[name]] <- offset
  }
  # An expected offset alone (offset_observed = 0) is common in assessment
  # models, so only an observed offset above 0 that differs from the
  # expected one warns. scale = the larger offset makes the comparison
  # relative, so offsets near 0 that differ still warn. The first line has
  # no name: initialize_likelihoods() makes this warning the cause of its
  # own, and rlang then adds the "!".
  if (offsets[["offset_observed"]] > 0 &&
    !isTRUE(all.equal(
      offsets[["offset_expected"]], offsets[["offset_observed"]],
      scale = max(unlist(offsets))
    ))) {
    cli::cli_warn(c(
      "The {.code dmultinom} formulas give {.var offset_expected} =
      {.val {offsets[['offset_expected']]}} and {.var offset_observed} =
      {.val {offsets[['offset_observed']]}}.",
      "i" = "An observed offset that differs from the expected offset moves
      the best fit away from the observed proportions.",
      "i" = "Use the same value for both, or {.code offset_observed = 0} for
      an expected offset alone. A formula without {.var offset_observed}
      gives {.val {default_offset}}."
    ), call = NULL)
  }
  offsets
}

# Densities --------------------------------------------------------------------
#
# Keyed by name. A data set names its density in its uncertainty formula, e.g.,
# "~ dlnorm(meanlog = log_catch_expected, sdlog = 0.01)", and a prior in its
# `distribution` column (prior_family()). An iid process is normal, and an
# AR1 process or random walk is named by its `re_structure`. Each entry is
# made by fims_density(), which describes its fields.
# This order sets the column order of parse_data_distribution() and the rows
# of FIMS::fims_distributions (data-raw/fims_distributions.R).
density_functions <- list(
  dnorm = fims_density(
    lpdf = normal_lpdf,
    draw = normal_draw,
    distribution = "normal",
    formula = list(
      expected = "mean",
      parameters = "sd",
      values = function(uncertainty) {
        list(log_sd = log(unlist(uncertainty[["sd"]])))
      },
      write = function(parameters) list(sd = exp(parameters[["log_sd"]]))
    ),
    check = normal_check,
    osa = function(observed) observed
  ),
  dlnorm = fims_density(
    lpdf = lognormal_lpdf,
    draw = lognormal_draw,
    distribution = "log_normal",
    formula = list(
      expected = "meanlog",
      parameters = "sdlog",
      values = function(uncertainty) {
        list(log_sd = log(unlist(uncertainty[["sdlog"]])))
      },
      write = function(parameters) list(sdlog = exp(parameters[["log_sd"]]))
    ),
    check = lognormal_check,
    osa = function(observed) log(observed)
  ),
  # Compositions given as proportions become counts with the uncertainty
  # column's `size` (composition_counts() and
  # read_conditional_age_at_length()), so a density for compositions names
  # its number of trials `size`, and its draw returns counts. The offsets are
  # not fitted, so like `size` they are not written: fitted_uncertainty()
  # keeps them as given, and a Data row cannot replace them
  # (data_density_specs()).
  dmultinom = fims_density(
    lpdf = multinomial_lpmf,
    draw = multinomial_draw,
    distribution = "multinomial",
    formula = list(
      expected = "prob",
      parameters = c("size", "offset_expected", "offset_observed"),
      values = multinomial_values,
      write = function(parameters) list()
    ),
    check = multinomial_check,
    skips = multinomial_skips
  ),
  # A value inside 0 to 1, such as a share of the catch, by its mean and
  # precision (beta_lpdf()). The precision is written as its log, as the sd
  # is, so it is estimated with no bound. It has no OSA residuals, which
  # need a normal scale.
  dbeta = fims_density(
    lpdf = beta_lpdf,
    draw = beta_draw,
    distribution = "beta",
    formula = list(
      expected = "mean",
      parameters = "precision",
      values = function(uncertainty) {
        list(log_precision = log(unlist(uncertainty[["precision"]])))
      },
      write = function(parameters) {
        list(precision = exp(parameters[["log_precision"]]))
      }
    ),
    check = beta_check
  ),
  # The innovations of an AR1 process and the steps of a random walk are
  # normal, so their sd rows are labeled "normal" in get_estimates().
  ar1 = fims_density(
    lpdf = ar1_process_lpdf,
    draw = ar1_process_draw,
    distribution = "normal",
    steps = TRUE
  ),
  rw = fims_density(
    lpdf = random_walk_process_lpdf,
    draw = random_walk_process_draw,
    distribution = "normal",
    steps = TRUE
  ),
  # An AR1 process across the ages of each year, ar1(0 + age | year), and
  # the 2D AR1 that links the years too, ar1(ar1(0 + age | year)). Each
  # scores the target's [year, age] matrix as a whole.
  ar1_age = fims_density(
    lpdf = ar1_age_process_lpdf,
    draw = ar1_age_process_draw,
    distribution = "normal"
  ),
  ar1_age_year = fims_density(
    lpdf = ar1_age_year_process_lpdf,
    draw = ar1_age_year_process_draw,
    distribution = "normal"
  ),
  # Several targets whose values in each year are correlated, or the targets
  # of a multivariate normal prior. It is not an re_structure: the
  # correlation rows of a process or prior choose it.
  dmvnorm = fims_density(
    lpdf = multivariate_normal_process_lpdf,
    draw = multivariate_normal_process_draw,
    distribution = "multivariate_normal"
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
