# Growth modules
#
# A growth module returns a list with weight at age: a vector by age when
# growth is the same every year, or a matrix with 1 row per year (n_years + 1
# rows, including the start of the year after the last model year) when it is
# data that change by year, or when growth parameters vary by year. Weight is
# in the units of the weight-at-age data (mt per fish in data_big). A module
# that models length (`models_length` in growth_modules) returns the mean and
# SD of length at age, from which each fleet's age-to-length key is read at
# the fleet's own length bins, and alpha and beta of weight at length,
# W = alpha L^beta (`length_weight_a` and `length_weight_b`), each 1 value or
# 1 per year. It does not return weight at age. evaluate_growth() adds it as
# the mean weight of the fish of each age (add_weight_at_age()), so every
# module that models length has the weight of its own lengths.
#
# A growth module of a length-structured model returns, by population length
# bin, weight at length (`weight_at_length`), the growth matrix
# (`growth_matrix`, G[from, to], the share of the fish in bin `from` that are
# in bin `to` 1 year later, whose rows sum to 1), and the share of recruits
# that enter each bin (`recruit_size`, which sums to 1). The growth matrix
# is 1 matrix, or a list of n_years + 1 matrices, 1 per year. Fish do not
# shrink, so G is 0 below its diagonal, which per_recruit() relies on. Fish
# grow at the year boundary (event_growth()), so these modules read no time
# of year.
#
# Fish of age a at the start of the year are a + f years old at fraction f of
# the year. A module whose inputs include `age` gives its outputs at those
# exact ages, so each event reads growth at its own time (evaluate_growth()).
# EWAA weight at age is data by age, the same at any time of the year.
#
# Growth modules need inputs that are not parameters (weight data, ages,
# reference ages), so each type also has an inputs function. Both are listed in
# growth_modules at the bottom of this file.
#
# The von Bertalanffy-Schnute form and its interpolation and delta-method SDs
# of length at age re-implement the C++ FIMS growth code of Adrianne Wilson,
# with Elizabeth Perl on the SDs. See
# https://github.com/NOAA-FIMS/FIMS/pull/1697 and
# https://github.com/NOAA-FIMS/FIMS/pull/1898.

#' Empirical weight at age (EWAA)
#'
#' Weight at age is data, so this module only returns it.
#'
#' @param weight_at_age Matrix of weight at age, years by ages.
#' @noRd
ewaa_growth <- function(weight_at_age) {
  list(weight_at_age = weight_at_age)
}

#' von Bertalanffy growth, Schnute parameterization, with length variability
#'
#' Mean length at age follows von Bertalanffy growth through 2 reference
#' lengths, L1 at age a1 and L2 at age a2 (Schnute 1981):
#'   L(a) = L1 + (L2 - L1) (1 - exp(-k (a - a1))) / (1 - exp(-k (a2 - a1)))
#' and rises linearly from 0 to L1 below a1. Length at age is normal. Its SD
#' comes from 1 of 2 options:
#' - interpolation: the SD changes linearly with mean length from sd1 at a1
#'   to sd2 at a2. It is sd1 below a1 and sd2 above a2.
#' - delta method: SD = L(a) * sd(log L(a)), where the variance of log L(a)
#'   comes from a covariance matrix of log L1, log L2 and log k
#'   (delta_method_length_sd()).
#' Weight at length is W = alpha L^beta. evaluate_growth() gives weight at
#' age, W averaged over the normal length at age (add_weight_at_age()).
#'
#' These parameters are estimated on a log, logit or log-difference scale,
#' which keeps each in its valid range and L2 above L1, while the parameter
#' tibble shows natural-scale values. initialize_fims() transforms them
#' (growth_modules), so the arguments here are named log_*, logit_* or
#' log_difference_*.
#'
#' @param age Ages in years.
#' @param log_mean_length_old,log_difference_mean_length_old L2, either on the
#'   log scale (when L2 is constant), or (when L2 is estimated) as the log of
#'   the difference L2 - L1, so L2 stays above L1: L2 = L1 + exp(x). 1 of the
#'   2 is given.
#' @param log_mean_length_young,logit_mean_length_young L1, either on the log
#'   scale, or (when L1 is estimated and L2 is constant) on a logit scale
#'   bounded by 0 and L2, so L1 stays below L2: L1 = L2 / (1 + exp(-x)). 1 of
#'   the 2 is given.
#' @param log_growth_coefficient Log of k.
#' @param log_length_weight_a,log_length_weight_b Log of alpha and beta.
#' @param log_length_at_age_sd_young,log_length_at_age_sd_old Interpolation
#'   option: log of sd1 and sd2.
#' @param log_sd_mean_length_young,log_sd_mean_length_old,log_sd_growth_coefficient
#'   Delta-method option: log of the SDs of log L1, log L2 and log k.
#' @param mean_length_young_mean_length_old_logit_corr,mean_length_young_growth_coefficient_logit_corr,mean_length_old_growth_coefficient_logit_corr
#'   Delta-method option: their correlations, on a logit scale bounded by -1
#'   and 1.
#' @param reference_ages Data: c(a1, a2). Fixed because the formula switches
#'   form at a1, and the switch cannot depend on an estimated value.
#' @return A list with the mean and SD of length at age, and alpha and beta
#'   of weight at length.
#' @noRd
von_bertalanffy_schnute_growth <- function(age,
                                           log_growth_coefficient,
                                           log_length_weight_a,
                                           log_length_weight_b,
                                           reference_ages,
                                           log_mean_length_old = NULL,
                                           log_difference_mean_length_old = NULL,
                                           log_mean_length_young = NULL,
                                           logit_mean_length_young = NULL,
                                           log_length_at_age_sd_young = NULL,
                                           log_length_at_age_sd_old = NULL,
                                           log_sd_mean_length_young = NULL,
                                           log_sd_mean_length_old = NULL,
                                           log_sd_growth_coefficient = NULL,
                                           mean_length_young_mean_length_old_logit_corr = NULL,
                                           mean_length_young_growth_coefficient_logit_corr = NULL,
                                           mean_length_old_growth_coefficient_logit_corr = NULL) {
  reference_lengths <- von_bertalanffy_reference_lengths(
    log_mean_length_old, log_difference_mean_length_old,
    log_mean_length_young, logit_mean_length_young
  )
  mean_length_young <- reference_lengths[["young"]]
  mean_length_old <- reference_lengths[["old"]]
  growth_coefficient <- exp(log_growth_coefficient)

  mean_length <- von_bertalanffy_length_at_age(
    age, mean_length_young, mean_length_old, growth_coefficient,
    reference_ages[1], reference_ages[2]
  )

  sd_length <- if (is.null(log_sd_mean_length_young)) {
    # Between the reference ages, (L(a) - L1) / (L2 - L1) is the growth
    # fraction, so this is linear in mean length. Holding the age inside the
    # reference ages holds the SD at sd1 below a1 and at sd2 above a2, rather
    # than extrapolating it. Ages and reference ages are data.
    sd_young <- exp(log_length_at_age_sd_young)
    sd_old <- exp(log_length_at_age_sd_old)
    interpolation_age <- pmin(pmax(age, reference_ages[1]), reference_ages[2])
    ad_max(
      sd_young + (sd_old - sd_young) *
        growth_fraction(interpolation_age, growth_coefficient, reference_ages),
      1e-8
    )
  } else {
    correlation <- function(logit_corr) inv_logit(-1, 1, logit_corr)
    delta_method_length_sd(
      age, mean_length, mean_length_young, mean_length_old,
      growth_coefficient, reference_ages,
      sd_log_parameters = exp(c(
        log_sd_mean_length_young, log_sd_mean_length_old,
        log_sd_growth_coefficient
      )),
      correlation = correlation(c(
        mean_length_young_mean_length_old_logit_corr,
        mean_length_young_growth_coefficient_logit_corr,
        mean_length_old_growth_coefficient_logit_corr
      ))
    )
  }

  list(
    mean_length_at_age = mean_length,
    sd_length_at_age = sd_length,
    length_weight_a = exp(log_length_weight_a),
    length_weight_b = exp(log_length_weight_b)
  )
}

