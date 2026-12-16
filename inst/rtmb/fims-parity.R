# Restricted legacy-FIMS input/output adapter around the shared module engine.
# Numeric comparison helpers below can also be sourced independently.
fims_parity_specs <- function(ages, n_years) {
  common <- list(
    ages = ages, weight = .01 * ages^2, r0 = 1000, steepness = .75,
    proportion_female = .5, maturity_a50 = 4, maturity_slope = .8,
    selectivity_a50 = 3, selectivity_slope = 1, q = .01,
    survey_f = exp(-200), n_years = n_years
  )
  make <- function(m, f) {
    c(common, list(m = m, f = f))
  }
  list(
    unfished_constant_m = make(rep(.2, length(ages)), rep(exp(-200), n_years)),
    fished_constant_m = make(
      rep(.2, length(ages)),
      rep(c(.1, .2, .3), length.out = n_years)
    ),
    fished_age_specific_m = make(
      seq(.1, .3, length.out = length(ages)),
      rep(c(.1, .2, .3), length.out = n_years)
    )
  )
}

rtmb_fims_model <- function(spec, validate = TRUE) {
  if (spec$survey_f > 1e-50) stop("FIMS fixture adapter requires negligible survey F")
  maturity <- biology_maturity(spec$ages, spec$maturity_a50, spec$maturity_slope)
  groups <- list(
    female = rtmb_group(rtmb_biology_empirical(spec$weight, maturity), spec$m),
    male = rtmb_group(rtmb_biology_empirical(spec$weight, maturity, reproductive = FALSE), spec$m)
  )
  rtmb_population_model(biology_context(spec$ages, 0:10, 0), seq_len(spec$n_years), groups,
    rtmb_recruitment_bh(
      spec$r0, spec$steepness,
      c(female = spec$proportion_female, male = 1 - spec$proportion_female)
    ),
    rtmb_fleet(rtmb_selectivity("age_logistic", spec$selectivity_a50, spec$selectivity_slope),
      spec$f,
      q = spec$q
    ), rtmb_timing("previous_year", 0, 0, 0),
    units = list(
      length = "unused empirical grid", weight = "FIMS weight units",
      abundance = "FIMS abundance units", reproductive_output = "FIMS spawning biomass units"
    ),
    validate = validate
  )
}

fims_parity_predict <- function(spec) {
  # The secondary fleet's exp(-200) F is below floating-point resolution when
  # added to positive M in these fixtures. No effective second fleet is modeled.
  prediction <- rtmb_population(rtmb_fims_model(spec, validate = FALSE))
  sum_groups <- function(name) prediction[[name]][, , 1] + prediction[[name]][, , 2]
  flatten <- function(x) as.vector(t(x))
  final_numbers <- rowSums(prediction$next_numbers)
  equilibrium_numbers <- prediction$equilibrium$groups$female$numbers +
    prediction$equilibrium$groups$male$numbers
  products <- prediction$products$female$spawning
  terminal_spawning <- sum(prediction$next_numbers[, "female"] * products$reproductive_output)
  list(
    numbers_at_age = c(flatten(sum_groups("numbers_begin")), unname(final_numbers)),
    unfished_numbers_at_age = rep(equilibrium_numbers, spec$n_years + 1L),
    spawning_biomass = c(prediction$spawning, terminal_spawning),
    unfished_spawning_biomass = rep(prediction$equilibrium$b0, spec$n_years + 1L),
    proportion_mature_at_age = rep(products$mature_fraction, spec$n_years + 1L),
    weight_at_age = products$mean_weight,
    catch_numbers_at_age = flatten(sum_groups("catch_numbers_at_age")),
    catch_weight_at_age = flatten(sum_groups("catch_weight_at_age")),
    catch_weight = prediction$catch_weight, index_weight = prediction$index,
    mortality_Z = flatten(prediction$total_mortality_at_age[, , 1]),
    recruitment = c(spec$r0, prediction$recruitment)
  )
}

fims_parity_comparison <- function(actual, expected, atol = 1e-9, rtol = 1e-10) {
  if (!identical(names(actual), names(expected))) stop("comparison fields differ")
  do.call(rbind, lapply(names(expected), function(name) {
    a <- actual[[name]]
    b <- expected[[name]]
    if (length(a) != length(b)) stop("comparison lengths differ: ", name)
    error <- abs(a - b)
    data.frame(
      quantity = name, max_abs_error = max(error),
      max_scaled_error = max(error / (atol + rtol * abs(b))),
      pass = all(is.finite(a)) && all(error <= atol + rtol * abs(b))
    )
  }))
}
