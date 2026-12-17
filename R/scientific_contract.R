# Explicit scientific variants for the first architecture integration slice.
# Configuration is data, supplied at initialization, never an R callback.
check_scientific_contract <- function(contract, parameters, core) {
  required <- c("version", "reproductive_measure", "recruitment_mean", "fixed_process_sd")
  if (!is.list(contract) || !setequal(names(contract), required) || anyDuplicated(names(contract))) stop("scientific_contract: invalid fields")
  if (!identical(contract$version, "0.1.0") || core != "schedule") stop("scientific_contract: requires v0.1.0 and Schedule")
  if (!identical(contract$reproductive_measure, "all_mature_biomass") || !identical(contract$recruitment_mean, "arithmetic")) stop("scientific_contract: unsupported variant")
  sd <- contract$fixed_process_sd
  if (!is.numeric(sd) || length(sd) != 1L || !is.finite(sd) || sd <= 0) stop("scientific_contract.fixed_process_sd: must be positive")
  rows <- parameters[parameters$module_name %in% "Recruitment" & parameters$label %in% "log_sd", ]
  if (nrow(rows) != 1L || !rows$estimation_type %in% "constant" || abs(rows$value - log(sd)) > 1e-12) stop("scientific_contract: process SD must match the fixed native density parameter")
  process <- parameters$label[parameters$module_name %in% "Recruitment"]
  if (!"log_devs" %in% process || "log_r" %in% process) stop("scientific_contract: requires native log_devs")
  invisible(TRUE)
}

# Direct fixed fractions retain exact zero/one values without logit infinities.
empirical_fraction <- function(age, fraction_at_age) {
  if (length(fraction_at_age) != length(age)) stop("Empirical: requires one fraction per age")
  fraction_at_age
}
empirical_fraction_rows <- function(data) {
  tibble::tibble(label = "fraction_at_age", age = get_ages(data), value = 1, estimation_type = "constant")
}
# s sorts after maturity.R and before selectivity.R; selectivity registration is
# placed in its own source file below to respect package collation order.
maturity_forms$Empirical <- fims_form(empirical_fraction, empirical_fraction_rows)

arithmetic_lognormal_lpdf <- function(observed, expected, log_sd,
                                      osa_observed = log(observed[!is.na(observed)])) {
  lognormal_lpdf(observed, log(expected) - exp(2 * log_sd) / 2, log_sd, osa_observed)
}
arithmetic_lognormal_draw <- function(expected, log_sd) {
  lognormal_draw(log(expected) - exp(2 * log_sd) / 2, log_sd)
}
density_functions$dlnorm_mean <- list(
  lpdf = arithmetic_lognormal_lpdf, draw = arithmetic_lognormal_draw,
  distribution = "log_normal_arithmetic_mean", formula = list(expected = "mean", parameters = "sdlog",
    values = function(uncertainty) list(log_sd = log(unlist(uncertainty[["sdlog"]]))))
)