#' L1 and L2 from the scales they are estimated on
#'
#' See von_bertalanffy_schnute_growth() for the scales. Which arguments are
#' given is set by the tibble (data), not by an estimated value, so these
#' `if`s are safe on the tape.
#'
#' @inheritParams von_bertalanffy_schnute_growth
#' @return A list with L1 (`young`) and L2 (`old`).
#' @noRd
von_bertalanffy_reference_lengths <- function(log_mean_length_old,
                                              log_difference_mean_length_old,
                                              log_mean_length_young,
                                              logit_mean_length_young) {
  if (is.null(log_difference_mean_length_old)) {
    mean_length_old <- exp(log_mean_length_old)
    mean_length_young <- if (is.null(logit_mean_length_young)) {
      exp(log_mean_length_young)
    } else {
      inv_logit(0, mean_length_old, logit_mean_length_young)
    }
  } else {
    mean_length_young <- exp(log_mean_length_young)
    mean_length_old <- mean_length_young + exp(log_difference_mean_length_old)
  }
  list(young = mean_length_young, old = mean_length_old)
}

#' von Bertalanffy growth with parameters that vary by year, carried along
#' cohorts
#'
#' Each cohort carries its mean length at exact age a at the start of the
#' year, when the fish of each age move up 1 age. In the first year every age
#' is on that year's curve. After it, a cohort keeps its length and adds 1
#' year of growth (as in Stock Synthesis). Year y's parameters grow each
#' cohort from year y to y + 1:
#'   L(a, y) = L(a - 1, y - 1) + (L(a - 1, y - 1) - Linf) (exp(-k) - 1)
#' with L1, L2 and k of year y - 1, and Linf = L1 + (L2 - L1) /
#' (1 - exp(-k (a2 - a1))) the length that year's curve approaches. A curve
#' drawn anew each year would instead move the length of every age, so old
#' fish would shrink in a year with a low L2. Here a cohort shrinks only if
#' it is longer than that year's Linf. The increment is written as
#'   (L(a - 1, y - 1) - L1) expm1(-k) + (L2 - L1) expm1(-k) / expm1(-k (a2 -
#'   a1))
#' which equals the form above but stays finite as k approaches 0, where Linf
#' does not (growth_fraction()). With the same parameters in every year, the
#' cohort lengths are the curve.
#'
#' The first age, and an age whose cohort was below the young reference age
#' a1 a year earlier, take year y's curve in year y. These are the ages up
#' to a1 and, when a1 is not a model age, the youngest age above a1. Below
#' a1 the curve is the line from 0 to L1, which the increment does not
#' follow. So when a1 is a model age, as by default, k and L2 of year 20
#' first show in mean lengths in year 21. When a1 is between 2 ages, such as
#' 1.5, or below the first age, such as 0 with ages from 1, they show in year
#' 20 at the youngest age above a1: age 2 for a1 = 1.5, and age 1 for a1 = 0.
#' The SD of length at age reads the year's own values (below). The oldest
#' age is a plus group. It takes the length of the fish that enter it, the
#' age before it grown 1 year, and does not average in the fish already in
#' it, so its length can drop from 1 year to the next when no fish shrink.
#'
#' The SD of length at age follows the mean length of the cohort. With
#' interpolation, it is linear in mean length from sd1 at the year's L1
#' toward sd2 at its L2 from a1 up to a2, sd1 below a1, and sd2 from a2 on,
#' as in von_bertalanffy_schnute_growth(). The fraction of the way from L1 to
#' L2 is not held between 0 and 1, as it is by age on the curve. So a cohort
#' far from its year's curve, such as after a large drop in L2, has an SD
#' outside sd1 to sd2, down to the floor of 1e-8. A smooth limit would move
#' every SD a little, and constant parameters by year would no longer give
#' the curve. With the delta method, the SD is the mean length times the SD
#' of log length at age from the year's parameters.
#'
#' The year after the last model year uses the last year's parameters, as
#' the other rates do.
#'
#' The outputs are at fraction f of each year, the time of the event that
#' reads them. The fish of age a are then a + f years old. A cohort at or
#' above a1 grows for f of a year from its length at the start of the year,
#' with the year's parameters:
#'   L(a + f, y) = L(a, y) + (L(a, y) - Linf) (exp(-k f) - 1),
#' written with expm1() as the yearly increment is. With f = 1 this is the
#' cohort's length at the start of the next year. An age below a1 is on the
#' year's curve at a + f. The SD and weight at age are those of the length at
#' a + f.
#'
#' The first-year, plus-group, SD and timing rules are the simplest ones
#' that keep the curve of von_bertalanffy_schnute_growth(). They are a
#' starting point for later growth work, such as a plus-group length weighted
#' by numbers, an SD fraction held between 0 and 1, and growth by sex or
#' area.
#'
#' @param inputs The growth inputs (von_bertalanffy_schnute_growth_inputs()).
#' @param parameters The growth parameters by name, on the scales
#'   von_bertalanffy_schnute_growth() takes. A parameter that varies by year
#'   is a matrix with 1 row per model year.
#' @param n_years Number of model years.
#' @param fractions The fraction of the year the outputs are read at, in each
#'   model year and the year after the last (n_years + 1 values), or 1 value
#'   for every year. 0 is the start of the year.
#' @return The outputs of von_bertalanffy_schnute_growth(), with 1 row per
#'   year (n_years + 1 rows) for the mean and SD of length at age. alpha and
#'   beta of weight at length are 1 value, or 1 per year when they vary by
#'   year.
#' @noRd
von_bertalanffy_schnute_growth_by_year <- function(inputs, parameters,
                                                   n_years, fractions = 0) {
  # RTMB: lets `x[i, ] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  age <- inputs[["age"]]
  reference_ages <- inputs[["reference_ages"]]
  n_ages <- length(age)
  n_rows <- n_years + 1
  fractions <- rep_len(fractions, n_rows)
  # Ages, reference ages, and fractions are data, so these are not AD values.
  grows_along_cohort <- c(FALSE, age[-n_ages] >= reference_ages[1])
  is_on_line <- age < reference_ages[1]
  # The previous age of each age, for the cohort a year earlier. The first
  # age reads itself, which is not used.
  previous_age <- c(1, seq_len(n_ages - 1))

  # Mean length at the start of each year, which the cohorts carry, and at
  # the year's fraction, which the outputs give.
  start_length <- matrix(0, n_rows, n_ages)
  mean_length <- matrix(0, n_rows, n_ages)
  sd_length <- matrix(0, n_rows, n_ages)
  previous_year <- NULL
  for (year in seq_len(n_rows)) {
    values <- lapply(
      parameters, value_in_years,
      years = year, n_years = n_years
    )
    reference_lengths <- von_bertalanffy_reference_lengths(
      values[["log_mean_length_old"]],
      values[["log_difference_mean_length_old"]],
      values[["log_mean_length_young"]], values[["logit_mean_length_young"]]
    )
    mean_length_young <- reference_lengths[["young"]]
    mean_length_old <- reference_lengths[["old"]]
    growth_coefficient <- exp(values[["log_growth_coefficient"]])
    curve <- von_bertalanffy_length_at_age(
      age, mean_length_young, mean_length_old, growth_coefficient,
      reference_ages[1], reference_ages[2]
    )
    if (year == 1) {
      start_length[year, ] <- curve
    } else {
      cohort_length <- start_length[year - 1, previous_age]
      grown <- cohort_length +
        (cohort_length - previous_year[["young"]]) *
          expm1(-previous_year[["growth_coefficient"]]) +
        (previous_year[["old"]] - previous_year[["young"]]) *
          growth_fraction(
            reference_ages[1] + 1, previous_year[["growth_coefficient"]],
            reference_ages
          )
      # Combine without branching on AD values: grows_along_cohort is data.
      start_length[year, ] <- curve * (!grows_along_cohort) +
        grown * grows_along_cohort
    }
    previous_year <- list(
      young = mean_length_young, old = mean_length_old,
      growth_coefficient = growth_coefficient
    )

    # The length at the year's fraction, with the year's parameters. At the
    # start of the year it is the start length, with no more on the tape.
    fraction_of_year <- fractions[year]
    exact_age <- age + fraction_of_year
    mean_length[year, ] <- if (fraction_of_year == 0) {
      start_length[year, ]
    } else {
      grown_within <- start_length[year, ] +
        (start_length[year, ] - mean_length_young) *
          expm1(-growth_coefficient * fraction_of_year) +
        (mean_length_old - mean_length_young) *
          growth_fraction(
            reference_ages[1] + fraction_of_year, growth_coefficient,
            reference_ages
          )
      curve_within <- von_bertalanffy_length_at_age(
        exact_age, mean_length_young, mean_length_old, growth_coefficient,
        reference_ages[1], reference_ages[2]
      )
      # Combine without branching on AD values: is_on_line is data.
      curve_within * is_on_line + grown_within * (!is_on_line)
    }
    is_between_reference_ages <- exact_age >= reference_ages[1] &
      exact_age < reference_ages[2]
    is_old <- exact_age >= reference_ages[2]

    sd_length[year, ] <- if (is.null(values[["log_sd_mean_length_young"]])) {
      sd_young <- exp(values[["log_length_at_age_sd_young"]])
      sd_old <- exp(values[["log_length_at_age_sd_old"]])
      # The fraction of the way from L1 to L2, 0 below a1 and 1 from a2 on.
      # On the curve it equals the growth fraction by age that
      # von_bertalanffy_schnute_growth() uses, which is 1 at a2. Off the
      # curve, the age decides where the SD is held, as in Stock Synthesis,
      # so the SD at a2 is sd2 whatever the cohort's length.
      fraction <- (mean_length[year, ] - mean_length_young) /
        (mean_length_old - mean_length_young)
      fraction <- fraction * is_between_reference_ages + is_old
      ad_max(sd_young + (sd_old - sd_young) * fraction, 1e-8)
    } else {
      delta_method_length_sd(
        exact_age, mean_length[year, ], mean_length_young, mean_length_old,
        growth_coefficient, reference_ages,
        sd_log_parameters = exp(c(
          values[["log_sd_mean_length_young"]],
          values[["log_sd_mean_length_old"]],
          values[["log_sd_growth_coefficient"]]
        )),
        correlation = inv_logit(-1, 1, c(
          values[["mean_length_young_mean_length_old_logit_corr"]],
          values[["mean_length_young_growth_coefficient_logit_corr"]],
          values[["mean_length_old_growth_coefficient_logit_corr"]]
        ))
      )
    }
  }

  list(
    mean_length_at_age = mean_length,
    sd_length_at_age = sd_length,
    length_weight_a = exp(value_in_years(
      parameters[["log_length_weight_a"]], seq_len(n_rows), n_years
    )),
    length_weight_b = exp(value_in_years(
      parameters[["log_length_weight_b"]], seq_len(n_rows), n_years
    ))
  )
}

