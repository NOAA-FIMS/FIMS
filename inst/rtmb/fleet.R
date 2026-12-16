# Annual single-fleet kernels. Full retention; all fishing deaths are landed.
fleet_selectivity_logistic <- function(age, a50, slope) {
  1 / (1 + exp(-slope * (age - a50)))
}

fleet_annual <- function(numbers, natural_mortality, fishing_mortality,
                         selectivity, weight, survey_fraction, q) {
  n_age <- length(numbers)
  if (length(fishing_mortality) != 1L || length(q) != 1L) {
    stop("fishing_mortality and q must be scalars")
  }
  if (length(selectivity) != n_age || length(weight) != n_age) {
    stop("selectivity and weight must match numbers at age")
  }
  m <- population_mortality_at_age(natural_mortality, n_age)
  f <- fishing_mortality * selectivity
  z <- m + f
  # Baranov catch equation. This slice requires M > 0 at every age.
  exposure <- RTMB::pexp(z, rate = 1) / z
  catch_numbers <- numbers * f * exposure
  natural_deaths <- numbers * m * exposure
  list(
    total_mortality = z,
    catch_numbers = catch_numbers,
    catch_biomass = sum(catch_numbers * weight),
    natural_deaths = natural_deaths,
    survivors = numbers * exp(-z),
    index = q * sum(numbers * exp(-z * survey_fraction) * selectivity * weight)
  )
}
