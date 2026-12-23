# Population
#
# The Population module type has no forms. Its parameters are the
# proportion female, the share of recruits in each category, and the
# survival deviations. The model reads them in
# population_biology() and population_dynamics() (R/catch_at_age.R), and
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
# - log_survival_devs: the log deviation of survival into each age above the
#   youngest, from the 2nd model year (add_survival_deviation_rows()). Their
#   process has mean 0 and no expected_mean row, as recruitment log_devs
#   have, because a mean survival deviation would be confounded with natural
#   mortality. It is iid by age and year ((1 | age:year)), an AR1 process
#   across the ages of each year (ar1(0 + age | year)) or the 2D AR1
#   (ar1(ar1(0 + age | year))).
population_declaration <- list(
  forms = NULL,
  owner = NULL,
  required = TRUE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~schedule_only, ~is_input,
    ~process_mean, ~process_structures,
    "proportion_female", "each_or_all", "no", TRUE, FALSE, FALSE, NA, NA,
    "recruitment_proportion", NA, NA, TRUE, TRUE, FALSE, NA, NA,
    "spawning_fraction", NA, NA, FALSE, TRUE, TRUE, NA, NA,
    "log_survival_devs", "each_after_first", "after_first", FALSE, FALSE,
    FALSE, "zero", c("iid", "ar1_age", "ar1_age_year")
  )
)

#' Write the rows of survival deviations for their process
#'
#' Survival deviations let the survival of a cohort from 1 year to the next
#' differ from exp(-Z): numbers at age a in year y are N(a - 1, y - 1) *
#' exp(-Z(a - 1, y - 1)) * exp(log_survival_devs(a, y)), and the plus group
#' adds its own survivors before the deviation. setup_default_parameters()
#' writes no rows, so the first process on them writes 1 row per year from
#' the 2nd model year and per age above the youngest, plus group included,
#' each 0. The first year's numbers come from the initial numbers and the
#' youngest age from recruitment. Each row has `NA` on every axis, so every
#' category has the same deviation. Rows already in the tibble are kept, and
#' check_survival_deviation_rows() checks them as initialize_fims() does.
#'
#' The process is iid by age and year, an AR1 process across the ages of
#' each year, or the 2D AR1 by age and year (its `process_structures` in
#' population_declaration). It has mean 0 and no bias correction, so a
#' deviation of 0 is the median survival, as for recruitment log_devs.
#'
#' @inheritParams add_process
#' @param formula_terms The output of parse_process_formula().
#' @return The parameter tibble with the rows added.
#' @noRd
add_survival_deviation_rows <- function(parameters, formula_terms, data) {
  random_term <- formula_terms[["random"]]
  structures <- declared_rules() |>
    dplyr::filter(
      .data[["module_name"]] == "Population",
      .data[["label"]] == "log_survival_devs"
    ) |>
    dplyr::pull("process_structures") |>
    unlist()
  is_by_age_and_year <- isTRUE(random_term[["structure"]] %in% structures) &&
    setequal(formula_terms[["random_variables"]], c("age", "year"))
  if (!is_by_age_and_year || !identical(formula_terms[["fixed"]], 1)) {
    cli::cli_abort(c(
      "x" = "The process on {.val log_survival_devs} is not
      {.code (1 | age:year)}, {.code ar1(0 + age | year)} or
      {.code ar1(ar1(0 + age | year))}.",
      "i" = "Survival deviations are a process by age and year with mean 0,
      such as {.code log_survival_devs ~ (1 | age:year)}."
    ))
  }
  is_deviation_row <- parameters[["module_name"]] %in% "Population" &
    parameters[["label"]] %in% "log_survival_devs"
  if (any(is_deviation_row)) {
    check_survival_deviation_rows(parameters)
    return(parameters)
  }
  if (is.null(data)) {
    cli::cli_abort(c(
      "x" = "There are no {.val log_survival_devs} rows, and {.arg data} is
      not given.",
      "i" = "Give the FIMSFrame as {.arg data}, so the process writes 1 row
      per model year from the 2nd and per age above the youngest."
    ))
  }
  years <- get_start_year(data):get_end_year(data)
  rows <- expand.grid(age = get_ages(data)[-1], timing = years[-1])
  deviation_rows <- setup_default_parameters_template(
    n_parameters = nrow(rows)
  ) |>
    dplyr::mutate(
      module_name = "Population",
      label = "log_survival_devs",
      timing = rows[["timing"]],
      age = rows[["age"]],
      value = 0,
      estimation_type = "constant"
    )
  dplyr::bind_rows(parameters, deviation_rows)
}

#' Stop on survival deviations with another process, a mean or a level
#'
#' add_process() writes the process of survival deviations. A saved or
#' edited table with another `re_structure`, such as a random walk, an
#' expected_mean row, or a deviation row with an axis level or a map_group
#' would fit another process with no error.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_survival_deviation_rows <- function(parameters) {
  parameters <- add_process_columns(parameters)
  is_population <- parameters[["module_name"]] %in% "Population"
  is_deviation <- is_population &
    parameters[["label"]] %in% "log_survival_devs"
  # A deviation row with an axis level gives its category deviations of its
  # own, and add_process() would write a process by level for it. A process
  # row with a level, such as a log_sd for females, would be read as the
  # value of every category. A map_group would make the process a shared
  # process, with an estimated mean (write_deviation_process()).
  rows <- parameters[is_deviation | (is_population &
    parameters[["target_label"]] %in% "log_survival_devs"), ]
  level_columns <- Filter(
    function(column) any(!is.na(rows[[column]])),
    c("map_group", setdiff(names(rows), partition_reserved_names))
  )
  if (length(level_columns) > 0) {
    cli::cli_abort(c(
      "x" = "The {.val log_survival_devs} rows, or the rows of their
      process, have values in {.var {level_columns}}.",
      "i" = "Survival deviations are 1 value per year and age, the same in
      every category, with 1 process, so these rows need {.code NA} in
      {.var {level_columns}}."
    ))
  }
  structures <- setdiff(parameters[["re_structure"]][is_deviation], NA)
  has_mean <- any(is_population &
    parameters[["target_label"]] %in% "log_survival_devs" &
    parameters[["label"]] %in% "expected_mean")
  supported <- declared_rules() |>
    dplyr::filter(
      .data[["module_name"]] == "Population",
      .data[["label"]] == "log_survival_devs"
    ) |>
    dplyr::pull("process_structures") |>
    unlist()
  is_supported <- structures %in% supported
  if (all(is_supported) && !has_mean) {
    return(invisible(TRUE))
  }
  found <- c(
    if (!all(is_supported)) {
      cli::format_inline("the {.var re_structure} {.val {structures}}")
    },
    if (has_mean) "an expected_mean row"
  )
  cli::cli_abort(c(
    "x" = "The process on {.val log_survival_devs} has {found}.",
    "i" = "Survival deviations are an iid or AR1 process by age and year
    with mean 0 and no expected_mean row. Write it with
    {.code add_process(log_survival_devs ~ (1 | age:year), module_name =
    \"Population\", data = data)}.",
    "i" = "Find the rows with {.code dplyr::filter(parameters,
    label == \"log_survival_devs\" | target_label ==
    \"log_survival_devs\")}."
  ))
}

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
