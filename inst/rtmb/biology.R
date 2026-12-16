# Experimental biology kernels. Source this file; no FIMS DLL is required.
# Parameters are natural-scale scalars. Validate ordinary numeric inputs before
# taping; kernels deliberately avoid branches on estimated parameter values.

biology_context <- function(ages, length_edges, spawning_fraction = 0.5) {
  if (!is.numeric(ages) || !length(ages) || any(!is.finite(ages)) ||
    any(ages < 0) || is.unsorted(ages, strictly = TRUE)) {
    stop("ages must be finite, nonnegative, and strictly increasing")
  }
  if (!is.numeric(length_edges) || length(length_edges) < 3L ||
    any(!is.finite(length_edges)) || any(length_edges < 0) ||
    is.unsorted(length_edges, strictly = TRUE)) {
    stop("length_edges must contain at least three increasing nonnegative edges")
  }
  if (length(spawning_fraction) != 1L || !is.finite(spawning_fraction) ||
    spawning_fraction < 0 || spawning_fraction > 1) {
    stop("spawning_fraction must be between zero and one")
  }
  list(
    ages = ages,
    length_centers = (utils::head(length_edges, -1) + utils::tail(length_edges, -1)) / 2,
    # Terminal bins absorb tails; outer edges only define representative centers.
    length_cuts = length_edges[2:(length(length_edges) - 1)],
    spawning_fraction = spawning_fraction
  )
}

biology_growth_vb <- function(age, linf, k, t0) {
  linf * (1 - exp(-k * (age - t0)))
}

biology_length_probabilities <- function(mean_length, sd_length, cuts, cdf = RTMB::pnorm) {
  # Construct using AD-aware arithmetic, rather than assigning AD values into
  # preallocated numeric matrices. Rows are ages; columns are length bins.
  rows <- lapply(seq_along(mean_length), function(i) {
    cumulative <- cdf((cuts - mean_length[i]) / sd_length[i])
    diff(c(0, cumulative, 1))
  })
  do.call(rbind, rows)
}

biology_weight <- function(length, alpha, beta) {
  alpha * length^beta
}

biology_maturity <- function(length, l50, slope) {
  1 / (1 + exp(-slope * (length - l50)))
}

biology_products <- function(context, parameters) {
  p <- parameters
  mean_length <- biology_growth_vb(
    context$ages + context$spawning_fraction, p$linf, p$k, p$t0
  )
  sd_length <- mean_length * p$length_cv
  probability <- biology_length_probabilities(
    mean_length, sd_length, context$length_cuts,
    cdf = if (is.null(context$normal_cdf)) RTMB::pnorm else context$normal_cdf
  )
  weight <- biology_weight(context$length_centers, p$weight_alpha, p$weight_beta)
  maturity <- biology_maturity(
    context$length_centers, p$maturity_l50,
    p$maturity_slope
  )
  # Fecundity is eggs (or a declared reproductive-output unit) per mature fish.
  fecundity <- p$fecundity_per_weight * weight
  list(
    mean_length = mean_length,
    sd_length = sd_length,
    probability_length = probability,
    mean_weight = drop(probability %*% weight),
    mature_fraction = drop(probability %*% maturity),
    reproductive_output = drop(probability %*% (maturity * fecundity))
  )
}

biology_spawning_output <- function(numbers, mortality, context, products) {
  # numbers: reproductive-sex abundance at start of year; mortality: annual Z.
  sum(numbers * exp(-mortality * context$spawning_fraction) *
    products$reproductive_output)
}

biology_example_parameters <- function() {
  list(
    linf = 80, k = 0.2, t0 = -0.5, length_cv = 0.1,
    weight_alpha = 1e-5, weight_beta = 3,
    maturity_l50 = 40, maturity_slope = 0.2,
    fecundity_per_weight = 1000
  )
}

biology_validate_parameters <- function(context, parameters) {
  required <- names(biology_example_parameters())
  for (name in required) {
    value <- parameters[[name]]
    if (!is.numeric(value) || length(value) != 1L || !is.finite(value)) {
      stop(name, " must be a finite numeric scalar")
    }
  }
  positive <- setdiff(required, c("t0", "maturity_l50"))
  if (any(unlist(parameters[positive]) <= 0)) {
    stop("scale, slope, and rate parameters must be positive")
  }
  if (any(context$ages + context$spawning_fraction <= parameters$t0)) {
    stop("evaluated ages must exceed t0 to give positive length and SD")
  }
  invisible(TRUE)
}
