# Annual, single-reproductive-sex population kernels. Source biology.R first.
# Validate numeric inputs before taping. Annual age classes end in a plus group.

population_validate <- function(context, mortality, r0, steepness) {
  ages <- context$ages
  if (length(ages) > 1L && any(abs(diff(ages) - 1) > 1e-10)) {
    stop("population ages must be spaced one year apart")
  }
  if (!is.numeric(mortality) ||
    !(length(mortality) %in% c(1L, length(ages))) ||
    any(!is.finite(mortality)) || any(mortality < 0) ||
    utils::tail(mortality, 1) <= 0) {
    stop("mortality must be a nonnegative scalar or age vector with positive terminal M")
  }
  if (!is.numeric(r0) || length(r0) != 1L || !is.finite(r0) || r0 <= 0) {
    stop("r0 must be a positive finite scalar")
  }
  if (!is.numeric(steepness) || length(steepness) != 1L ||
    !is.finite(steepness) || steepness <= 0.2 || steepness >= 1) {
    stop("steepness must lie strictly between 0.2 and 1")
  }
  invisible(TRUE)
}

population_mortality_at_age <- function(mortality, n_age) {
  # Length checks depend on structure, not on differentiable parameter values.
  if (length(mortality) == 1L) {
    return(rep(mortality, n_age))
  }
  if (length(mortality) != n_age) {
    stop("mortality must be scalar or match the number of ages")
  }
  mortality
}

population_numbers_per_recruit <- function(context, mortality) {
  n_age <- length(context$ages)
  m <- population_mortality_at_age(mortality, n_age)
  # Use a list to avoid assigning AD values into a plain numeric vector.
  survivors <- vector("list", n_age)
  survivors[[1]] <- 1 + 0 * m[1]
  if (n_age > 1L) {
    for (i in 2:n_age) {
      survivors[[i]] <- survivors[[i - 1L]] * exp(-m[i - 1L])
    }
  }
  # The exponential CDF evaluates 1 - exp(-M) stably near zero.
  # RTMB 1.7 expm1() gave incorrect AD derivatives in the gradient check.
  survivors[[n_age]] <- survivors[[n_age]] / RTMB::pexp(m[n_age], rate = 1)
  do.call(c, survivors)
}

population_advance <- function(numbers, mortality, recruits) {
  n_age <- length(numbers)
  if (n_age < 1L || length(recruits) != 1L) {
    stop("numbers must be nonempty and recruits must be scalar")
  }
  m <- population_mortality_at_age(mortality, n_age)
  survivors <- numbers * exp(-m)
  if (n_age == 1L) {
    return(recruits + survivors)
  }
  # Recruits enter the first age at the start of the next year. Terminal fish
  # retain terminal-age mortality and biology for every subsequent year.
  # Put AD values first when concatenating. A numeric prefix can strip the
  # advector class when these functions run outside the global environment.
  c(recruits + 0 * survivors[1], utils::head(survivors, -1)) +
    survivors[n_age] * c(rep(0, n_age - 1L), 1)
}

population_unfished <- function(context, products, mortality, r0) {
  if (length(products$reproductive_output) != length(context$ages)) {
    stop("reproductive output must match the number of ages")
  }
  m <- population_mortality_at_age(mortality, length(context$ages))
  npr <- population_numbers_per_recruit(context, m)
  spr0 <- biology_spawning_output(npr, m, context, products)
  list(
    numbers_per_recruit = npr,
    spr0 = spr0,
    numbers = r0 * npr,
    b0 = r0 * spr0,
    r0 = r0
  )
}

population_recruitment_bh <- function(spawning_output, equilibrium, steepness) {
  # B0 and spawning_output must have the same reproductive-output units.
  # Deterministic expectation: no deviations or lognormal bias adjustment.
  ratio <- spawning_output / equilibrium$b0
  4 * steepness * equilibrium$r0 * ratio /
    ((1 - steepness) + (5 * steepness - 1) * ratio)
}
