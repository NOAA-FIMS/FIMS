# Recruitment modules
#
# A recruitment module has 2 parts:
# - a stock-recruit form giving median recruitment from spawning biomass,
#   such as beverton_holt_recruitment(), named in `module_type`. The log
#   deviations have no bias correction, so the curve is the median, not the
#   mean.
# - a recruitment process giving log recruitment in each year from the log of
#   the stock-recruit curve, such as log_devs_recruitment_process(), named by
#   the label of its parameter.

#' Beverton-Holt stock-recruit function, steepness form
#'
#' R = 0.8 R0 h S / (0.2 phi0 R0 (1 - h) + S (h - 0.2))
#'
#' Steepness h is estimated on a logit scale bounded to (0.2, 1):
#' h = 0.2 + 0.8 / (1 + exp(-logit_steep)).
#'
#' @param spawning_biomass Spawning biomass S in the previous year.
#' @param phi_0 Unfished spawning biomass per recruit, from
#'   recruitment_inputs() in the schedule core or
#'   spawning_biomass_per_recruit() in catch-at-age.
#' @param log_rzero Log of unfished recruitment R0.
#' @param logit_steep Steepness on the logit scale described above.
#' @noRd
beverton_holt_recruitment <- function(spawning_biomass, phi_0, log_rzero,
                                      logit_steep) {
  rzero <- exp(log_rzero)
  steepness <- inv_logit(0.2, 1, logit_steep)
  (0.8 * rzero * steepness * spawning_biomass) /
    (0.2 * phi_0 * rzero * (1 - steepness) +
      spawning_biomass * (steepness - 0.2))
}

#' Ricker stock-recruit function, steepness form
#'
#' R = R0 (S / S0) (5 h)^(1.25 (1 - S / S0)), with S0 = phi0 R0 the unfished
#' spawning biomass. So R = R0 at S0 and R = h R0 at 0.2 S0.
#'
#' This is the Ricker curve R = alpha S exp(-beta S) of WHAM, with
#' alpha = (5 h)^1.25 / phi0 and beta = 1.25 log(5 h) / S0.
#'
#' Ricker steepness can be above 1, as recruitment falls at high spawning
#' biomass. So h runs from 0.2 to an upper bound the user sets:
#' h = 0.2 + (steep_max - 0.2) / (1 + exp(-logit_steep)). h > 0.2
#' keeps alpha phi0 > 1, so the curve has a positive R0.
#'
#' @inheritParams beverton_holt_recruitment
#' @param logit_steep Steepness on the logit scale described above.
#' @param steep_max The upper bound of steepness, a constant above 0.2
#'   (check_steep_max()).
#' @noRd
ricker_recruitment <- function(spawning_biomass, phi_0, log_rzero,
                               logit_steep, steep_max) {
  rzero <- exp(log_rzero)
  steepness <- inv_logit(0.2, steep_max, logit_steep)
  relative_biomass <- spawning_biomass / (phi_0 * rzero)
  rzero * relative_biomass *
    exp(1.25 * log(5 * steepness) * (1 - relative_biomass))
}

#' Mean recruitment
#'
#' R = R0 in every year, whatever the spawning biomass, as in WHAM's
#' random-about-mean recruitment. log_rzero is the mean of log recruitment,
#' so R0 is the median of recruitment, not the mean.
#'
#' Spawning biomass and phi0 are arguments because the model gives every
#' stock-recruit form the same inputs.
#'
#' @inheritParams beverton_holt_recruitment
#' @noRd
mean_recruitment <- function(spawning_biomass, phi_0, log_rzero) {
  exp(log_rzero)
}

#' Unfished spawning biomass per recruit (phi0)
#'
#' Survival of 1 recruit through the ages with natural mortality only, with
#' the oldest age as a plus group:
#'   n_1 = 1, n_a = n_(a-1) exp(-M_(a-1)),
#'   n_A = n_(A-1) exp(-M_(A-1)) / (1 - exp(-M_A)).
#' phi0 = sum over ages of n_a * proportion female * proportion mature * weight.
#'
#' Called by catch-at-age (population_dynamics() in R/catch_at_age.R), which
#' spawns at the start of the year with weight as spawning output. The
#' schedule core computes phi0 in recruitment_inputs() (R/step_year.R), from
#' fecundity and survival to spawning.
#'
#' @param mortality_M Natural mortality at age (first model year).
#' @param proportion_female Proportion female at age, or 1 value for all ages.
#' @param proportion_mature Proportion mature at age (first model year).
#' @param weight_at_age Weight at age (first model year).
#' @noRd
spawning_biomass_per_recruit <- function(mortality_M, proportion_female,
                                         proportion_mature, weight_at_age) {
  sum(numbers_per_recruit(mortality_M) * proportion_female *
    proportion_mature * weight_at_age)
}

#' Unfished numbers at age per recruit
#'
#' Survival to each age from natural mortality alone. The plus group holds
#' all older ages, the sum of a geometric series, so its survival is divided
#' by 1 - exp(-M) at the oldest age.
#'
#' @param mortality_M Natural mortality at age, 1 value per age.
#' @return Numbers at age per recruit.
#' @noRd
numbers_per_recruit <- function(mortality_M) {
  # RTMB: lets c(1, value) keep AD values that depend on parameters.
  "c" <- RTMB::ADoverload("c")
  n_ages <- length(mortality_M)
  survival_to_age <- c(1, exp(-cumsum(mortality_M[-n_ages])))
  survival_to_age[n_ages] <- survival_to_age[n_ages] /
    (1 - exp(-mortality_M[n_ages]))
  survival_to_age
}

