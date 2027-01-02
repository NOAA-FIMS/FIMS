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
#' Steepness h is between 0.2 and 1, estimated on the logit scale with those
#' bounds.
#'
#' @param spawning_biomass Spawning biomass S in the previous year.
#' @param phi_0 Unfished spawning biomass per recruit, from
#'   recruitment_inputs() (R/core_schedule_step_year.R).
#' @param R0 Unfished recruitment, estimated on the log scale.
#' @param steepness Steepness h.
#' @noRd
beverton_holt_recruitment <- function(spawning_biomass, phi_0, R0,
                                      steepness) {
  (0.8 * R0 * steepness * spawning_biomass) /
    (0.2 * phi_0 * R0 * (1 - steepness) +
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
#' biomass. So h runs from 0.2 to an upper bound the user sets, steep_max,
#' and is estimated on the logit scale with those bounds. h > 0.2 keeps
#' alpha phi0 > 1, so the curve has a positive R0.
#'
#' @inheritParams beverton_holt_recruitment
#' @param steepness Steepness h.
#' @param steep_max The upper bound of steepness, a constant above 0.2
#'   (check_steep_max()). The model reads it as the bound of steepness
#'   (natural_parameters()), so the curve does not use it.
#' @noRd
ricker_recruitment <- function(spawning_biomass, phi_0, R0, steepness,
                               steep_max) {
  relative_biomass <- spawning_biomass / (phi_0 * R0)
  R0 * relative_biomass *
    exp(1.25 * log(5 * steepness) * (1 - relative_biomass))
}

#' Mean recruitment
#'
#' R = R0 in every year, whatever the spawning biomass, as in WHAM's
#' random-about-mean recruitment. log(R0) is the mean of log recruitment,
#' so R0 is the median of recruitment, not the mean.
#'
#' Spawning biomass and phi0 are arguments because the model gives every
#' stock-recruit form the same inputs.
#'
#' @inheritParams beverton_holt_recruitment
#' @noRd
mean_recruitment <- function(spawning_biomass, phi_0, R0) {
  R0
}

# Recruitment at equilibrium
#
# At equilibrium each recruit gives phi spawning output, so spawning output
# is S = R phi and the curve gives R = f(R phi). Each function below solves
# this for R in closed form. Reference points with recruitment from the
# curve read them (R/core_reference_points.R). A result of 0 or less means
# no stock persists at that phi.

#' Beverton-Holt recruitment at equilibrium
#'
#' R = R0 (0.8 h phi - 0.2 phi0 (1 - h)) / (phi (h - 0.2)), from R = f(R phi)
#' with f the curve of beverton_holt_recruitment(). It is R0 at phi = phi0,
#' and 0 at phi / phi0 = (1 - h) / (4 h), below which no stock persists.
#'
#' @inheritParams beverton_holt_recruitment
#' @param spawning_per_recruit Spawning output per recruit, phi.
#' @noRd
beverton_holt_equilibrium <- function(spawning_per_recruit, phi_0, R0,
                                      steepness) {
  R0 * (0.8 * steepness * spawning_per_recruit -
    0.2 * phi_0 * (1 - steepness)) /
    (spawning_per_recruit * (steepness - 0.2))
}

#' Ricker recruitment at equilibrium
#'
#' R = (phi0 R0 / phi) (1 - log(phi0 / phi) / (1.25 log(5 h))), from
#' R = f(R phi) with f the curve of ricker_recruitment(). It is R0 at
#' phi = phi0, and 0 at phi / phi0 = (5 h)^-1.25, below which no stock
#' persists.
#'
#' @inheritParams ricker_recruitment
#' @param spawning_per_recruit Spawning output per recruit, phi.
#' @noRd
ricker_equilibrium <- function(spawning_per_recruit, phi_0, R0, steepness,
                               steep_max) {
  (phi_0 * R0 / spawning_per_recruit) *
    (1 - log(phi_0 / spawning_per_recruit) / (1.25 * log(5 * steepness)))
}

#' Mean recruitment at equilibrium
#'
#' R0 at every phi, as the curve does not read spawning output.
#'
#' @inheritParams mean_recruitment
#' @param spawning_per_recruit Spawning output per recruit, phi.
#' @noRd
mean_equilibrium <- function(spawning_per_recruit, phi_0, R0) {
  R0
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
# function, its default parameter rows, their rules, and its recruitment at
# equilibrium, which reference points read (see R/core_forms.R). The inputs
# are spawning biomass and phi_0, not age, and each form returns 1 value.
# Every form has R0, as the unfished numbers at age start from R0, and its
# stock-recruit parameters are read as 1 value for all years.
recruitment_forms <- list(
  # R0 of 1e6, estimated, and steepness of 0.75, constant.
  BevertonHolt = fims_form(
    evaluate = beverton_holt_recruitment,
    equilibrium = beverton_holt_equilibrium,
    parameters = function(data) {
      tibble::tibble(
        label = c("R0", "steepness"),
        value = c(1e+06, 0.75),
        estimation_type = c("fixed_effects", "constant")
      )
    },
    inputs = c("spawning_biomass", "phi_0"),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "R0", NA, "no", FALSE, "log", 0, Inf,
      "steepness", NA, "no", FALSE, "logit", 0.2, 1
    )
  ),
  # R0 of 1e6, estimated, and steepness of 0.75 between 0.2 and 5, constant.
  # steep_max is the upper bound of steepness, a constant the user sets
  # (check_steep_max()). The rules name it as the upper bound of steepness.
  Ricker = fims_form(
    evaluate = ricker_recruitment,
    equilibrium = ricker_equilibrium,
    parameters = function(data) {
      tibble::tibble(
        label = c("R0", "steepness", "steep_max"),
        value = c(1e+06, 0.75, 5),
        estimation_type = c("fixed_effects", "constant", "constant")
      )
    },
    inputs = c("spawning_biomass", "phi_0"),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "R0", NA, "no", FALSE, "log", 0, Inf,
      "steepness", NA, "no", FALSE, "logit", 0.2, list("steep_max"),
      "steep_max", NA, "no", FALSE, "identity", -Inf, Inf
    )
  ),
  # R0 of 1e6, estimated.
  Mean = fims_form(
    evaluate = mean_recruitment,
    equilibrium = mean_equilibrium,
    parameters = function(data) {
      tibble::tibble(
        label = "R0",
        value = 1e+06,
        estimation_type = "fixed_effects"
      )
    },
    inputs = c("spawning_biomass", "phi_0"),
    rules = tibble::tribble(
      ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower,
      ~upper,
      "R0", NA, "no", FALSE, "log", 0, Inf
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
# columns are described in "Module declarations" in R/module_registry.R. The
# stock-recruit forms' rules sit with each form.
# - log_devs: log deviations from the stock-recruit curve, with mean 0 or
#   the expected_mean rows add_process() writes. Their years follow the
#   initial numbers (check_parameter_years()).
# - log_r: log recruitment, with the log of the stock-recruit curve as its
#   mean, from the 2nd model year. The curve reads the spawning biomass of
#   the year before, which the first year does not have. Its process is iid
#   or AR1 by year (add_log_r_rows()).
# - sd: the sd of the recruitment process, estimated on the log scale.
# - recruitment_lag: the years from spawning to the recruitment it gives. 1
#   when not given.
recruitment_declaration <- list(
  forms = "recruitment_forms",
  owner = "population",
  required = TRUE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower, ~upper,
    ~is_input, ~process_mean, ~process_structures,
    "log_devs", NA, NA, FALSE, "identity", -Inf, Inf, FALSE, NA, NA,
    "log_r", NA, "after_first", FALSE, "identity", -Inf, Inf, FALSE,
    "log_expected_recruitment", c("iid", "ar1"),
    "sd", NA, NA, FALSE, "log", 0, Inf, FALSE, NA, NA,
    "recruitment_lag", NA, NA, FALSE, "identity", -Inf, Inf, TRUE, NA, NA
  )
)

#' Write the rows of log recruitment for its process
#'
#' log_r is log recruitment by year as a random effect, normal around the log
#' of the stock-recruit curve. The default log_devs write the same model as
#' deviations: log R = log R_hat + log_devs, with log_devs normal around 0.
#' So the process on log_r replaces every log_devs row and the default
#' recruitment process row, the sd row with no target_label. Values of
#' log_devs are dropped. The process keeps the sd of the default row when
#' add_process() is given no `sd` (`keeps_sd`), as log_devs and log_r share 1
#' recruitment sd. It writes 1 log_r row per model year from the 2nd, with
#' value NA. log_r rows already in the tibble are kept. A prior on a removed
#' row stops, as it would have no target.
#'
#' With Equilibrium initial numbers, the log_devs up to the first model year
#' are the deviations of the cohorts in the first-year numbers at age. log_r
#' cannot give them, because the curve reads the spawning biomass of the year
#' before, and the model has none before the first year. They are removed
#' with a message. Every cohort deviation is then 0, so the first year starts
#' at the unfished age structure.
#'
#' The process is iid or AR1 by year (its `process_structures` in
#' recruitment_declaration). Its mean is the curve, so it has no
#' expected_mean row.
#'
#' @inheritParams add_process
#' @param formula_terms The output of parse_process_formula().
#' @param keeps_sd TRUE when the process takes the sd of the default
#'   recruitment sd row, for the message.
#' @return The parameter tibble with the rows replaced.
#' @noRd
add_log_r_rows <- function(parameters, formula_terms, data,
                           keeps_sd = FALSE) {
  parameters <- add_process_columns(parameters)
  random_term <- formula_terms[["random"]]
  if (isTRUE(random_term[["structure"]] == "rw")) {
    cli::cli_abort(c(
      "x" = "A random walk on {.val log_r} is not implemented.",
      "i" = "A random walk has no mean, so recruitment would not follow the
      stock-recruit curve.",
      "i" = "Use {.code log_r ~ (1 | year)} or {.code log_r ~ ar1(1 | year)}."
    ))
  }
  structures <- declared_rules() |>
    dplyr::filter(
      .data[["module_name"]] == "Recruitment",
      .data[["label"]] == "log_r"
    ) |>
    dplyr::pull("process_structures") |>
    unlist()
  is_by_year <- isTRUE(random_term[["structure"]] %in% structures) &&
    identical(formula_terms[["random_variables"]], "year")
  if (!is_by_year || !identical(formula_terms[["fixed"]], 1)) {
    cli::cli_abort(c(
      "x" = "The process on {.val log_r} is not {.code (1 | year)} or
      {.code ar1(1 | year)}.",
      "i" = "Use {.code log_r ~ (1 | year)} or {.code log_r ~ ar1(1 | year)}."
    ))
  }
  is_recruitment <- parameters[["module_name"]] %in% "Recruitment"
  is_log_devs <- is_recruitment &
    (parameters[["label"]] %in% "log_devs" |
      parameters[["target_label"]] %in% "log_devs")
  is_default_process <- is_recruitment &
    parameters[["label"]] %in% "sd" & is.na(parameters[["target_label"]])
  is_removed <- is_log_devs | is_default_process
  # A prior names its target by the natural or working flat label, such as
  # sd or log_sd for the default recruitment process row (add_priors()).
  removed_rows <- parameters[is_removed, ]
  removed_labels <- c(
    flat_label(removed_rows),
    flat_label(dplyr::mutate(removed_rows, label = working_label(removed_rows)))
  )
  prior_targets <- unique(parameters[["target_label"]][
    is_recruitment & parameters[["distribution_type"]] %in% "prior" &
      parameters[["target_label"]] %in% removed_labels
  ])
  if (length(prior_targets) > 0) {
    cli::cli_abort(c(
      "x" = "The prior on Recruitment {.val {prior_targets}} would have no
      target, as the process on {.val log_r} removes the {.val log_devs} rows
      and the default recruitment {.val sd} row.",
      "i" = "Remove the prior, and add it after {.fn add_process}, on the sd
      of the process, as {.code add_priors(log(log_r_sd) ~ normal(...),
      module_name = \"Recruitment\")}."
    ))
  }
  has_log_r <- any(is_recruitment & parameters[["label"]] %in% "log_r")
  if (!has_log_r && is.null(data)) {
    cli::cli_abort(c(
      "x" = "There are no {.val log_r} rows, and {.arg data} is not given.",
      "i" = "Give the FIMSFrame as {.arg data}, so the process writes 1 row
      per model year from the 2nd."
    ))
  }
  # Without data, the model years are those of the other rows by year.
  start_year <- if (is.null(data)) {
    min(all_years(parameters))
  } else {
    get_start_year(data)
  }
  n_cohort_rows <- sum(
    is_recruitment & parameters[["label"]] %in% "log_devs" &
      parameters[["timing"]] <= start_year,
    na.rm = TRUE
  )
  cohort_message <- if (n_cohort_rows > 0) {
    c(
      "i" = "Removed the {n_cohort_rows} {.val log_devs} row{?s} up to the
      first model year, the recruitment deviations of the cohorts in the
      first-year numbers at age.",
      "i" = "With {.val log_r}, every cohort deviation is 0, so the first
      year starts at the unfished age structure.",
      "i" = "To estimate the first-year numbers at age, use
      {.code setup_default_parameters(data, initial_numbers = \"Free\")}."
    )
  }
  sd_message <- if (any(is_default_process) && keeps_sd) {
    c("i" = "Removed the default recruitment {.val sd} row. The process
    on {.val log_r} keeps its sd and estimation type.")
  } else if (any(is_default_process)) {
    c("i" = "Removed the default recruitment {.val sd} row. The sd of
    the process on {.val log_r} comes from {.arg sd}.")
  }
  if (length(c(cohort_message, sd_message)) > 0) {
    cli::cli_inform(c(cohort_message, sd_message))
  }
  parameters <- parameters[!is_removed, ]
  if (has_log_r) {
    return(parameters)
  }
  years <- (get_start_year(data):get_end_year(data))[-1]
  log_r_rows <- setup_default_parameters_template(
    n_parameters = length(years)
  ) |>
    dplyr::mutate(
      module_name = "Recruitment",
      module_type = module_type(parameters, "Recruitment")[1],
      label = "log_r",
      timing = years,
      value = NA_real_,
      # As for survival deviations: the process makes every row of an
      # all-constant target estimated (write_process()).
      estimation_type = "constant"
    )
  dplyr::bind_rows(parameters, log_r_rows)
}