#' A growth value in some years
#'
#' A value by year is a matrix with 1 row per model year. The year after the
#' last model year reads the last year's row, as the other rates do.
#'
#' @param value A value, or a matrix with 1 row per model year.
#' @param years The years to read, from 1 to n_years + 1.
#' @param n_years The number of model years.
#' @return The value's row in each year, or the value when it does not vary
#'   by year.
#' @noRd
value_in_years <- function(value, years, n_years) {
  if (is.matrix(value)) value[pmin(years, n_years), ] else value
}

#' Mean length at age, von Bertalanffy with Schnute reference lengths
#'
#' Ages below the young reference age grow linearly from 0 to L1. `age` and
#' the reference ages are data, so the switch does not depend on an estimated
#' value.
#'
#' @inheritParams delta_method_length_sd
#' @param reference_age_young,reference_age_old The reference ages a1 and a2,
#'   where mean length is L1 and L2.
#' @return Mean length at each age, in the units of L1 and L2.
#' @noRd
von_bertalanffy_length_at_age <- function(age, mean_length_young,
                                          mean_length_old, growth_coefficient,
                                          reference_age_young,
                                          reference_age_old) {
  von_bertalanffy <- mean_length_young + (mean_length_old - mean_length_young) *
    growth_fraction(
      age, growth_coefficient, c(reference_age_young, reference_age_old)
    )
  is_younger <- reference_age_young > 0 & age < reference_age_young
  linear <- mean_length_young * pmax(age, 0) / reference_age_young
  if (any(is_younger)) {
    # Combine without branching on AD values: is_younger is data.
    von_bertalanffy * (!is_younger) + linear * is_younger
  } else {
    von_bertalanffy
  }
}

#' Fraction of the growth from L1 to L2 reached at each age
#'
#' (1 - exp(-k (a - a1))) / (1 - exp(-k (a2 - a1))), which is 0 at a1 and 1
#' at a2. It is written as expm1(-k (a - a1)) / expm1(-k (a2 - a1)). When
#' k (a2 - a1) is small, 1 - exp() subtracts 2 numbers near 1 and loses
#' digits, but expm1() does not. So the fraction approaches the linear
#' fraction (a - a1) / (a2 - a1) as k approaches 0, without a guard or a
#' branch on k. k must be above 0, which exp(log k) ensures.
#'
#' @param age Ages in years.
#' @param growth_coefficient k.
#' @param reference_ages c(a1, a2).
#' @return The fraction at each age.
#' @noRd
growth_fraction <- function(age, growth_coefficient, reference_ages) {
  expm1(-growth_coefficient * (age - reference_ages[1])) /
    expm1(-growth_coefficient * (reference_ages[2] - reference_ages[1]))
}

#' SD of length at age by the delta method
#'
#' Var(log L(a)) = g' S g, where g is the gradient of log L(a) with respect to
#' (log L1, log L2, log k) and S their covariance matrix, built from their SDs
#' and correlations (L1 with L2, L1 with k, L2 with k). These are the log
#' lengths themselves, also when L2 is estimated as log(L2 - L1). Then
#' SD = L(a) sqrt(Var(log L(a))). Below the young reference age, log L(a)
#' depends on L1 only. The smooth guards (ad_max()) keep the derivatives
#' defined where a length or the variance is near 0.
#'
#' @param age Ages in years.
#' @param mean_length Mean length at each age.
#' @param mean_length_young,mean_length_old,growth_coefficient L1, L2 and k.
#' @param reference_ages c(a1, a2).
#' @param sd_log_parameters SDs of log L1, log L2 and log k.
#' @param correlation Correlations of (L1, L2), (L1, k) and (L2, k).
#' @noRd
delta_method_length_sd <- function(age, mean_length, mean_length_young,
                                   mean_length_old, growth_coefficient,
                                   reference_ages, sd_log_parameters,
                                   correlation) {
  reference_age_young <- reference_ages[1]
  is_younger <- reference_age_young > 0 & age < reference_age_young

  # Ages at or above the young reference age. The ratio is growth_fraction(),
  # written out so its derivative with respect to k uses the same expm1()
  # terms. That derivative loses relative precision as k approaches 0, but it
  # is used only times k (the gradient with respect to log k), which keeps
  # the error near machine precision.
  age_from_young <- age - reference_age_young
  reference_span <- reference_ages[2] - reference_age_young
  numerator <- expm1(-growth_coefficient * age_from_young)
  denominator <- expm1(-growth_coefficient * reference_span)
  ratio <- numerator / denominator
  length_difference <- mean_length_old - mean_length_young
  length_safe <- ad_max(
    mean_length_young + length_difference * ratio, 1e-8
  )
  d_ratio_d_k <- (reference_span * exp(-growth_coefficient * reference_span) *
    numerator - age_from_young * exp(-growth_coefficient * age_from_young) *
      denominator) / (denominator * denominator)
  gradient_young <- (1 - ratio) / length_safe
  gradient_old <- ratio / length_safe
  gradient_k <- length_difference * d_ratio_d_k / length_safe

  # Younger ages: L(a) = L1 a / a1.
  younger_ratio <- pmax(age, 0) / reference_age_young
  younger_safe <- ad_max(mean_length_young * younger_ratio, 1e-8)
  if (any(is_younger)) {
    # Combine without branching on AD values: is_younger is data.
    gradient_young <- gradient_young * (!is_younger) +
      (younger_ratio / younger_safe) * is_younger
    gradient_old <- gradient_old * (!is_younger)
    gradient_k <- gradient_k * (!is_younger)
  }

  # Gradient with respect to the log-scale parameters.
  gradient_young <- gradient_young * mean_length_young
  gradient_old <- gradient_old * mean_length_old
  gradient_k <- gradient_k * growth_coefficient
  sd_young <- sd_log_parameters[1]
  sd_old <- sd_log_parameters[2]
  sd_k <- sd_log_parameters[3]
  variance_log_length <- gradient_young^2 * sd_young^2 +
    2 * gradient_young * gradient_old * correlation[1] * sd_young * sd_old +
    2 * gradient_young * gradient_k * correlation[2] * sd_young * sd_k +
    gradient_old^2 * sd_old^2 +
    2 * gradient_old * gradient_k * correlation[3] * sd_old * sd_k +
    gradient_k^2 * sd_k^2
  ad_max(mean_length * sqrt(ad_max(variance_log_length, 0)), 1e-8)
}

# Increment growth -------------------------------------------------------------
#
# An increment form gives m(L), the mean length 1 year after a length L, and
# the spread of that length around m(L). It runs in both model types
# (R/core_growth_increments.R): a length-structured model reads its growth
# matrix, and an age-structured model its mean and SD of length at age.

