# SS 3.30.26 restricted biology/equilibrium adapter. Source biology.R,
# population.R, and fims-parity.R (for the numeric comparison helper) first.
ss_parity_predict <- function(spec) {
  result <- list()
  products <- vector("list", 2)
  for (sex in 1:2) {
    p <- spec$biology[[sex]]
    context <- biology_context(spec$ages, spec$length_edges, spawning_fraction = 0)
    beginning <- biology_products(context, p)
    context$spawning_fraction <- .5
    middle <- biology_products(context, p)
    prefix <- paste0("sex", sex, "_")
    add <- function(name, value) {
      result[[paste0(prefix, name)]] <<- as.vector(value)
    }
    add("length_begin", beginning$mean_length)
    add("length_mid", middle$mean_length)
    add("sd_begin", beginning$sd_length)
    add("sd_mid", middle$sd_length)
    add("weight_begin", beginning$mean_weight)
    add("weight_mid", middle$mean_weight)
    add("alk_begin", beginning$probability_length)
    add("alk_mid", middle$probability_length)
    # Each sex's R0 is its fraction of total recruitment, unlike SR function R0.
    context$spawning_fraction <- 0
    eq <- population_unfished(
      context, beginning, spec$m[sex],
      spec$r0 * spec$sex_fraction[sex]
    )
    add("virgin_numbers", eq$numbers)
    products[[sex]] <- beginning
  }
  female <- products[[1]]
  # SS First_Mature_Age suppresses spawning below this age even though its
  # displayed length-integrated maturity fraction can be nonzero there.
  female$reproductive_output <- female$reproductive_output *
    as.numeric(spec$ages >= spec$first_mature_age)
  context <- biology_context(spec$ages, spec$length_edges, 0)
  eq <- population_unfished(context, female, spec$m[1], spec$r0 * spec$sex_fraction[1])
  result$female_maturity <- female$mature_fraction
  result$female_reproductive_output <- female$reproductive_output
  result$weight_at_length <- biology_weight(
    context$length_centers,
    spec$biology[[1]]$weight_alpha,
    spec$biology[[1]]$weight_beta
  )
  result$maturity_at_length <- biology_maturity(
    context$length_centers,
    spec$biology[[1]]$maturity_l50,
    spec$biology[[1]]$maturity_slope
  )
  result$fecundity_at_length <- spec$biology[[1]]$fecundity_per_weight * result$weight_at_length
  result$b0 <- eq$b0
  # SS reports SPR per total recruit, not per female recruit.
  result$spr0 <- eq$b0 / spec$r0
  # Conditional SR comparison uses the SS-reported spawning inputs. It is not
  # a reconstruction of the SS fished trajectory, recruitment lag, or bias.
  result$expected_recruitment <- population_recruitment_bh(
    spec$recruitment_spawning + spec$ss_spawning_offset,
    list(b0 = eq$b0, r0 = spec$r0), spec$steepness
  )
  result
}

ss_parity_comparison <- function(actual, expected) {
  # SS Report.sso prints ~6 significant digits, unlike full-precision FIMS.
  fims_parity_comparison(actual, expected, atol = 1e-6, rtol = 5e-6)
}

# ADMB 13.2 cumd_norm approximation, explicitly selected only for SS numerical
# compatibility. Coefficients/formula: admb-13.2/src/linad99/vcumdist.cpp.
ss_cumd_norm <- function(x) {
  previous_config <- RTMB::TapeConfig(comparison = "tape")
  on.exit(do.call(RTMB::TapeConfig, as.list(previous_config)), add = TRUE)
  positive <- x >= 0
  u <- 1 / (1 + .2316419 * abs(x))
  polynomial <- ((((1.330274429 * u - 1.821255978) * u + 1.781477937) * u -
    .356563782) * u + .319381530) * u
  tail <- .3989422804 * exp(-.5 * x * x) * polynomial
  positive * (1 - tail) + (1 - positive) * tail
}
