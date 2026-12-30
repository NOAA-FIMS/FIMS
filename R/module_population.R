# Population
#
# The Population module type has no forms. Its parameters are the
# proportion female, the share of recruits in each category, the survival
# deviations and the states of numbers at age. The model reads them in
# schedule_biology() and event_states() (R/core_schedule_step_year.R,
# R/core_schedule_events.R). Natural mortality and the initial numbers at age
# are modules of the population (R/module_natural_mortality.R and
# R/module_initial_numbers.R).

# The rules of the Population labels. The columns are described in "Module
# declarations" in R/module_registry.R.
# - proportion_female: read by age only, or 1 row with no age for every age.
# - recruitment_proportion: the share of recruits in each category, written
#   by add_recruitment_split().
# - spawning_fraction: the fraction of the year at which spawning output,
#   weight at age, and maturity at age are read. 1 value or 1 per year. 0
#   when not given.
# - recruitment_fraction: the fraction of the year at which recruits enter,
#   1 value or 1 per year, for every category or by category through its
#   axis levels, such as a spring and a fall settlement. 0, the year
#   boundary, when not given (recruitment_fractions() in R/build_schedule.R).
# - log_survival_devs: the log deviation of survival into each age above the
#   youngest, from the 2nd model year (add_survival_deviation_rows()). Their
#   process has mean 0 and no expected_mean row, as recruitment log_devs
#   have, because a mean survival deviation would be confounded with natural
#   mortality. It is iid by age and year ((1 | age:year)), an AR1 process
#   across the ages of each year (ar1(0 + age | year)) or the 2D AR1
#   (ar1(ar1(0 + age | year))).
# - log_numbers_at_age: the states of numbers at age, the log numbers at each
#   age above the youngest from the 2nd model year, 1 row per category
#   (add_log_numbers_at_age_rows()). Their process scores each state around
#   log_predicted_numbers_at_age, the log numbers the model predicts from the
#   year before, with the structures of log_survival_devs.
population_declaration <- list(
  forms = NULL,
  owner = NULL,
  required = TRUE,
  labels = tibble::tribble(
    ~label, ~by_age, ~by_year, ~per_category, ~transformation, ~lower, ~upper,
    ~is_input, ~process_mean, ~process_structures,
    "proportion_female", "each_or_all", "no", TRUE, "identity", -Inf, Inf,
    FALSE, NA, NA,
    "recruitment_proportion", NA, NA, TRUE, "identity", -Inf, Inf, FALSE, NA,
    NA,
    "spawning_fraction", NA, NA, FALSE, "identity", -Inf, Inf, TRUE, NA, NA,
    "recruitment_fraction", NA, NA, FALSE, "identity", -Inf, Inf, TRUE, NA,
    NA,
    "log_survival_devs", "each_after_first", "after_first", FALSE, "identity",
    -Inf, Inf, FALSE, "zero", c("iid", "ar1_age", "ar1_age_year"),
    "log_numbers_at_age", "each_after_first", "after_first", TRUE, "identity",
    -Inf, Inf, FALSE, "log_predicted_numbers_at_age",
    c("iid", "ar1_age", "ar1_age_year")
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

#' Write the rows of the states of numbers at age for their process
#'
#' The states are the log numbers at each age above the youngest, as
#' random effects, from the 2nd model year. Their process scores each state
#' around the log of the numbers the model predicts from the year before,
#' N(a - 1, y - 1) * exp(-Z(a - 1, y - 1)), with the plus group's own
#' survivors added. The model then carries exp(state) forward in place of the
#' prediction. The first year's numbers come from the initial numbers, and
#' the youngest age from log_r. setup_default_parameters() writes no rows, so
#' the first process on them writes 1 row per category, year from the 2nd
#' and age above the youngest, plus group included. Each value is `NA`, so
#' initialize_fims() starts it at its prediction (fill_process_means()).
#' Rows already in the tibble are kept.
#'
#' The process is iid by age and year, an AR1 process across the ages of
#' each year, or the 2D AR1 by age and year (its `process_structures` in
#' population_declaration).
#'
#' @inheritParams add_process
#' @param formula_terms The output of parse_process_formula().
#' @return The parameter tibble with the rows added.
#' @noRd
add_log_numbers_at_age_rows <- function(parameters, formula_terms, data) {
  random_term <- formula_terms[["random"]]
  structures <- declared_rules() |>
    dplyr::filter(
      .data[["module_name"]] == "Population",
      .data[["label"]] == "log_numbers_at_age"
    ) |>
    dplyr::pull("process_structures") |>
    unlist()
  is_by_age_and_year <- isTRUE(random_term[["structure"]] %in% structures) &&
    setequal(formula_terms[["random_variables"]], c("age", "year"))
  if (!is_by_age_and_year || !identical(formula_terms[["fixed"]], 1)) {
    cli::cli_abort(c(
      "x" = "The process on {.val log_numbers_at_age} is not
      {.code (1 | age:year)}, {.code ar1(0 + age | year)} or
      {.code ar1(ar1(0 + age | year))}.",
      "i" = "The states of numbers at age are a process by age and year
      around the numbers predicted from the year before, such as
      {.code log_numbers_at_age ~ (1 | age:year)}."
    ))
  }
  # Each category has its own states, and an AR1 across ages scores 1
  # [year, age] matrix (check_age_year_grid()).
  if (random_term[["structure"]] != "iid" &&
    nrow(category_table(parameters)) > 1) {
    cli::cli_abort(c(
      "x" = "An AR1 on the states needs a model with 1 category.",
      "i" = "With sexes or areas, use
      {.code log_numbers_at_age ~ (1 | age:year)}."
    ))
  }
  if (any(parameters[["module_name"]] %in% "Population" &
    parameters[["label"]] %in% "log_numbers_at_age")) {
    return(parameters)
  }
  if (is.null(data)) {
    cli::cli_abort(c(
      "x" = "There are no {.val log_numbers_at_age} rows, and {.arg data} is
      not given.",
      "i" = "Give the FIMSFrame as {.arg data}, so the process writes 1 row
      per category, model year from the 2nd and age above the youngest."
    ))
  }
  years <- get_start_year(data):get_end_year(data)
  cells <- tidyr::expand_grid(
    category_table(parameters),
    timing = years[-1], age = get_ages(data)[-1]
  )
  state_rows <- setup_default_parameters_template(
    n_parameters = nrow(cells)
  ) |>
    dplyr::mutate(
      module_name = "Population",
      label = "log_numbers_at_age",
      timing = cells[["timing"]],
      age = cells[["age"]],
      value = NA_real_,
      # As for survival deviations: the process makes every row of an
      # all-constant target estimated (write_process()).
      estimation_type = "constant"
    )
  for (axis in setdiff(names(cells), c("timing", "age"))) {
    state_rows[[axis]] <- cells[[axis]]
  }
  dplyr::bind_rows(parameters, state_rows)
}

#' Stop on states of numbers at age that the model cannot fit
#'
#' The states replace the survival of each cohort from 1 year to the next,
#' so survival deviations on the same numbers would be a 2nd process on 1
#' change. Recruits from the stock-recruit curve times exp(log_devs) would
#' make every state depend on the states of 2 years before, through
#' spawning biomass, and the Laplace approximation would lose its sparsity.
#' With log_r, recruitment is itself a random effect, and each state
#' depends only on the year before. A saved or edited table with another
#' `re_structure` or an expected_mean row would fit another process with no
#' error.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_log_numbers_at_age_rows <- function(parameters) {
  parameters <- add_process_columns(parameters)
  is_population <- parameters[["module_name"]] %in% "Population"
  is_state <- is_population & parameters[["label"]] %in% "log_numbers_at_age"
  if (!any(is_state)) {
    return(invisible(TRUE))
  }
  find_rows <- "Find the rows with {.code dplyr::filter(parameters,
    label == \"log_numbers_at_age\" | target_label ==
    \"log_numbers_at_age\")}."
  if (any(is_population & parameters[["label"]] %in% "log_survival_devs")) {
    cli::cli_abort(c(
      "x" = "The parameter tibble has both {.val log_numbers_at_age} and
      {.val log_survival_devs} rows.",
      "i" = "They are 2 ways to write 1 model: survival from 1 year to the
      next with process error. Use 1 of them.",
      "i" = find_rows
    ))
  }
  if (any(parameters[["module_name"]] %in% "Recruitment" &
    parameters[["label"]] %in% "log_devs")) {
    cli::cli_abort(c(
      "x" = "The states of numbers at age need {.val log_r}, but the
      Recruitment rows have {.val log_devs}.",
      "i" = "With {.val log_devs}, recruits come from spawning biomass, so
      each state depends on the states of 2 years before, and the fit is
      slow. With {.val log_r}, recruitment is itself a random effect, and
      each state depends only on the year before.",
      "i" = "Add {.code add_process(log_r ~ (1 | year), module_name =
      \"Recruitment\", data = data)}. Or keep {.val log_devs} and use
      {.code add_process(log_survival_devs ~ (1 | age:year), module_name =
      \"Population\", data = data)} for the same model written as
      deviations."
    ))
  }
  structures <- setdiff(parameters[["re_structure"]][is_state], NA)
  has_mean <- any(is_population &
    parameters[["target_label"]] %in% "log_numbers_at_age" &
    parameters[["label"]] %in% "expected_mean")
  supported <- declared_rules() |>
    dplyr::filter(
      .data[["module_name"]] == "Population",
      .data[["label"]] == "log_numbers_at_age"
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
    "x" = "The process on {.val log_numbers_at_age} has {found}.",
    "i" = "The states of numbers at age are an iid or AR1 process by age and
    year around the numbers predicted from the year before, with no
    expected_mean row. Write it with
    {.code add_process(log_numbers_at_age ~ (1 | age:year), module_name =
    \"Population\", data = data)}.",
    "i" = find_rows
  ))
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
  # row with a level, such as an sd for females, would be read as the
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
#' population. A Population M or init_naa row, or a process or prior on one,
#' would otherwise be read as an unknown Population parameter. A process or
#' prior names its target by its working label, such as log_M.
#'
#' @param parameters The parameter tibble.
#' @noRd
check_population_module_rows <- function(parameters) {
  parameters <- add_process_columns(parameters)
  # Each label, its module and the call that writes its rows.
  moved_labels <- tibble::tribble(
    ~label, ~target_label, ~module_name, ~setup_call,
    "M", "log_M", "NaturalMortality", "setup_default_NaturalMortality(data)",
    "init_naa", "log_init_naa", "InitialNumbers",
    "setup_default_InitialNumbers(data, \"Free\")"
  )
  is_population <- parameters[["module_name"]] %in% "Population"
  for (i in seq_len(nrow(moved_labels))) {
    label <- moved_labels[["label"]][i]
    if (!any(is_population & (parameters[["label"]] %in% label |
      parameters[["target_label"]] %in% moved_labels[["target_label"]][i]))) {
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