#' The mean length 1 year after a length, a linear increment
#'
#' m(L) = L + intercept + slope L. A slope below 0 gives smaller increments
#' to larger fish, and the mean increment is 0 at L = -intercept / slope.
#' With intercept Linf (1 - exp(-k)) and slope -(1 - exp(-k)) it is 1 year
#' of von Bertalanffy growth.
#'
#' @param fish_length Lengths.
#' @param values A list with `increment_intercept` and `increment_slope`.
#' @return m(L) at each length.
#' @noRd
linear_increment <- function(fish_length, values) {
  fish_length + values[["increment_intercept"]] +
    values[["increment_slope"]] * fish_length
}

# The spreads of the length 1 year later around its mean m(L). Each has a
# `label`, the name of its value in the growth labels (growth_scale and
# recruit_scale, or growth_sd and recruit_sd), its CDF at lengths x, and its
# variance, with `spread_value` the scale or the SD.
# - gamma: the length 1 year later is gamma with mean m(L) and the scale,
#   so shape m(L) / scale and variance m(L) scale. The SD grows with m(L).
# - normal: the length 1 year later is normal with mean m(L) and the SD.
growth_spreads <- list(
  gamma = list(
    label = "scale",
    cdf = function(x, mean_length, spread_value) {
      RTMB::pgamma(x, shape = mean_length / spread_value, scale = spread_value)
    },
    variance = function(mean_length, spread_value) mean_length * spread_value
  ),
  normal = list(
    label = "sd",
    cdf = function(x, mean_length, spread_value) {
      RTMB::pnorm(x, mean_length, spread_value)
    },
    variance = function(mean_length, spread_value) spread_value^2
  )
)

#' Linear increment growth with a gamma spread
#'
#' The mean length 1 year after a length L is m(L) = L + intercept + slope L
#' (linear_increment()), and the length is gamma with mean m(L) and the
#' growth scale. As in GMACS, the length after the molt is gamma, not the
#' increment. Recruits have a gamma
#' length with their mean and scale. See increment_growth() for the outputs.
#'
#' @param increment_inputs The inputs (increment_growth_inputs()).
#' @param increment_intercept,increment_slope The linear increment.
#' @param log_growth_scale Log of the scale of the gamma spread.
#' @param log_recruit_mean_length,log_recruit_scale Log of the mean length of
#'   recruits and of the scale of their gamma spread.
#' @param log_length_weight_a,log_length_weight_b Log of alpha and beta of
#'   weight at length, W = alpha L^beta.
#' @noRd
linear_gamma_increment_growth <- function(increment_inputs,
                                          increment_intercept,
                                          increment_slope, log_growth_scale,
                                          log_recruit_mean_length,
                                          log_recruit_scale,
                                          log_length_weight_a,
                                          log_length_weight_b) {
  increment_growth(increment_inputs, list(
    increment_intercept = increment_intercept,
    increment_slope = increment_slope, log_growth_scale = log_growth_scale,
    log_recruit_mean_length = log_recruit_mean_length,
    log_recruit_scale = log_recruit_scale,
    log_length_weight_a = log_length_weight_a,
    log_length_weight_b = log_length_weight_b
  ))
}

#' Linear increment growth with a normal spread
#'
#' As linear_gamma_increment_growth(), with a normal length 1 year later,
#' with mean m(L) and the growth SD, the same at every length, as in GMACS.
#' Recruits have a normal length with their mean and SD.
#'
#' @inheritParams linear_gamma_increment_growth
#' @param log_growth_sd Log of the SD of the normal spread.
#' @param log_recruit_sd Log of the SD of the length of recruits.
#' @noRd
linear_normal_increment_growth <- function(increment_inputs,
                                           increment_intercept,
                                           increment_slope, log_growth_sd,
                                           log_recruit_mean_length,
                                           log_recruit_sd,
                                           log_length_weight_a,
                                           log_length_weight_b) {
  increment_growth(increment_inputs, list(
    increment_intercept = increment_intercept,
    increment_slope = increment_slope, log_growth_sd = log_growth_sd,
    log_recruit_mean_length = log_recruit_mean_length,
    log_recruit_sd = log_recruit_sd,
    log_length_weight_a = log_length_weight_a,
    log_length_weight_b = log_length_weight_b
  ))
}

#' The outputs of an increment form with values by year
#'
#' Growth steps at the year boundary, so the fractions of the year are not
#' read (evaluate_growth()).
#'
#' @inheritParams increment_growth
#' @param inputs The inputs of the form, with `increment_inputs`.
#' @param fractions Not read.
#' @return The outputs of increment_growth().
#' @noRd
increment_growth_by_year <- function(inputs, parameters, n_years, fractions) {
  increment_growth(inputs[["increment_inputs"]], parameters, n_years)
}

#' The outputs of an increment form in either model type
#'
#' In a length-structured model, the growth matrix from the spread at the
#' population bin edges (growth_matrix_from_spread()), the share of recruits
#' in each bin (recruit_size_from_spread()), and weight at length, alpha
#' L^beta at the midpoint of each bin, the length the fish of a bin are read
#' at. In an age-structured model, the mean and SD of length at age
#' (length_at_age_from_increment()) and alpha and beta, from which
#' evaluate_growth() gives weight at age.
#'
#' The recruits' mean length and spread are 1 value for every year. With
#' growth values by year, year y's values grow every fish alive at the end
#' of year y, in both model types. So a length-structured model has 1 growth
#' matrix per year and the year after the last, which uses the last year's
#' values, as the other rates do.
#'
#' @param inputs The inputs (increment_growth_inputs()).
#' @param parameters The parameters by name, on the scales the forms take. A
#'   parameter that varies by year is a matrix with 1 row per model year.
#' @param n_years Number of model years, read when a parameter varies by
#'   year.
#' @return The outputs of the model type (see the top of this file).
#' @noRd
increment_growth <- function(inputs, parameters, n_years = NULL) {
  # RTMB: lets `x[i, ] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  spread <- growth_spreads[[inputs[["spread"]]]]
  spread_label <- spread[["label"]]
  by_year <- any(vapply(parameters, is.matrix, logical(1)))
  n_rows <- if (by_year) n_years + 1 else 1
  in_year <- function(label, year) {
    value_in_years(parameters[[label]], year, n_years)
  }
  year_values <- lapply(seq_len(n_rows), function(year) {
    list(
      increment_intercept = in_year("increment_intercept", year),
      increment_slope = in_year("increment_slope", year),
      spread_value = exp(in_year(paste0("log_growth_", spread_label), year))
    )
  })
  recruit_mean_length <- exp(parameters[["log_recruit_mean_length"]])
  recruit_spread <- exp(parameters[[paste0("log_recruit_", spread_label)]])
  # alpha and beta of weight at length, 1 value or 1 per row of the outputs.
  length_weight_a <- exp(in_year("log_length_weight_a", seq_len(n_rows)))
  length_weight_b <- exp(in_year("log_length_weight_b", seq_len(n_rows)))
  if (inputs[["model_type"]] == "LengthStructured") {
    lower_edges <- inputs[["lower_edges"]]
    midpoints <- inputs[["midpoints"]]
    growth_matrix <- lapply(year_values, function(values) {
      growth_matrix_from_spread(
        lower_edges, linear_increment(midpoints, values), spread,
        values[["spread_value"]]
      )
    })
    weight_at_length <- matrix(0, n_rows, length(midpoints))
    for (year in seq_len(n_rows)) {
      weight_at_length[year, ] <-
        length_weight_a[min(year, length(length_weight_a))] *
          midpoints^length_weight_b[min(year, length(length_weight_b))]
    }
    return(list(
      growth_matrix = if (by_year) growth_matrix else growth_matrix[[1]],
      recruit_size = recruit_size_from_spread(
        lower_edges, inputs[["recruit_max_length"]], recruit_mean_length,
        spread, recruit_spread
      ),
      weight_at_length = if (by_year) {
        weight_at_length
      } else {
        weight_at_length[1, ]
      }
    ))
  }
  length_at_age <- length_at_age_from_increment(
    inputs[["n_ages"]], year_values, recruit_mean_length,
    sqrt(spread[["variance"]](recruit_mean_length, recruit_spread)), spread,
    linear_increment
  )
  list(
    mean_length_at_age = length_at_age[["mean"]],
    sd_length_at_age = length_at_age[["sd"]],
    length_weight_a = length_weight_a,
    length_weight_b = length_weight_b
  )
}

