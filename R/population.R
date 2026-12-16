# Population
#
# The Population module type has no forms. Its parameter is the proportion
# female, and with axes the share of recruits in each category. The model
# reads them in population_biology() (R/catch_at_age.R) and
# schedule_biology() (R/step_year.R). Natural mortality and the initial
# numbers at age are modules of the population (R/natural_mortality.R and
# R/initial_numbers.R).

# The rules of the Population labels. The columns are described in "Module
# declarations" in R/modules.R.
# - proportion_female: read by age only, or 1 row with no age for every age.
# - recruitment_proportion: the share of recruits in each category, written
#   by add_recruitment_split().
# - spawning_fraction: the fraction of the year at which spawning output is
#   read, 1 value or 1 per year. 0 when not given, as in the catch-at-age
#   model.
population_declaration <- list(
  forms = NULL,
  owner = NULL,
  required = TRUE,
  by_year = TRUE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~schedule_only, ~is_input,
    "proportion_female", "each_or_all", "no", TRUE, FALSE, FALSE,
    "recruitment_proportion", NA, NA, TRUE, TRUE, FALSE,
    "spawning_fraction", NA, NA, FALSE, TRUE, TRUE
  )
)

#' Stop on Population rows for a parameter of a module of the population
#'
#' Natural mortality and the initial numbers at age are modules of the
#' population. A Population log_M or log_init_naa row, or a process or prior
#' on one, would otherwise be read as an unknown Population parameter.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_population_module_rows <- function(parameters) {
  parameters <- add_process_columns(parameters)
  # Each label, its module and the call that writes its rows.
  moved_labels <- tibble::tribble(
    ~label, ~module_name, ~setup_call,
    "log_M", "NaturalMortality", "setup_default_NaturalMortality(data)",
    "log_init_naa", "InitialNumbers",
    "setup_default_InitialNumbers(data, \"Free\")"
  )
  is_population <- parameters[["module_name"]] %in% "Population"
  for (i in seq_len(nrow(moved_labels))) {
    label <- moved_labels[["label"]][i]
    if (!any(is_population & (parameters[["label"]] %in% label |
      parameters[["target_label"]] %in% label))) {
      next
    }
    module_name <- moved_labels[["module_name"]][i]
    cli::cli_abort(c(
      "x" = "{.var parameters} has {.val {label}} rows with {.var module_name}
      {.val Population}.",
      "i" = "{.val {label}} is a parameter of the {module_name} module. Use
      {.code module_name = \"{module_name}\"} for its rows and for any process
      or prior on it.",
      "i" = "Replace the Population rows with
      {.code {moved_labels[['setup_call']][i]}}.",
      "i" = "Find the rows with {.code dplyr::filter(parameters, module_name
      == \"Population\", label == \"{label}\")}."
    ))
  }
  invisible(TRUE)
}