# Recruitment processes
#
# A process gives log recruitment in a year from that year's value of its
# parameter (`process_value`) and the log of median recruitment from the
# stock-recruit curve, R_hat. The mean of the process density is 0 for
# deviations, unless add_process() wrote expected_mean rows, and log R_hat
# for log recruitment (the `process_mean` of log_r in recruitment_declaration
# below).

#' Recruitment process: log deviations from the stock-recruit curve
#'
#' `log R_y = log R_hat_y + log_devs_y`, with `log_devs_y ~ Normal(0, sd)`,
#' where R_hat_y is median recruitment from the stock-recruit curve.
#'
#' @param log_expected_recruitment Log of median recruitment from the
#'   stock-recruit curve, log R_hat_y.
#' @param process_value The log deviation for the same year.
#' @noRd
log_devs_recruitment_process <- function(log_expected_recruitment,
                                         process_value) {
  log_expected_recruitment + process_value
}

#' Recruitment process: log recruitment as the parameter
#'
#' `log R_y = log_r_y`, with `log_r_y ~ Normal(log R_hat_y, sd)`.
#' `log_expected_recruitment` is not used here, because log R_hat_y enters as
#' the mean of the process density.
#'
#' @inheritParams log_devs_recruitment_process
#' @param process_value Log recruitment for the same year.
#' @noRd
log_r_recruitment_process <- function(log_expected_recruitment,
                                      process_value) {
  process_value
}

# Forms, by the `module_type` in the parameter tibble: each stock-recruit
# function, its default parameter rows and their rules (see R/forms.R). The
# inputs are spawning biomass and phi_0, not age, and each form returns 1
# value. Every form has log_rzero, because the unfished numbers at age start
# from R0. The stock-recruit parameters are read as 1 value for all years.
recruitment_forms <- list(
  # R0 of 1e6, estimated, and steepness of 0.75, constant.
  BevertonHolt = fims_form(
    evaluate = beverton_holt_recruitment,
    parameters = function(data) {
      tibble::tibble(
        label = c("log_rzero", "logit_steep"),
        value = c(log(1e+06), -log(1.0 - 0.75) + log(0.75 - 0.2)),
        estimation_type = c("fixed_effects", "constant")
      )
    },
    inputs = c("spawning_biomass", "phi_0"),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category,
      "log_rzero", NA, "no", FALSE,
      "logit_steep", NA, "no", FALSE
    )
  ),
  # R0 of 1e6, estimated, and steepness of 0.75 between 0.2 and 5, constant.
  # steep_max is the upper bound of steepness, a constant the user sets
  # (check_steep_max()).
  Ricker = fims_form(
    evaluate = ricker_recruitment,
    parameters = function(data) {
      tibble::tibble(
        label = c("log_rzero", "logit_steep", "steep_max"),
        value = c(log(1e+06), logit(0.2, 5, 0.75), 5),
        estimation_type = c("fixed_effects", "constant", "constant")
      )
    },
    inputs = c("spawning_biomass", "phi_0"),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category,
      "log_rzero", NA, "no", FALSE,
      "logit_steep", NA, "no", FALSE,
      "steep_max", NA, "no", FALSE
    )
  ),
  # R0 of 1e6, estimated.
  Mean = fims_form(
    evaluate = mean_recruitment,
    parameters = function(data) {
      tibble::tibble(
        label = "log_rzero",
        value = log(1e+06),
        estimation_type = "fixed_effects"
      )
    },
    inputs = c("spawning_biomass", "phi_0"),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category,
      "log_rzero", NA, "no", FALSE
    )
  )
)

# Recruitment processes, by the label of the parameter that holds 1 value
# per year.
recruitment_process_functions <- list(
  log_devs = log_devs_recruitment_process,
  log_r = log_r_recruitment_process
)

# The rules of the Recruitment labels that are not labels of a form. The
# columns are described in "Module declarations" in R/modules.R. The
# stock-recruit forms' rules sit with each form.
# - log_devs: log deviations from the stock-recruit curve, with mean 0 or
#   the expected_mean rows add_process() writes. Their years follow the
#   initial numbers (check_parameter_years()).
# - log_r: log recruitment, with the log of the stock-recruit curve as its
#   mean, from the 2nd model year. The curve reads the spawning biomass of
#   the year before, which the first year does not have.
# - recruitment_lag: the years from spawning to the recruitment it gives. 1
#   when not given, as in the catch-at-age model.
recruitment_declaration <- list(
  forms = "recruitment_forms",
  owner = "population",
  required = TRUE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~schedule_only, ~is_input,
    ~process_mean, ~process_structures,
    "log_devs", NA, NA, FALSE, FALSE, FALSE, NA, NA,
    "log_r", NA, "after_first", FALSE, FALSE, FALSE,
    "log_expected_recruitment", NA,
    "recruitment_lag", NA, NA, FALSE, TRUE, TRUE, NA, NA
  )
)