# Inputs ----------------------------------------------------------------------
#
# Each takes the FIMSFrame and the parameter tibble and returns the module's
# arguments that are not parameters.

#' Weight at age from the data, years (n_years + 1) by ages
#' @noRd
ewaa_growth_inputs <- function(data, parameters) {
  # The model years and the year after the last model year.
  n_rows <- get_n_years(data) + 1
  weight_at_age <- model_weight_at_age(data)
  check_weight_at_age_dimensions(weight_at_age, n_rows, get_n_ages(data))
  list(weight_at_age = matrix(
    weight_at_age, n_rows, get_n_ages(data),
    byrow = TRUE
  ))
}

#' Ages and the 2 reference ages
#' @noRd
von_bertalanffy_schnute_growth_inputs <- function(data, parameters) {
  reference_rows <- parameters |>
    dplyr::filter(
      .data[["module_name"]] == "Growth",
      .data[["label"]] %in% c(
        "reference_age_for_length_young", "reference_age_for_length_old"
      )
    )
  is_estimated <- reference_rows[["estimation_type"]] %in%
    c("fixed_effects", "random_effects")
  if (any(is_estimated)) {
    cli::cli_abort(c(
      "x" = "Reference ages must be constant, but
      {.val {reference_rows[['label']][is_estimated]}} {?is/are} estimated.",
      "i" = "Length at age switches form at the young reference age, and the
      switch cannot depend on an estimated value.",
      "i" = "Check them with {.code dplyr::filter(parameters, module_name ==
      \"Growth\", grepl(\"reference_age\", label))}."
    ))
  }
  reference_age <- function(label) {
    reference_rows[["value"]][reference_rows[["label"]] == label]
  }
  list(
    age = get_ages(data),
    reference_ages = c(
      reference_age("reference_age_for_length_young"),
      reference_age("reference_age_for_length_old")
    )
  )
}

#' The inputs of an increment form: its spread and the model's bins
#'
#' A length-structured model reads the lower edges and midpoints of the
#' population length bins and `recruit_max_length`, the lower edge of the
#' largest bin recruits enter (recruit_size_from_spread()). It is a constant
#' input, 1 row for the population, as GMACS gives 1 number of size classes
#' recruits enter. An age-structured model reads the number of ages, and no
#' `recruit_max_length`, as its recruits have a length, not a bin.
#'
#' @param data The FIMSFrame.
#' @param parameters The parameter tibble.
#' @param spread The name of the form's spread in growth_spreads.
#' @return A list with `increment_inputs`.
#' @noRd
increment_growth_inputs <- function(data, parameters, spread) {
  model_type <- get_model_type(data)
  recruit_max_rows <- dplyr::filter(
    parameters,
    .data[["module_name"]] %in% "Growth",
    .data[["label"]] %in% "recruit_max_length"
  )
  find_rows <- "Find the row with {.code dplyr::filter(parameters, label ==
    \"recruit_max_length\")}."
  if (model_type != "LengthStructured") {
    if (nrow(recruit_max_rows) > 0) {
      cli::cli_abort(c(
        "x" = "Growth has a {.val recruit_max_length} row, but the model is
        {.val {model_type}}.",
        "i" = "{.val recruit_max_length} is the largest length bin recruits
        enter in a length-structured model. The recruits of an age-structured
        model have a length at the youngest age, set by
        {.val recruit_mean_length}.",
        "i" = "Remove the row. {find_rows}"
      ))
    }
    return(list(increment_inputs = list(
      spread = spread, model_type = model_type, n_ages = get_n_ages(data)
    )))
  }
  lower_edges <- population_length_bins(get_data(data))
  estimation_type <- recruit_max_rows[["estimation_type"]]
  is_estimated <- !standard_estimation_type(estimation_type) %in%
    c("constant", NA)
  if (nrow(recruit_max_rows) != 1 || is_estimated ||
    !recruit_max_rows[["value"]] %in% lower_edges) {
    cli::cli_abort(c(
      "x" = if (nrow(recruit_max_rows) == 0) {
        "Growth has no {.val recruit_max_length} row."
      } else if (nrow(recruit_max_rows) > 1) {
        "Growth has {nrow(recruit_max_rows)} {.val recruit_max_length} rows."
      } else if (is_estimated) {
        "The {.val recruit_max_length} row is estimated, as
        {.val {estimation_type}}."
      } else {
        "The {.val recruit_max_length} is {.val {recruit_max_rows[['value']]}},
        not a lower edge of the population length bins."
      },
      "i" = "Growth needs 1 constant {.val recruit_max_length} row whose value
      is a lower edge of the population length bins,
      {.val {lower_edges}}. Recruits enter the bins up to the one that starts
      at {.val recruit_max_length}.",
      "i" = find_rows
    ))
  }
  list(increment_inputs = list(
    spread = spread, model_type = model_type, lower_edges = lower_edges,
    midpoints = length_bin_midpoints(lower_edges),
    recruit_max_length = recruit_max_rows[["value"]]
  ))
}

#' The scale each increment growth parameter is estimated on
#'
#' The spread, the recruits' mean length and spread, and alpha and beta of
#' weight at length are above 0, so they are estimated on the log scale. The
#' increment's intercept and slope are not transformed, as the slope is
#' below 0 when larger fish grow less.
#'
#' @param rows The Growth rows of the parameter tibble.
#' @return "log" or NA (no transform) for each row.
#' @noRd
increment_working_scale <- function(rows) {
  log_scale_labels <- c(
    "growth_scale", "growth_sd", "recruit_mean_length", "recruit_scale",
    "recruit_sd", "length_weight_a", "length_weight_b"
  )
  dplyr::if_else(
    rows[["label"]] %in% log_scale_labels, "log", NA_character_
  )
}

#' The scale each von Bertalanffy parameter is estimated on
#'
#' The tibble shows natural values, but 7 of them are estimated on the log
#' scale, which keeps them positive. 2 settings keep L2 above L1 instead:
#' - When L2 is estimated, it is estimated as log(L2 - L1) (log_difference),
#'   so L2 = L1 + exp(x).
#' - When L1 is estimated and L2 is constant, L1 is on a logit scale bounded
#'   by 0 and L2.
#' The delta-method SDs and correlations are given on their working scales
#' already (log_sd_*, *_logit_corr).
#'
#' @param rows The Growth rows of the parameter tibble.
#' @return "log", "logit", "log_difference" or NA (no transform) for each
#'   row.
#' @noRd
von_bertalanffy_schnute_working_scale <- function(rows) {
  is_estimated <- function(label) {
    any(rows[["estimation_type"]][rows[["label"]] == label] %in%
      c("fixed_effects", "random_effects"))
  }
  log_scale_labels <- c(
    "mean_length_young", "mean_length_old", "growth_coefficient",
    "length_weight_a", "length_weight_b",
    "length_at_age_sd_young", "length_at_age_sd_old"
  )
  working_scale <- dplyr::if_else(rows[["label"]] %in% log_scale_labels, "log", NA_character_)
  if (is_estimated("mean_length_young") && !is_estimated("mean_length_old")) {
    working_scale[rows[["label"]] == "mean_length_young"] <- "logit"
  }
  if (is_estimated("mean_length_old")) {
    working_scale[rows[["label"]] == "mean_length_old"] <- "log_difference"
  }
  working_scale
}

