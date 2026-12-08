# With TapeConfig(comparison="tape"), comparisons are numeric AD indicators.
fleet_catch_choose <- function(test, yes, no) test * yes + (1 - test) * no

# Single retained fleet, possibly spanning several biological groups.
# All arguments except scalar F are equal-length vectors. M must be positive.
fleet_catch_derivative <- function(f, numbers, mortality, selectivity, weight) {
  z <- mortality + f * selectivity
  dead_fraction <- RTMB::pexp(z, rate = 1)
  list(
    catch = sum(numbers * weight * f * selectivity / z * dead_fraction),
    derivative = sum(numbers * weight * selectivity *
      (mortality / z^2 * dead_fraction + f * selectivity / z * exp(-z)))
  )
}

fleet_solve_catch <- function(target_catch, numbers, mortality, selectivity,
                              weight, max_f = 2.95, iterations = 40L) {
  previous_config <- RTMB::TapeConfig(comparison = "tape")
  on.exit(do.call(RTMB::TapeConfig, as.list(previous_config)), add = TRUE)
  n <- length(numbers)
  if (n == 0L || any(c(length(mortality), length(selectivity), length(weight)) != n) ||
    length(target_catch) != 1L || length(max_f) != 1L ||
    length(iterations) != 1L || iterations < 1L) {
    stop("Catch solver requires matching age vectors, scalar target/max_f and positive iterations")
  }
  capacity <- fleet_catch_derivative(max_f, numbers, mortality, selectivity, weight)$catch
  target <- fleet_catch_choose(target_catch < capacity, target_catch, capacity)
  denominator <- fleet_catch_choose(capacity > 0, capacity, 1)
  f <- max_f * target / denominator
  lower <- 0 * f
  upper <- max_f + 0 * f
  # Fixed iterations use taped numeric comparison indicators. Newton steps preserve
  # root derivatives; bisection alone would not give useful AD derivatives.
  for (i in seq_len(iterations)) {
    evaluation <- fleet_catch_derivative(f, numbers, mortality, selectivity, weight)
    lower <- fleet_catch_choose(evaluation$catch < target, f, lower)
    upper <- fleet_catch_choose(evaluation$catch >= target, f, upper)
    slope <- fleet_catch_choose(evaluation$derivative > 0, evaluation$derivative, 1)
    proposal <- f + (target - evaluation$catch) / slope
    f <- fleet_catch_choose(
      (proposal >= lower) * (proposal <= upper),
      proposal, (lower + upper) / 2
    )
  }
  f <- fleet_catch_choose((target_catch >= capacity) * (target_catch > 0), max_f, f)
  predicted <- fleet_catch_derivative(f, numbers, mortality, selectivity, weight)$catch
  list(
    f = f, predicted_catch = predicted, capacity = capacity,
    shortfall = target_catch - predicted
  )
}

fleet_validate_catch_solver <- function(target_catch, numbers, mortality,
                                        selectivity, weight, max_f = 2.95) {
  if (!is.numeric(target_catch) || length(target_catch) != 1L ||
    !is.finite(target_catch) || target_catch < 0 ||
    !is.numeric(max_f) || length(max_f) != 1L || !is.finite(max_f) || max_f <= 0) {
    stop("target_catch must be nonnegative and max_f positive")
  }
  inputs <- list(numbers, mortality, selectivity, weight)
  if (length(numbers) == 0L || any(lengths(inputs) != length(numbers)) ||
    any(!vapply(inputs, is.numeric, logical(1))) || any(!is.finite(unlist(inputs))) ||
    any(numbers < 0) || any(mortality <= 0) || any(selectivity < 0 | selectivity > 1) ||
    any(weight <= 0)) {
    stop("Invalid catch solver age vectors")
  }
  invisible(TRUE)
}

# Restricted translation of SS 3.30.26 SS_popdyn.tpl, single annual fleet,
# full retention, catch multiplier 1, biomass catch, no other fishing fleets.
fleet_solve_ss_hybrid <- function(target_catch, numbers, mortality, selectivity,
                                  weight, max_f = 2.95, iterations = 4L) {
  vulnerable <- numbers * selectivity * weight
  midyear_vulnerable <- sum(vulnerable * exp(-.5 * mortality))
  rate <- target_catch / (midyear_vulnerable + .1 * target_catch)
  join <- 1 / (1 + exp(30 * (rate - .95)))
  rate <- join * rate + (1 - join) * .95
  f <- -log(1 - rate)
  if (iterations > 1L) {
    for (i in seq_len(iterations - 1L)) {
      z <- mortality + f * selectivity
      exposure <- RTMB::pexp(z, rate = 1) / z
      interim_catch <- f * sum(vulnerable * exposure)
      adjustment <- target_catch / (interim_catch + .0001)
      z <- mortality + adjustment * f * selectivity
      exposure <- RTMB::pexp(z, rate = 1) / z
      proposal <- target_catch / (sum(vulnerable * exposure) + .0001)
      join <- 1 / (1 + exp(30 * (proposal - .95 * max_f)))
      f <- join * proposal + (1 - join) * max_f
    }
  }
  predicted <- fleet_catch_derivative(f, numbers, mortality, selectivity, weight)$catch
  list(
    f = f, predicted_catch = predicted,
    capacity = fleet_catch_derivative(max_f, numbers, mortality, selectivity, weight)$catch,
    shortfall = target_catch - predicted
  )
}