#' Stop when a process or prior names a parameter of a growth type that has
#' none
#'
#' A growth type with no parameters has no by_year function
#' (growth_modules). EWAA reads weight at age from the data, and its 1 row
#' only names the type.
#'
#' @param growth_type The growth module, such as "EWAA".
#' @param target The label the process or prior names.
#' @param kind "process" or "prior".
#' @noRd
check_growth_has_parameters <- function(growth_type, target, kind) {
  growth_module <- growth_modules[[growth_type]]
  if (is.null(growth_module) || !is.null(growth_module[["by_year"]])) {
    return(invisible(TRUE))
  }
  cli::cli_abort(c(
    "x" = "{.val {growth_type}} growth has no growth parameters to vary, so
    it cannot take a {kind} on {.val {target}}.",
    "i" = "It reads weight at age from the {.val weight_at_age} data rows,
    which can differ by year.",
    "i" = "To estimate growth parameters, replace the Growth rows with
    {.code setup_default_Growth(data, module_type =
    \"VonBertalanffySchnute\")}."
  ))
}

#' The scale the model estimates each growth value on
#'
#' @param parameters The parameter tibble, or its Growth rows.
#' @return The scale of each Growth row that is not a process's or prior's
#'   own row, named by its label: "log", "logit", "log_difference", or
#'   "identity" for a value that is not transformed
#'   (von_bertalanffy_schnute_working_scale()).
#' @noRd
growth_scales <- function(parameters) {
  growth <- dplyr::filter(
    parameters,
    .data[["module_name"]] %in% "Growth", is.na(.data[["target_label"]])
  )
  growth_type <- unique(stats::na.omit(growth[["module_type"]]))
  scale <- growth_modules[[growth_type]][["working_scale"]](growth)
  stats::setNames(dplyr::coalesce(scale, "identity"), growth[["label"]])
}

#' Stop when a process or prior names a growth parameter by its old name
#'
#' Labels are natural, so log_growth_coefficient, the name of k on the log
#' scale it is estimated on, is written `log(growth_coefficient)`, and
#' log_difference_mean_length_old is
#' `log(mean_length_old - mean_length_young)`.
#'
#' @param target The label the formula names.
#' @param scales The scale of each growth label, by label (growth_scales()).
#' @param formula_type "process" or "prior".
#' @noRd
check_old_growth_label <- function(target, scales, formula_type) {
  label <- sub("^(log_difference|logit|log)_", "", target)
  is_transformed <- names(scales)[scales != "identity"]
  if (target %in% names(scales) || !label %in% is_transformed) {
    return(invisible(TRUE))
  }
  stop_old_label(
    target, label, link_form(label, scales[[label]]), formula_type
  )
}

#' The working label of the growth parameter a process names
#'
#' A process on a growth parameter acts on the scale the model estimates it
#' on, so its formula names the label with the link of that scale, as
#' `log(growth_coefficient) ~ ...`. The scale is the one the parameter has
#' once the process estimates it, so a process on L2 is on
#' `log(mean_length_old - mean_length_young)`. Another link stops and names
#' the right one, as for any label (check_process_link()), and so does an old
#' name such as log_growth_coefficient, so the scale is never guessed. A
#' growth type with no parameters, such as EWAA, is an error too.
#'
#' @param parameters The parameter tibble.
#' @param target The label the add_process() formula names.
#' @param link The link the formula writes (formula_target()).
#' @return The target's working label, such as "log_growth_coefficient",
#'   which names the target in the process's own rows.
#' @noRd
growth_process_label <- function(parameters, target, link) {
  growth <- dplyr::filter(
    parameters,
    .data[["module_name"]] %in% "Growth", is.na(.data[["target_label"]])
  )
  growth_type <- unique(stats::na.omit(growth[["module_type"]]))
  # With no Growth rows, check_process() says so.
  if (length(growth_type) != 1) {
    return(target)
  }
  check_growth_has_parameters(growth_type, target, "process")
  labels <- unique(growth[["label"]])
  # The scale of each label once it is estimated.
  scales <- vapply(labels, function(label) {
    estimated <- growth
    estimated[["estimation_type"]][estimated[["label"]] == label] <-
      "fixed_effects"
    growth_scales(estimated)[[label]]
  }, character(1))
  check_old_growth_label(target, scales, "process")
  if (!target %in% labels) {
    label_rows <- growth[match(labels, growth[["label"]]), ]
    can_vary <- !parameter_rules(label_rows)[["by_year"]] %in% "no"
    working_forms <- unname(mapply(link_form, labels, scales))
    cli::cli_abort(c(
      "x" = "There are no {.val {target}} rows for {.val Growth}.",
      "i" = "A growth process can be on
      {.or {.code {working_forms[can_vary]}}}."
    ))
  }
  scale <- scales[[target]]
  check_process_link(target, link, scale)
  working_label <- if (scale == "identity") {
    target
  } else {
    paste(scale, target, sep = "_")
  }
  target_labels <- c(target, working_label)
  if (has_prior(parameters, target_labels, "Growth", NA_character_)) {
    cli::cli_abort(c(
      "x" = "{.val {target}} has a prior, so it cannot also take a process.",
      "i" = "Add the process first, then put priors on its parameters, such
      as {.code {working_label}_sd ~ normal(...)}."
    ))
  }
  # An estimated L2 is L1 + exp(x), so with L1 by year its 1 row would
  # change every year, which initialize_fims() refuses
  # (validate_von_bertalanffy_schnute_growth_inputs()).
  old_rows <- growth[growth[["label"]] == "mean_length_old", ]
  if (target == "mean_length_young" && nrow(old_rows) == 1 &&
    !standard_estimation_type(old_rows[["estimation_type"]]) %in%
      c("constant", NA)) {
    cli::cli_abort(c(
      "x" = "A process or blocks by year on {.val {target}} need
      {.val mean_length_old} by year, because an estimated mean_length_old is
      mean_length_young plus a difference estimated on the log scale.",
      "i" = "Add the process on mean_length_old first, as
      {.code {deparse1(length_difference)} ~ ...}. Or, before
      {.fn add_process}, give mean_length_old 1 row per model year. Rows
      that share 1 estimate through {.var map_group} keep the difference
      from mean_length_young, not mean_length_old, the same every year. To
      keep mean_length_old the same, hold it constant."
    ))
  }
  working_label
}

#' Name a growth process's own rows by the target's working label
#'
#' add_process() writes a process on the tibble label, whose values are on
#' the natural scale. The model estimates the target on its working scale
#' (growth_to_working_scale()), so the process's own rows name it by its
#' working label, which process_densities() and add_priors() read. Each
#' expected_mean starts from the mean, on that scale, of the estimated
#' values of its block, as add_process() starts it for other parameters.
#'
#' @param parameters The parameter tibble with the process written.
#' @param process The output of check_process().
#' @param working_label The target's working label, such as
#'   "log_growth_coefficient".
#' @return The parameter tibble.
#' @noRd
growth_process_rows <- function(parameters, process, working_label) {
  is_own_row <- parameters[["module_name"]] %in% "Growth" &
    parameters[["target_label"]] %in% process[["target"]]
  parameters[["target_label"]][is_own_row] <- working_label
  is_mean <- is_own_row & parameters[["label"]] == "expected_mean"
  if (!any(is_mean)) {
    return(parameters)
  }
  # The target's rows in the order add_process() wrote them, and so in the
  # order of its blocks and of the expected_mean rows.
  target_rows <- growth_to_working_scale(parameters) |>
    dplyr::filter(
      .data[["module_name"]] %in% "Growth",
      .data[["original_label"]] == process[["target"]],
      is.na(.data[["target_label"]])
    )
  estimated_value <- dplyr::if_else(
    target_rows[["estimation_type"]] == "constant", NA_real_,
    target_rows[["value"]]
  )
  parameters[["value"]][is_mean] <- stats::ave(
    estimated_value, process[["group"]],
    FUN = function(block_values) mean(block_values, na.rm = TRUE)
  )
  parameters
}

#' Stop when a growth process or prior names a scale its target no longer
#' has
#'
#' The own rows of a process or prior name the target by the working label it
#' had when add_process() or add_priors() wrote them, such as
#' logit_mean_length_young for `logit(mean_length_young) ~ ...`. The scale of
#' L1 follows the estimation of L1 and L2 (logit when L1 is estimated below a
#' constant L2, log otherwise), and an estimated L2 is log_difference. So a
#' change to their estimation afterward would leave the process or prior on a
#' label the model does not have. A prior on a natural value, such as
#' `mean_length_young ~ ...`, fits any scale.
#'
#' @param growth The Growth rows of the parameter tibble.
#' @noRd
check_growth_process_labels <- function(growth) {
  growth <- add_process_columns(growth)
  # A multivariate normal prior's correlation rows name their targets by
  # flat name, so they are left out. Its other rows name each growth target
  # as a normal prior does.
  is_own_row <- growth[["distribution_type"]] %in% c("process", "prior") &
    !is.na(growth[["target_label"]]) &
    !(growth[["distribution_type"]] %in% "prior" &
      growth[["label"]] %in% "cholesky_correlation")
  target_rows <- dplyr::filter(growth, is.na(.data[["target_label"]]))
  growth_type <- unique(stats::na.omit(target_rows[["module_type"]]))
  if (!any(is_own_row) || length(growth_type) != 1) {
    return(invisible(TRUE))
  }
  scale <- growth_scales(target_rows)
  working_labels <- dplyr::if_else(
    scale == "identity", target_rows[["label"]],
    paste(scale, target_rows[["label"]], sep = "_")
  )
  # A prior can also be on a process's own parameter, by its flat name, such
  # as log_growth_coefficient_sd.
  is_process_row <- is_own_row & growth[["distribution_type"]] == "process"
  model_labels <- c(
    working_labels, target_rows[["label"]], flat_label(growth)[is_process_row]
  )
  for (kind in c("process", "prior")) {
    # A correlation row names its 2 targets, such as
    # "log_mean_length_young:log_growth_coefficient".
    labels <- unique(unlist(strsplit(growth[["target_label"]][
      is_own_row & growth[["distribution_type"]] == kind
    ], ":", fixed = TRUE)))
    for (label in setdiff(labels, model_labels)) {
      is_target <- endsWith(label, paste0("_", target_rows[["label"]]))
      # A label that names no growth parameter, such as one written by hand,
      # is left to the density checks, which stop on it.
      if (!any(is_target)) {
        next
      }
      add_function <- if (kind == "process") "add_process" else "add_priors"
      target <- target_rows[["label"]][is_target][1]
      # The label's prefix is the scale it had, such as logit.
      old_form <- link_form(target, sub(paste0("_", target, "$"), "", label))
      new_form <- link_form(target, scale[is_target][1])
      cli::cli_abort(c(
        "x" = "The {kind} on {.val {target}} is on {.code {old_form}}, but the
        model now estimates {.val {target}} as {.code {new_form}}.",
        "i" = "The scales of mean_length_young and mean_length_old follow
        how both are estimated. Set the estimation of both before
        {.fn {add_function}}, then add the {kind} again.",
        "i" = if (kind == "prior") {
          "A prior on {.val {target}} itself fits either scale."
        }
      ))
    }
  }
  invisible(TRUE)
}

#' The natural growth values that priors score
#'
#' Growth reads the values the model estimates (growth_to_working_scale()),
#' so a natural value is computed only for a prior on it, such as
#' `growth_coefficient ~ normal(mean = 0.2, sd = 0.05)`
#' (natural_parameters()). L1 on the logit scale is bounded by 0 and L2, and
#' an estimated L2 is L1 + exp(x), so the bound of each is the other length,
#' a value of the model, named by its natural name. That length is on the
#' log scale, so it comes first and the model computes it first.
#'
#' @param parameter_table The parameter table from initialize_parameters().
#' @return A list by natural name, as natural_parameter_specs() gives.
#' @noRd
growth_natural_specs <- function(parameter_table) {
  is_growth <- parameter_table[["module_name"]] %in% "Growth"
  is_prior <- is_growth &
    parameter_table[["distribution_type"]] %in% "prior" &
    !is.na(parameter_table[["target_label"]])
  is_value <- is_growth & is.na(parameter_table[["target_label"]]) &
    !is.na(parameter_table[["working_scale"]])
  prior_targets <- paste0(
    "Growth.", unique(parameter_table[["target_label"]][is_prior])
  )
  scales <- parameter_table[["working_scale"]][
    is_value & parameter_table[["natural_name"]] %in% prior_targets
  ]
  bounds <- c(
    logit = "Growth.mean_length_old",
    log_difference = "Growth.mean_length_young"
  )
  rows <- parameter_table[is_value & parameter_table[["natural_name"]] %in%
    c(prior_targets, bounds[intersect(names(bounds), scales)]), ]
  rows <- rows[!duplicated(rows[["natural_name"]]), ]
  rows <- rows[order(rows[["working_scale"]] != "log"), ]
  specs <- lapply(seq_len(nrow(rows)), function(row) {
    scale <- rows[["working_scale"]][row]
    list(
      working_name = rows[["name"]][row],
      transformation = scale,
      lower = if (scale == "log_difference") bounds[["log_difference"]] else 0,
      upper = if (scale == "logit") bounds[["logit"]] else Inf
    )
  })
  stats::setNames(specs, rows[["natural_name"]])
}

#' Stop when a growth module returns an output of the wrong size
#'
#' The model calls growth directly, not through call_module(), because growth
#' returns a list. R would recycle an output of the wrong size into the model
#' without an error.
#'
#' @param growth The list the growth module returned.
#' @param module_type The growth module, such as "EWAA".
#' @param n_ages Number of bins: the ages, or the length bins of a
#'   length-structured model.
#' @param n_years Number of model years.
#' @noRd
check_growth_output <- function(growth, module_type, n_ages, n_years) {
  # Size of each output: its number of values, or its rows and columns for a
  # matrix. An output by year has n_years + 1 rows or values (see the top of
  # this file). The growth matrix is 1 [bin, bin] matrix, or a list with 1
  # per year.
  by_age <- function(output) {
    if (is.matrix(growth[[output]])) c(n_years + 1, n_ages) else n_ages
  }
  growth_matrix_size <- if (is.list(growth[["growth_matrix"]])) {
    c(n_years + 1, n_ages, n_ages)
  } else {
    c(n_ages, n_ages)
  }
  # alpha and beta of weight at length are 1 value or 1 per year.
  size_by_year <- function(output) {
    if (length(growth[[output]]) > 1) n_years + 1 else 1
  }
  needed <- list(
    weight_at_age = by_age("weight_at_age"),
    mean_length_at_age = by_age("mean_length_at_age"),
    sd_length_at_age = by_age("sd_length_at_age"),
    length_weight_a = size_by_year("length_weight_a"),
    length_weight_b = size_by_year("length_weight_b"),
    weight_at_length = by_age("weight_at_length"),
    growth_matrix = growth_matrix_size,
    recruit_size = n_ages
  )
  for (output in intersect(names(needed), names(growth))) {
    value <- growth[[output]]
    # A list of growth matrices has 1 size only if every matrix has it.
    found <- if (is.list(value)) {
      sizes <- unique(lapply(value, dim))
      c(length(value), if (length(sizes) == 1) sizes[[1]] else NA)
    } else if (is.matrix(value)) {
      dim(value)
    } else {
      length(value)
    }
    if (!identical(as.numeric(found), as.numeric(needed[[output]]))) {
      found_size <- paste(found, collapse = " x ")
      needed_size <- paste(needed[[output]], collapse = " x ")
      cli::cli_abort(c(
        "x" = "The growth module {.val {module_type}} returned
        {.code {output}} of size {found_size}.",
        "i" = "It needs size {needed_size}. The model has {.val {n_ages}} bins
        and {.val {n_years}} years.",
        "i" = "Check what its {.code evaluate} or {.code by_year} function in
        {.code growth_modules} in {.file R/module_growth.R} returns."
      ))
    }
  }
  invisible(TRUE)
}

#' Growth of the population at a time of year, in 1 call or 1 per year
#'
#' A growth parameter that varies by year is a matrix with 1 row per model
#' year (initialize_parameters()). When none does, the growth type's
#' `evaluate` runs at the exact ages of the fish, `age` plus the fraction of
#' the year, once for each fraction. Its outputs are the same in every year
#' with the same fraction. Otherwise its `by_year` function gives every year's
#' growth at that year's fraction. A type whose inputs have no `age`, such as
#' EWAA, gives the same growth at any time. A type that models length gets
#' its weight at age from its lengths here (add_weight_at_age()).
#'
#' @param growth_type The growth module, such as "VonBertalanffySchnute".
#' @param inputs Its inputs that are not parameters.
#' @param parameters Its parameters by name, or NULL for EWAA.
#' @param n_years Number of model years.
#' @param fractions The fraction of the year growth is read at, in each model
#'   year and the year after the last (n_years + 1 values), or 1 value for
#'   every year. 0 is the start of the year.
#' @return The growth module's outputs (see the top of this file), with
#'   weight at age.
#' @noRd
evaluate_growth <- function(growth_type, inputs, parameters, n_years,
                            fractions = 0) {
  # RTMB: lets `x[i, ] <- value` store AD values in a plain matrix.
  "[<-" <- RTMB::ADoverload("[<-")
  growth_module <- growth_modules[[growth_type]]
  if (any(vapply(parameters, is.matrix, logical(1)))) {
    return(add_weight_at_age(
      growth_module[["by_year"]](inputs, parameters, n_years, fractions),
      growth_type
    ))
  }
  at_fraction <- function(fraction) {
    if (utils::hasName(inputs, "age")) {
      inputs[["age"]] <- inputs[["age"]] + fraction
    }
    do.call(growth_module[["evaluate"]], c(inputs, parameters))
  }
  each_fraction <- unique(fractions)
  if (length(each_fraction) == 1 || !utils::hasName(inputs, "age")) {
    return(add_weight_at_age(at_fraction(fractions[1]), growth_type))
  }
  # The fraction changes by year, so each output by age has 1 row per year,
  # from the evaluation at that year's fraction. alpha and beta of weight at
  # length do not change within the year.
  by_fraction <- lapply(each_fraction, at_fraction)
  which_fraction <- match(rep_len(fractions, n_years + 1), each_fraction)
  outputs <- names(by_fraction[[1]])
  growth <- lapply(stats::setNames(outputs, outputs), function(output) {
    if (output %in% length_weight_outputs) {
      return(by_fraction[[1]][[output]])
    }
    by_year <- matrix(0, n_years + 1, length(inputs[["age"]]))
    for (year in seq_len(n_years + 1)) {
      by_year[year, ] <- by_fraction[[which_fraction[year]]][[output]]
    }
    by_year
  })
  add_weight_at_age(growth, growth_type)
}

# The outputs of a growth module that models length that give weight at
# length, W = alpha L^beta: 1 value, or 1 per year.
length_weight_outputs <- c("length_weight_a", "length_weight_b")

#' Weight at age of a growth module that models length
#'
#' Weight at age is the mean weight of the fish of each age,
#'   E[W | a] = integral of alpha L^beta f(L | a) dL,
#' where f(L | a) is the normal density of length at age, with mean mu_a and
#' SD sigma_a, by 10 Gauss-Hermite nodes (expected_at_length()). W is convex
#' in L for beta above 1, so this is above the weight at mean length. For
#' beta = 3 it is alpha mu_a^3 (1 + 3 CV_a^2), 3% above it at a CV of 0.1. 10
#' nodes are exact for whole-number beta up to 19 when every node is above 0
#' length. Weight at age reads no length bins, so a fleet's length bins do
#' not change it.
#'
#' It is added here for every module that models length, so a new module gets
#' the weight of its own lengths without code of its own. Such a module that
#' returns its own weight at age stops, as its weight and lengths could
#' disagree.
#'
#' @param growth The outputs of the growth module.
#' @param growth_type The growth module, such as "VonBertalanffySchnute".
#' @return `growth`, with `weight_at_age` when the module models length.
#' @noRd
add_weight_at_age <- function(growth, growth_type) {
  # In a length-structured model the module gives weight at length, so it
  # has no length at age.
  if (!growth_modules[[growth_type]][["models_length"]] ||
    utils::hasName(growth, "growth_matrix")) {
    return(growth)
  }
  if (utils::hasName(growth, "weight_at_age")) {
    cli::cli_abort(c(
      "x" = "The growth module {.val {growth_type}} models length and returns
      {.code weight_at_age}.",
      "i" = "A module that models length returns the mean and SD of length at
      age and {.code length_weight_a} and {.code length_weight_b}. The model
      gives its weight at age, the mean weight of the fish of each age, from
      them.",
      "i" = "Remove {.code weight_at_age} from what its {.code evaluate} and
      {.code by_year} functions in {.code growth_modules} in
      {.file R/module_growth.R} return."
    ))
  }
  length_weight_a <- growth[["length_weight_a"]]
  length_weight_b <- growth[["length_weight_b"]]
  # 1 value, or 1 per year, which multiplies each row of a [year, age]
  # matrix of lengths.
  growth[["weight_at_age"]] <- expected_at_length(
    function(fish_length) length_weight_a * fish_length^length_weight_b,
    growth[["mean_length_at_age"]], growth[["sd_length_at_age"]],
    n_nodes = 10
  )
  growth
}

# Growth modules --------------------------------------------------------------
#
# 1 entry per growth type:
# - evaluate: the module function. A function of `age` gives its outputs at
#   those exact ages (evaluate_growth()).
# - by_year: the module function when a parameter varies by year, at a
#   fraction of each year, called by evaluate_growth(), or NULL for a type
#   with no parameters.
# - inputs: its non-parameter inputs, from the data.
# - models_length: TRUE if it gives length at age in an age-structured model,
#   so fleets' age-to-length keys come from growth.
# - model_types: the model types it can run in (model_bins in
#   R/core_model.R). A module of a length-structured model gives the outputs
#   at the top of this file.
# - working_scale: the scale each tibble row is estimated on ("log", "logit",
#   "log_difference" or NA). initialize_fims() transforms them and names them
#   log_*, logit_* or log_difference_*. Rows in growth_input_labels are data
#   (see `inputs`).
growth_modules <- list(
  EWAA = list(
    evaluate = ewaa_growth,
    by_year = NULL,
    inputs = ewaa_growth_inputs,
    models_length = FALSE,
    model_types = "AgeStructured",
    working_scale = function(rows) rep(NA_character_, nrow(rows))
  ),
  VonBertalanffySchnute = list(
    evaluate = von_bertalanffy_schnute_growth,
    by_year = von_bertalanffy_schnute_growth_by_year,
    inputs = von_bertalanffy_schnute_growth_inputs,
    models_length = TRUE,
    model_types = "AgeStructured",
    working_scale = von_bertalanffy_schnute_working_scale
  ),
  # The first growth module of a length-structured model is its default
  # (choose_default_Growth_module_type()).
  LinearGammaIncrement = list(
    evaluate = linear_gamma_increment_growth,
    by_year = increment_growth_by_year,
    inputs = function(data, parameters) {
      increment_growth_inputs(data, parameters, "gamma")
    },
    models_length = TRUE,
    model_types = c("AgeStructured", "LengthStructured"),
    working_scale = increment_working_scale
  ),
  LinearNormalIncrement = list(
    evaluate = linear_normal_increment_growth,
    by_year = increment_growth_by_year,
    inputs = function(data, parameters) {
      increment_growth_inputs(data, parameters, "normal")
    },
    models_length = TRUE,
    model_types = c("AgeStructured", "LengthStructured"),
    working_scale = increment_working_scale
  )
)

# Growth rows that are inputs, not parameters: the von Bertalanffy reference
# ages and the largest bin recruits enter (increment_growth_inputs()).
growth_input_labels <- c(
  "reference_age_for_length_young", "reference_age_for_length_old",
  "recruit_max_length"
)

#' The growth modules that run in a model type
#'
#' @param model_type The model type (FIMSFrame()).
#' @return The names of the growth modules whose `model_types` include it.
#' @noRd
growth_types_of <- function(model_type) {
  names(Filter(function(growth_module) {
    model_type %in% growth_module[["model_types"]]
  }, growth_modules))
}

# The rules of the Growth labels. See "Module declarations" in
# R/module_registry.R. L1, L2, k, the length-weight parameters and the
# interpolation SDs may vary by year (von_bertalanffy_schnute_growth_by_year()).
# The reference ages place the switch from the line to the curve, which the
# model reads once, and the delta-method SDs and correlations are 1 covariance
# matrix. The increment, its spread, and the length-weight parameters of an
# increment form may vary by year (increment_growth()). The recruits' mean
# length and spread, and the largest bin they enter, are 1 value for every
# year.
growth_declaration <- list(
  forms = NULL,
  owner = "population",
  required = TRUE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower, ~upper,
    ~is_input, ~process_mean, ~process_structures,
    "reference_age_for_length_young", NA, "no", FALSE, "identity", -Inf, Inf,
    FALSE, NA, NA,
    "reference_age_for_length_old", NA, "no", FALSE, "identity", -Inf, Inf,
    FALSE, NA, NA,
    "log_sd_mean_length_young", NA, "no", FALSE, "identity", -Inf, Inf, FALSE,
    NA, NA,
    "log_sd_mean_length_old", NA, "no", FALSE, "identity", -Inf, Inf, FALSE, NA,
    NA,
    "log_sd_growth_coefficient", NA, "no", FALSE, "identity", -Inf, Inf, FALSE,
    NA, NA,
    "mean_length_young_mean_length_old_logit_corr", NA, "no", FALSE, "identity",
    -Inf, Inf, FALSE, NA, NA,
    "mean_length_young_growth_coefficient_logit_corr", NA, "no", FALSE,
    "identity", -Inf, Inf, FALSE, NA, NA,
    "mean_length_old_growth_coefficient_logit_corr", NA, "no", FALSE,
    "identity", -Inf, Inf, FALSE, NA, NA,
    "recruit_mean_length", NA, "no", FALSE, "identity", -Inf, Inf, FALSE, NA,
    NA,
    "recruit_scale", NA, "no", FALSE, "identity", -Inf, Inf, FALSE, NA, NA,
    "recruit_sd", NA, "no", FALSE, "identity", -Inf, Inf, FALSE, NA, NA,
    "recruit_max_length", NA, "no", FALSE, "identity", -Inf, Inf, FALSE, NA,
    NA
  )
)
